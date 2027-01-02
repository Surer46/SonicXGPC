class_name ActSelectScreen
extends Node2D
## Pantalla Act Select (A88 / A97).
##
## Estado y reglas: todo el juego con sus estados (LISTO, EN_DESARROLLO o
## PENDIENTE), personaje elegido, sonidos, fundido y rutas. Dibujan
## ActSelectClassicView o ActSelectTouchView; el fondo, el encabezado, el rótulo
## DEBUG y el fundido son comunes.

signal scene_requested(scene_path: String)
signal act_launched(scene_path: String, character_id: String)

enum Phase {
	SELECT,
	FADE_OUT,
	FORM_SELECT, # Acto elegido: HYPER o SUPER.
}

## Paso de la interfaz clásica: primero el personaje y luego el acto (A297); en
## depuración, antes de todo, la sección (A618). La vista táctil no tiene pasos.
enum PickStep {
	SECTION,
	CHARACTER,
	ACT,
}

const Section := ActSelectSections.Section


const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const FADE_OUT_TICKS := 25
const FORM_HINT := "YOUR SAVES WILL NOT CHANGE"
const DEBUG_LABEL := "DEBUG"
const DEBUG_POS := Vector2i(8, 8)

static var _remembered_scene: String = ""
## true tras lanzar un acto desde aquí: la próxima vez se entra eligiendo acto.
static var _return_to_act := false
## Última forma elegida aquí; null = todavía ninguna.
static var _remembered_form: Variant = null
static var _remembered_section := Section.NORMAL
## Fase señalada en cada sección de fases (índice desde 0).
static var _remembered_stage: Dictionary = {}

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			_views.resize(value)
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var phase: Phase = Phase.SELECT
var pick_step: PickStep = PickStep.CHARACTER
var section := Section.NORMAL
var fade_tick: int = 0
var pending_scene_path: String = ""
var pending_character_id: String = ""
var pending_form: UserSettings.DoomsdayForm = UserSettings.DoomsdayForm.HYPER
var selected_zone_index: int = 0
var selected_act_index: int = 0
var selected_character_index: int = 0
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _catalog_source: Array = ActCatalog.ZONES
var _character_source: Array = CharacterCatalog.CHARACTERS
var _check_scene_exists := true
var _visible_zones: Array[Dictionary] = []
var _characters: Array[Dictionary] = []
var _chosen_character_id: String = CharacterCatalog.ID_SONIC

var _views := MenuViews.new()
var _question: FormQuestion = null
var _debug_label: UiText = null
var _fade_rect: ColorRect = null


static func remembered_scene() -> String:
	return _remembered_scene


static func reset_remembered_selection() -> void:
	_remembered_scene = ""
	_return_to_act = false
	_remembered_form = null
	_remembered_section = Section.NORMAL
	_remembered_stage.clear()


func _notification(what: int) -> void:
	MenuGoBack.handle_notification(self, what, _on_go_back_request)


func _on_go_back_request() -> void:
	if not _setup_done or phase == Phase.FADE_OUT:
		return
	if touch_view().is_blinking() or _question.is_blinking():
		return
	if phase == Phase.FORM_SELECT:
		MenuAudio.back()
		_question.close()
		return
	_on_classic_back()


func _ready() -> void:
	if not _setup_done:
		MenuViews.boot(self)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	_p_settings: UserSettings = null,
	p_catalog: Variant = null,
	p_check_scenes: bool = true,
	p_characters: Variant = null
) -> void:
	MenuScreenSetup.begin(self, p_size, p_mobile)
	_catalog_source = p_catalog if typeof(p_catalog) == TYPE_ARRAY else ActCatalog.ZONES
	_character_source = p_characters if typeof(p_characters) == TYPE_ARRAY else CharacterCatalog.CHARACTERS
	_check_scene_exists = p_check_scenes
	phase = Phase.SELECT
	var first := PickStep.SECTION if ActSelectSections.enabled() else PickStep.CHARACTER
	pick_step = PickStep.ACT if _return_to_act else first
	section = _remembered_section if ActSelectSections.enabled() else Section.NORMAL
	_return_to_act = false
	fade_tick = 0
	pending_scene_path = ""
	pending_character_id = ""
	pending_form = SaveStore.launch_form(false) if _remembered_form == null else _remembered_form
	selected_zone_index = 0
	selected_act_index = 0
	selected_character_index = 0

	_build_nodes()
	_init_characters()

	_setup_done = true
	ScreenOccupancy.register(self)
	refresh_catalog(true)
	ScenePreloader.prioritize(selected_act_scene())
	_sync_views()
	MenuAudio.enter()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	MenuScreenSetup.route_input(self, event)


func step() -> void:
	if not _setup_done:
		return
	_views.step(self)
	if phase == Phase.FADE_OUT:
		fade_tick += 1
		_apply_fade_visuals()
		MenuAudio.fade_music(fade_tick, FADE_OUT_TICKS)
		if fade_tick == FADE_OUT_TICKS:
			_finish_fade_out()
	elif _views.changed():
		_sync_views()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false
	if phase == Phase.FADE_OUT:
		return false

	var was_touch := touch_view().visible
	event = _views.observe(event, _sync_views)
	if phase == Phase.FORM_SELECT:
		# El toque que cambia de vista no activa nada.
		if TouchAvailability.is_real_touch_event(event) and not was_touch:
			return true
		return _question.handle_input(event)
	if TouchAvailability.is_real_touch_event(event):
		return _views.take_touch(event)

	# Atrás lo resuelve la pantalla; lo demás, el cursor de la vista.
	if TouchAvailability.is_touch_forced() and not UiInput.is_back(event):
		return touch_view().handle_pad(event)

	return _views.classic_input(event)


func refresh_catalog(restore_remembered: bool = false) -> void:
	var prev_scene := _remembered_scene if restore_remembered else selected_act_scene()
	var prev_zone := selected_zone_index
	_build_zones()
	selected_zone_index = 0
	selected_act_index = 0

	# Las fases comparten escena: se recuerdan por su número.
	if section != Section.NORMAL:
		selected_zone_index = int(_remembered_stage.get(section, 0)) if restore_remembered else prev_zone
	elif prev_scene != "":
		var found := false
		for zi in _visible_zones.size():
			var acts: Array = _visible_zones[zi]["actos"]
			for ai in acts.size():
				if str((acts[ai] as Dictionary)["escena"]) == prev_scene:
					selected_zone_index = zi
					selected_act_index = ai
					found = true
					break
			if found:
				break

	_debug_label.visible = GameProgress.is_debug_build()

	_push_state()
	_apply_layout()
	_apply_fade_visuals()


func visible_zone_count() -> int:
	return _visible_zones.size()


func visible_zones() -> Array[Dictionary]:
	return _visible_zones


func current_zone() -> Dictionary:
	if selected_zone_index < 0 or selected_zone_index >= _visible_zones.size():
		return {}
	return _visible_zones[selected_zone_index]


func current_zone_acts() -> Array:
	var z := current_zone()
	if z.is_empty():
		return []
	return z["actos"] as Array


func current_act() -> Dictionary:
	var acts := current_zone_acts()
	if selected_act_index < 0 or selected_act_index >= acts.size():
		return {}
	return acts[selected_act_index] as Dictionary


func selected_zone_name() -> String:
	var z := current_zone()
	return str(z.get("nombre", "")) if not z.is_empty() else ""


func selected_act_name() -> String:
	var act := current_act()
	return str(act.get("nombre", "")) if not act.is_empty() else ""


func selected_act_scene() -> String:
	var act := current_act()
	return str(act.get("escena", "")) if not act.is_empty() else ""


func selected_act_state() -> ActCatalog.ActState:
	var act := current_act()
	if act.is_empty():
		return ActCatalog.ActState.PENDIENTE
	return int(act.get("estado", ActCatalog.ActState.PENDIENTE)) as ActCatalog.ActState


func is_selected_act_playable() -> bool:
	var act := current_act()
	return not act.is_empty() and bool(act.get("jugable", false))


func is_current_zone_playable() -> bool:
	var z := current_zone()
	return not z.is_empty() and bool(z.get("jugable", false))


func characters() -> Array[Dictionary]:
	return _characters


func selected_character() -> Dictionary:
	if selected_character_index < 0 or selected_character_index >= _characters.size():
		return {}
	return _characters[selected_character_index]


func selected_character_id() -> String:
	var ch := selected_character()
	return str(ch.get("id", "")) if not ch.is_empty() else ""


func chosen_character_id() -> String:
	return _chosen_character_id


func is_selected_character_ready() -> bool:
	var ch := selected_character()
	return not ch.is_empty() and bool(ch.get("jugable", false))


func is_debug_label_visible() -> bool:
	return _debug_label != null and _debug_label.visible


func debug_label_node() -> UiText:
	return _debug_label


func header() -> MenuHeader:
	return _views.header


func form_question() -> FormQuestion:
	return _question


func fade_rect() -> ColorRect:
	return _fade_rect


func classic_view() -> ActSelectClassicView:
	return _views.classic as ActSelectClassicView


func touch_view() -> ActSelectTouchView:
	return _views.touch as ActSelectTouchView


func all_visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not _setup_done:
		return out
	var dbg_r := UiText.visible_rect(_debug_label)
	if dbg_r.size != Vector2.ZERO:
		out.append(dbg_r)
	var view: Node2D = touch_view() if touch_view().visible else classic_view()
	out.append_array(view.call("occupied_rects"))
	if header().rect().size != Vector2.ZERO:
		out.append(header().rect())
	return out


func screen_occupied_rects() -> Array[Rect2]:
	return MenuScreenSetup.occupied_rects(self)


func _build_nodes() -> void:
	MenuViews.clear(self)
	_views = MenuViews.new(missing_assets)
	_views.add_background(self, view_size)

	_debug_label = UiText.new()
	_debug_label.name = "DebugLabel"
	_debug_label.text = DEBUG_LABEL
	_debug_label.selected = true
	_debug_label.align = UiText.Align.LEFT
	_debug_label.visible = GameProgress.is_debug_build()
	add_child(_debug_label)

	_build_classic_view()
	_views.add_header(self, UiStyle.ACT_SELECT_HEADER_PATH, view_size)
	_build_touch_view()

	_question = FormQuestion.new()
	_question.name = "FormQuestion"
	_question.hint = FORM_HINT
	add_child(_question)
	_question.answered.connect(_on_form_answered)
	_question.closed.connect(func() -> void: phase = Phase.SELECT)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)


func _build_classic_view() -> void:
	var view := ActSelectClassicView.new()
	view.show_hints = not _is_mobile
	view.report_missing_thumbs = _check_scene_exists
	_views.add_classic(self, view)
	view.act_stepped.connect(_move_act)
	view.zone_stepped.connect(_move_zone)
	view.character_stepped.connect(_move_character)
	view.character_clicked.connect(_on_classic_character_clicked)
	view.character_confirmed.connect(_confirm_character)
	view.act_clicked.connect(_on_classic_act_clicked)
	view.accept_requested.connect(_on_classic_accept)
	view.back_requested.connect(_on_classic_back)
	view.section_stepped.connect(_move_section)
	view.section_clicked.connect(_on_classic_section_clicked)
	view.section_confirmed.connect(_confirm_section)


func _build_touch_view() -> void:
	var view := ActSelectTouchView.new()
	_views.add_touch(self, view)
	view.zone_focused.connect(_on_touch_zone_focused)
	view.zone_restored.connect(_on_touch_zone_restored)
	view.act_tapped.connect(_on_touch_act_tapped)
	view.act_activated.connect(_on_touch_act_activated)
	view.character_selected.connect(_select_character)
	view.back_tapped.connect(MenuAudio.back)
	view.back_requested.connect(_go_back_to_main_menu)
	view.act_stepped.connect(_move_act)
	view.zone_stepped.connect(_move_zone)
	view.cursor_moved.connect(func() -> void: MenuAudio.cursor())
	view.section_selected.connect(_select_section)


func _init_characters() -> void:
	_characters = CharacterCatalog.all_characters(_character_source)

	var remembered_char := MenuRoutes.selected_character()
	_chosen_character_id = CharacterCatalog.default_character_id(_character_source)
	if CharacterCatalog.is_ready(remembered_char, _character_source):
		_chosen_character_id = remembered_char

	selected_character_index = 0
	for i in _characters.size():
		if str(_characters[i]["id"]) == _chosen_character_id:
			selected_character_index = i


func _clamp_selection() -> void:
	selected_zone_index = clampi(selected_zone_index, 0, maxi(_visible_zones.size() - 1, 0))
	selected_act_index = clampi(selected_act_index, 0, maxi(current_zone_acts().size() - 1, 0))
	selected_character_index = clampi(selected_character_index, 0, maxi(_characters.size() - 1, 0))


## Pasa el estado a las dos vistas.
func _push_state() -> void:
	_clamp_selection()
	_push_classic_state()
	_push_touch_state()


func _push_classic_state() -> void:
	classic_view().set_section_step(pick_step == PickStep.SECTION, section)
	classic_view().set_state(
		_visible_zones,
		selected_zone_index,
		selected_act_index,
		_characters,
		selected_character_index,
		_chosen_character_id,
		GameProgress.is_debug_build(),
		pick_step != PickStep.ACT
	)
	_views.collect_missing(classic_view().missing_assets)


func _push_touch_state() -> void:
	touch_view().set_sections(ActSelectSections.enabled(), section)
	touch_view().set_state(
		_visible_zones,
		selected_zone_index,
		selected_act_index,
		_characters,
		selected_character_index,
		_chosen_character_id,
		GameProgress.is_debug_build()
	)
	_views.collect_missing(touch_view().missing_assets)


func _on_touch_zone_focused(index: int) -> void:
	if index < 0 or index >= _visible_zones.size():
		return
	if index == selected_zone_index:
		return
	selected_zone_index = index
	_clamp_selection()
	_remember_current()
	_push_state()
	MenuAudio.cursor()


func _on_touch_zone_restored(index: int) -> void:
	if index < 0 or index >= _visible_zones.size():
		return
	selected_zone_index = index
	_push_state()


## Al tocar: elige el acto, lo recuerda y suena. Al acabar el parpadeo pregunta
## la forma.
func _on_touch_act_tapped(index: int) -> void:
	var acts := current_zone_acts()
	if index < 0 or index >= acts.size():
		return
	selected_act_index = index
	_remember_current()
	_push_state()
	MenuAudio.accept()


## El dedo juega con el personaje elegido, que es el que se ve; el señalado con
## las teclas no se toca.
func _on_touch_act_activated() -> void:
	_ask_form(_chosen_character_id)


## Pulsar un acto lleva al paso ACTO; si se señalaba un LOCKED, se vuelve al
## personaje elegido.
func _on_classic_act_clicked(index: int) -> void:
	var changed := index != selected_act_index or pick_step != PickStep.ACT
	if not is_selected_character_ready():
		for i in _characters.size():
			if str(_characters[i]["id"]) == _chosen_character_id:
				_select_character(i, false)
	selected_act_index = index
	pick_step = PickStep.ACT
	_remember_current()
	_push_classic_state()
	if changed:
		MenuAudio.cursor()


func _on_classic_character_clicked(index: int) -> void:
	if index < 0 or index >= _characters.size():
		return
	if not bool(_characters[index]["jugable"]):
		pick_step = PickStep.CHARACTER
		_select_character(index)
		return
	var moved := index != selected_character_index
	_select_character(index, false)
	if pick_step == PickStep.CHARACTER:
		_confirm_character()
	elif moved:
		MenuAudio.cursor()


func _confirm_character() -> void:
	if not is_selected_character_ready():
		# El mismo aviso que una fila bloqueada del menú principal.
		MenuAudio.cursor()
		_views.refuse()
		return
	pick_step = PickStep.ACT
	_push_state()
	MenuAudio.accept()


func _on_classic_accept() -> void:
	if not _start_selected_act():
		_views.refuse()


## En la vista clásica vuelve al paso anterior; sin él, al menú.
func _on_classic_back() -> void:
	MenuAudio.back()
	if not touch_view().visible:
		if pick_step == PickStep.ACT:
			pick_step = PickStep.CHARACTER
			_push_state()
			return
		if pick_step == PickStep.CHARACTER and ActSelectSections.enabled():
			pick_step = PickStep.SECTION
			_push_state()
			return
	_go_back_to_main_menu()


func _move_section(delta: int) -> void:
	_select_section(posmod(section + delta, ActSelectSections.LABELS.size()) as Section)


func _select_section(next: Section, cue: bool = true) -> void:
	if not ActSelectSections.enabled() or next == section:
		return
	section = next
	_remembered_section = next
	refresh_catalog(true)
	if cue:
		MenuAudio.cursor()


func _on_classic_section_clicked(index: int) -> void:
	_select_section(index as Section, false)
	_confirm_section()


func _confirm_section() -> void:
	pick_step = PickStep.CHARACTER
	_push_state()
	MenuAudio.accept()


## Lo que hay en la sección para el personaje señalado.
func _build_zones() -> void:
	if section == Section.NORMAL:
		_visible_zones = ActCatalog.visible_zones(_catalog_source, _check_scene_exists, selected_character_id())
	else:
		_visible_zones = ActSelectSections.stage_zones(section)


func _apply_layout() -> void:
	if not _setup_done:
		return

	_views.layout(view_size)
	var q_safe := ScreenMode.centered_safe_rect(view_size) if touch_view().visible else _views.safe
	_question.set_layout(view_size, q_safe, touch_view().visible, touch_view().show_cursor,
			touch_view().back_button())
	_debug_label.position = Vector2(_views.safe.position + DEBUG_POS)
	_fade_rect.size = Vector2(view_size)


func _apply_fade_visuals() -> void:
	MenuScreenSetup.show_fade(_fade_rect, phase == Phase.FADE_OUT, fade_tick, FADE_OUT_TICKS)


func _sync_views() -> void:
	_views.sync(_push_touch_state)
	if _setup_done:
		_apply_layout()


func _move_character(delta: int) -> void:
	if _characters.size() <= 1:
		return
	_select_character(posmod(selected_character_index + delta, _characters.size()))


func _select_character(index: int, cue: bool = true) -> void:
	if index < 0 or index >= _characters.size():
		return
	var moved := index != selected_character_index
	selected_character_index = index
	var ch: Dictionary = _characters[index]
	if bool(ch["jugable"]):
		_chosen_character_id = str(ch["id"])
		MenuRoutes.set_selected_character(_chosen_character_id)
	_build_zones()
	_push_state()
	if moved and cue:
		MenuAudio.cursor()


func _move_act(delta: int) -> void:
	if _visible_zones.is_empty():
		return
	var acts := current_zone_acts()
	if acts.is_empty():
		return
	var next_act := selected_act_index + delta
	if next_act >= 0 and next_act < acts.size():
		selected_act_index = next_act
		_remember_current()
		_push_state()
		MenuAudio.cursor()
		return
	var before := Vector2i(selected_zone_index, selected_act_index)
	if delta > 0:
		selected_zone_index = posmod(selected_zone_index + 1, _visible_zones.size())
		selected_act_index = 0
	else:
		selected_zone_index = posmod(selected_zone_index - 1, _visible_zones.size())
		selected_act_index = maxi(current_zone_acts().size() - 1, 0)
	_remember_current()
	_push_state()
	if Vector2i(selected_zone_index, selected_act_index) != before:
		MenuAudio.cursor()


func _move_zone(delta: int) -> void:
	if _visible_zones.size() <= 1:
		return
	selected_zone_index = posmod(selected_zone_index + delta, _visible_zones.size())
	_clamp_selection()
	_remember_current()
	_push_state()
	MenuAudio.cursor()


func _start_selected_act() -> bool:
	if not is_selected_character_ready():
		return false
	if not _ask_form(selected_character_id()):
		return false
	MenuAudio.accept()
	return true


## Abre la pregunta de la forma; el acto se lanza al contestarla. Una fase no la
## tiene: se lanza ya.
func _ask_form(char_id: String) -> bool:
	if not is_selected_act_playable() or selected_act_scene() == "":
		return false
	if section != Section.NORMAL:
		return _launch_selected_act(char_id)
	_remember_current()
	pending_character_id = char_id
	phase = Phase.FORM_SELECT
	_question.open(pending_form)
	return true


func _on_form_answered(form: UserSettings.DoomsdayForm) -> void:
	pending_form = form
	_remembered_form = form
	_launch_selected_act(pending_character_id)


## Empieza el fundido hacia el acto elegido, sin sonido.
func _launch_selected_act(char_id: String) -> bool:
	if not is_selected_act_playable():
		return false
	var target := selected_act_scene()
	if target == "":
		return false
	_remember_current()
	MenuRoutes.set_selected_character(char_id)
	pending_scene_path = target
	pending_character_id = char_id
	phase = Phase.FADE_OUT
	fade_tick = 0
	_apply_fade_visuals()
	if auto_change_scene and is_inside_tree():
		LevelGate.prepare(target)
	return true


func _finish_fade_out() -> void:
	var target := pending_scene_path
	if target == "":
		return
	_return_to_act = true
	MenuAudio.stop_music()
	if section == Section.NORMAL:
		MenuRoutes.register_act_launch(target, pending_character_id, "", pending_form)
	else:
		ActSelectSections.request_stage(section, selected_zone_index + 1, pending_character_id,
				MenuRoutes.ACT_SELECT_SCENE)
	if is_inside_tree():
		DebugLevelReturn.arm_for_level(get_tree())
	act_launched.emit(target, pending_character_id)
	scene_requested.emit(target)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			LevelGate.go(tree, target)


func _go_back_to_main_menu() -> void:
	DebugLevelReturn.disarm()
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_ACT_SELECT)
	scene_requested.emit(main_menu_scene_path)
	if auto_change_scene and main_menu_scene_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(main_menu_scene_path)


func _remember_current() -> void:
	var s := selected_act_scene()
	if s != "":
		if section == Section.NORMAL:
			_remembered_scene = s
		else:
			_remembered_stage[section] = selected_zone_index
		# Lo que el jugador tiene delante se precarga primero (A244).
		ScenePreloader.prioritize(s)
