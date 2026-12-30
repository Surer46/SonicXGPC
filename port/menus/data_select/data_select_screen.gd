class_name DataSelectScreen
extends Node2D
## Pantalla Data Select (A112).
##
## Estado y reglas: NO SAVE (0), SLOT 1..8 (1..8) y DELETE (9), borrado con
## confirmación NO/YES (foco inicial en NO), sonidos, guardado y rutas. Dibujan
## DataSelectClassicView (fila desplazable) o, con la pantalla táctil en uso,
## DataSelectTouchView (A214); el fondo y el encabezado son comunes.

signal scene_requested(scene_path: String)
signal session_launched(slot: int, scene_path: String, character_id: String)

enum Phase {
	BROWSE,
	DELETE_SELECT,
	DELETE_CONFIRM,
	FADE_OUT,
	FORM_SELECT, # Partida nueva: HYPER o SUPER.
}

const DataSelectAssets := preload("res://menus/data_select/data_select_assets.gd")

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const COL_NO_SAVE := DataSelectColumns.COL_NO_SAVE
const COL_FIRST_SLOT := DataSelectColumns.COL_FIRST_SLOT
const COL_LAST_SLOT := DataSelectColumns.COL_LAST_SLOT
const COL_DELETE := DataSelectColumns.COL_DELETE
const COLUMN_COUNT := DataSelectColumns.COLUMN_COUNT

const FADE_OUT_TICKS := 25
const FORM_HINT := "IT CANNOT BE CHANGED LATER"


var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			_views.resize(value)
			_apply_layout()
			_refresh_all()

var auto_step: bool = true
var auto_change_scene: bool = true
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var phase: Phase = Phase.BROWSE
var selected_column: int = 1
var confirm_choice: int = 0 # 0 = NO o HYPER, 1 = YES o SUPER
var confirm_slot: int = 0
var fade_tick: int = 0
var pending_slot: int = SaveStore.NO_SAVE
var pending_scene_path: String = ""
var pending_character_id: String = ""
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _characters: Array[Dictionary] = []
var _character_source: Array = CharacterCatalog.CHARACTERS

## Índice de personaje elegido por columna cuando es NO SAVE (0) o ranura vacía (1..8).
var _col_char_index: Array[int] = []
## Índice de zona seleccionada en ActCatalog.ZONES por ranura (1..8 -> índice de zona).
var _slot_zone_selection: Dictionary = {}

var _views := MenuViews.new()
var _fade_rect: ColorRect = null


func _notification(what: int) -> void:
	MenuGoBack.handle_notification(self, what, _on_go_back_request)


func _on_go_back_request() -> void:
	if not _setup_done or phase == Phase.FADE_OUT or touch_view().is_blinking():
		return
	_go_back_step()


func _ready() -> void:
	if not _setup_done:
		MenuViews.boot(self)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	_p_settings: UserSettings = null,
	p_initial_column: int = -1,
	p_characters: Variant = null
) -> void:
	MenuScreenSetup.begin(self, p_size, p_mobile)
	_character_source = p_characters if typeof(p_characters) == TYPE_ARRAY else CharacterCatalog.CHARACTERS

	SaveStore.load_saves()
	_characters = CharacterCatalog.all_characters(_character_source)
	_init_selections()

	phase = Phase.BROWSE
	confirm_choice = 0
	confirm_slot = 0
	fade_tick = 0
	pending_slot = SaveStore.NO_SAVE
	pending_scene_path = ""
	pending_character_id = ""

	if p_initial_column >= COL_NO_SAVE and p_initial_column <= COL_DELETE:
		selected_column = p_initial_column
	else:
		selected_column = clampi(SaveStore.last_slot, COL_FIRST_SLOT, COL_LAST_SLOT)

	_build_nodes()

	_setup_done = true
	ScreenOccupancy.register(self)
	_apply_layout()
	_refresh_all()
	classic_view().snap_camera()
	_sync_views()
	_apply_fade_visuals()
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
		if fade_tick >= FADE_OUT_TICKS:
			_finish_fade_out()
		return
	if _views.changed():
		_sync_views()
	classic_view().step()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false
	if phase == Phase.FADE_OUT:
		return false

	event = _views.observe(event, _sync_views)
	if TouchAvailability.is_real_touch_event(event):
		return _views.take_touch(event)
	if event is InputEventMouse and touch_view().visible:
		return false
	# Atrás, y las dos respuestas de la pregunta, los resuelve la pantalla.
	if TouchAvailability.is_touch_forced() and not UiInput.is_back(event) \
			and (not _is_asking() or UiInput.is_accept(event)):
		return touch_view().handle_pad(event)

	return _views.classic_input(event)


func selected_zone_index_for_slot(slot: int) -> int:
	if slot < 1 or slot > SaveStore.SLOT_COUNT:
		return -1
	return int(_slot_zone_selection.get(slot, 0))


func selected_character_index_for_column(col: int) -> int:
	if col < 0 or col >= _col_char_index.size():
		return 0
	return _col_char_index[col]


func selected_character_for_column(col: int) -> Dictionary:
	var idx := selected_character_index_for_column(col)
	if idx < 0 or idx >= _characters.size():
		return {}
	return _characters[idx]


func background() -> MenuBackground:
	return _views.background


func header() -> MenuHeader:
	return _views.header


func classic_view() -> DataSelectClassicView:
	return _views.classic as DataSelectClassicView


func touch_view() -> DataSelectTouchView:
	return _views.touch as DataSelectTouchView


func fade_rect() -> ColorRect:
	return _fade_rect


func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	if not _setup_done or not shown:
		return out
	var view: Node2D = touch_view() if touch_view().visible else classic_view()
	out.assign(view.call("occupied_rects"))
	if header().rect().size != Vector2.ZERO:
		out.append(header().rect())
	return out


func _min_allowed_column() -> int:
	return COL_FIRST_SLOT if phase == Phase.DELETE_SELECT else COL_NO_SAVE


func _max_allowed_column() -> int:
	return COL_LAST_SLOT if phase == Phase.DELETE_SELECT else COL_DELETE


func _init_selections() -> void:
	_col_char_index.clear()
	var default_idx := 0
	var default_id := CharacterCatalog.default_character_id(_character_source)
	for i in _characters.size():
		if str(_characters[i].get("id", "")) == default_id:
			default_idx = i
			break
	for _c in COLUMN_COUNT:
		_col_char_index.append(default_idx)

	_slot_zone_selection.clear()
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		_init_slot_zone(slot)


func _init_slot_zone(slot: int) -> void:
	var data := SaveStore.get_slot(slot)
	if not bool(data.get("occupied", false)):
		_slot_zone_selection.erase(slot)
		return
	var zones := _playable_zones_for(data)
	if zones.is_empty():
		_slot_zone_selection[slot] = 0
		return
	var saved_zone_idx := _zone_index_by_id(str(data.get("zone_id", "")))
	if SaveStore.is_complete(data) and zones.has(saved_zone_idx):
		_slot_zone_selection[slot] = saved_zone_idx
	else:
		_slot_zone_selection[slot] = zones[0]


func _playable_zones_for(data: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if not SaveStore.is_complete(data):
		var pending := SaveStore.pending_act(data)
		var pending_zone := _zone_index_by_id(str(pending.get("zone_id", "")))
		if pending_zone >= 0:
			out.append(pending_zone)
		return out
	var char_id := str(data.get("character_id", CharacterCatalog.ID_SONIC))
	for i in ActCatalog.ZONES.size():
		var zone: Dictionary = ActCatalog.ZONES[i]
		if not ActCatalog.zone_allows_character(zone, char_id):
			continue
		var zone_in_dev := bool(zone.get("en_desarrollo", false))
		var has_ready := false
		for act_var in zone.get("actos", []):
			if typeof(act_var) == TYPE_DICTIONARY and ActCatalog.act_state(act_var as Dictionary, zone_in_dev, true) == ActCatalog.ActState.LISTO:
				has_ready = true
				break
		if has_ready:
			out.append(i)
	return out


func _zone_index_by_id(zone_id: String) -> int:
	if zone_id == "":
		return -1
	for i in ActCatalog.ZONES.size():
		if str(ActCatalog.ZONES[i].get("id", "")) == zone_id:
			return i
	return -1


func _build_nodes() -> void:
	MenuViews.clear(self)
	_views = MenuViews.new(missing_assets)
	var assets := DataSelectAssets.new()
	assets.load_all()
	_views.collect_missing(assets.missing_assets)

	_views.add_background(self, view_size)
	_views.add_header(self, DataSelectAssets.HEADER_PATH, view_size)

	var classic := DataSelectClassicView.new()
	classic.show_hints = not _is_mobile
	classic.build(assets)
	_views.add_classic(self, classic)
	classic.column_requested.connect(_set_column)
	classic.column_stepped.connect(_move_column)
	classic.vertical_stepped.connect(_change_vertical)
	classic.character_stepped.connect(_cycle_character)
	classic.accept_requested.connect(_on_classic_accept)
	classic.back_requested.connect(_go_back_step)
	classic.answer_toggled.connect(_toggle_answer)
	classic.answer_clicked.connect(_answer)

	var touch := DataSelectTouchView.new()
	_views.add_touch(self, touch)
	touch.setup(assets)
	touch.row_tapped.connect(_on_touch_row)
	touch.arrow_tapped.connect(_on_touch_arrow)
	touch.play_tapped.connect(_on_touch_play_tapped)
	touch.play_activated.connect(_on_touch_play)
	touch.delete_tapped.connect(_on_touch_delete_tapped)
	touch.delete_activated.connect(_on_touch_delete)
	touch.back_tapped.connect(func() -> void: MenuAudio.back())
	touch.back_activated.connect(_go_back_step.bind(false))
	touch.answer_tapped.connect(_on_touch_answer_tapped)
	touch.answer_activated.connect(_on_touch_answer)
	touch.cursor_moved.connect(func() -> void: MenuAudio.cursor())

	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)


## Ranura o NO SAVE que la vista táctil enseña elegida: ella no tiene DELETE.
func _touch_column() -> int:
	if selected_column <= COL_LAST_SLOT:
		return selected_column
	return clampi(SaveStore.last_slot, COL_FIRST_SLOT, COL_LAST_SLOT)


## Antes de actuar desde la vista táctil: sin columna DELETE ni modo borrado.
func _adopt_touch_selection() -> void:
	selected_column = _touch_column()
	if phase == Phase.DELETE_SELECT:
		phase = Phase.BROWSE


func _on_touch_row(column: int) -> void:
	_adopt_touch_selection()
	if column == selected_column:
		return
	selected_column = column
	_refresh_all()
	MenuAudio.cursor()


func _on_touch_arrow(delta: int) -> void:
	_adopt_touch_selection()
	_change_vertical(delta)


func _on_touch_play_tapped() -> void:
	_adopt_touch_selection()
	_refresh_all()
	var occupied := bool(SaveStore.get_slot(selected_column).get("occupied", false))
	if occupied and selected_column != COL_NO_SAVE:
		MenuAudio.start_game()
	else:
		MenuAudio.accept()


func _on_touch_play() -> void:
	_activate_selected(false)


func _on_touch_delete_tapped() -> void:
	_adopt_touch_selection()
	_refresh_all()
	MenuAudio.accept()


func _on_touch_delete() -> void:
	confirm_slot = selected_column
	confirm_choice = 0
	phase = Phase.DELETE_CONFIRM
	_refresh_all()


func _on_touch_answer_tapped(yes: bool) -> void:
	if phase == Phase.FORM_SELECT:
		_play_new_game_cue()
	elif yes:
		MenuAudio.erase_slot()
	else:
		MenuAudio.back()


func _on_touch_answer(yes: bool) -> void:
	_answer(1 if yes else 0, false, Phase.BROWSE)


func _push_touch_state() -> void:
	var rows: Array[Dictionary] = []
	for col in range(COL_NO_SAVE, COL_LAST_SLOT + 1):
		rows.append(_build_card_state(col, false))
	var state := DataSelectTouchView.state_for(rows, _touch_column(), _characters.size() > 1)
	state["confirm"] = _is_asking()
	state["confirm_yes"] = confirm_choice == 1
	state.merge(_question())
	touch_view().show_state(state)


func _is_asking() -> bool:
	return phase == Phase.DELETE_CONFIRM or phase == Phase.FORM_SELECT


## Textos de la pregunta abierta, para las dos vistas.
func _question() -> Dictionary:
	if phase == Phase.FORM_SELECT:
		return {
			"confirm_title": FormQuestion.TITLE,
			"confirm_hint": FORM_HINT,
			"confirm_answers": FormQuestion.answers(),
			"confirm_danger": false,
		}
	return {
		"confirm_title": "DELETE SLOT %d" % confirm_slot,
		"confirm_hint": _confirm_zone_name() if phase == Phase.DELETE_CONFIRM else "",
		"confirm_answers": ["NO", "YES"],
		"confirm_danger": true,
	}


## Nombre de la zona guardada en la ranura que se pregunta borrar.
func _confirm_zone_name() -> String:
	var zone := _zone_index_by_id(str(SaveStore.get_slot(confirm_slot).get("zone_id", "")))
	return str(ActCatalog.ZONES[zone].get("nombre", "")) if zone >= 0 else ""


func _apply_layout() -> void:
	if not _setup_done:
		return
	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)
	_views.layout(view_size)


func _refresh_all() -> void:
	if not _setup_done:
		return
	var delete_mode := (phase == Phase.DELETE_SELECT or phase == Phase.DELETE_CONFIRM)
	var cards: Array[Dictionary] = []
	for col in COLUMN_COUNT:
		cards.append(_build_card_state(col, delete_mode))

	var state := {
		"cards": cards,
		"selected": selected_column,
		"min_col": _min_allowed_column(),
		"max_col": _max_allowed_column(),
		"delete_mode": delete_mode,
		"confirm_open": _is_asking(),
		"confirm_choice": confirm_choice,
	}
	state.merge(_question())
	classic_view().show_state(state)
	if touch_view().visible:
		_push_touch_state()
	# Lo que el jugador tiene delante se precarga primero (A244).
	ScenePreloader.prioritize(_shown_scene())


## Escena en la que empezaría la columna elegida.
func _shown_scene() -> String:
	var data := SaveStore.get_slot(selected_column) if selected_column <= COL_LAST_SLOT else {}
	if selected_column == COL_NO_SAVE or not bool(data.get("occupied", false)):
		return MenuRoutes.first_level_scene()
	if not SaveStore.is_complete(data):
		return SaveStore.start_scene(selected_column)
	var zone := int(_slot_zone_selection.get(selected_column, 0))
	if zone < 0 or zone >= ActCatalog.ZONES.size():
		return ""
	return str(ActCatalog.ZONES[zone]["actos"][0].get("escena", ""))


static func _is_dev_character(ch: Dictionary) -> bool:
	return bool(ch.get("jugable", false)) and not bool(ch.get("listo", false))


func _build_card_state(col: int, delete_mode: bool) -> Dictionary:
	var is_sel := (col == selected_column)
	if col == COL_NO_SAVE:
		var ch := selected_character_for_column(col)
		return {
			"kind": DataSelectColumns.Kind.NO_SAVE,
			"selected": is_sel,
			"delete_mode": delete_mode,
			"hide_label": delete_mode and is_sel,
			"column_label": DataSelectColumns.LABEL_NO_SAVE,
			"character_id": str(ch.get("id", "")),
			"portrait_path": str(ch.get("retrato", "")),
			"character_name": str(ch.get("nombre", "")),
			"char_ready": bool(ch.get("jugable", false)),
			"char_dev": _is_dev_character(ch),
		}
	if col == COL_DELETE:
		return {
			"kind": DataSelectColumns.Kind.DELETE,
			"selected": is_sel,
			"delete_mode": delete_mode,
			"hide_label": delete_mode and is_sel,
			"column_label": DataSelectColumns.LABEL_DELETE,
		}

	var data := SaveStore.get_slot(col)
	var occupied := bool(data.get("occupied", false))
	if not occupied:
		var ch := selected_character_for_column(col)
		return {
			"kind": DataSelectColumns.Kind.SLOT_EMPTY,
			"occupied": false,
			"selected": is_sel,
			"delete_mode": delete_mode,
			"hide_label": delete_mode and is_sel,
			"column_label": "SLOT %d" % col,
			"character_id": str(ch.get("id", "")),
			"portrait_path": str(ch.get("retrato", "")),
			"character_name": str(ch.get("nombre", "")),
			"char_ready": bool(ch.get("jugable", false)),
			"char_dev": _is_dev_character(ch),
		}

	return _build_occupied_card_state(col, data, is_sel, delete_mode)


func _build_occupied_card_state(col: int, data: Dictionary, is_sel: bool, delete_mode: bool) -> Dictionary:
	var char_id := str(data.get("character_id", CharacterCatalog.ID_SONIC))
	var ch_data := CharacterCatalog.find_character(char_id, _character_source)
	var complete := SaveStore.is_complete(data)
	var zones := _playable_zones_for(data)
	var sel_zone := int(_slot_zone_selection.get(col, zones[0] if not zones.is_empty() else 0))
	var zone_pos := zones.find(sel_zone)
	if zone_pos < 0 and not zones.is_empty():
		zone_pos = 0
		sel_zone = zones[0]
	_slot_zone_selection[col] = sel_zone
	var zone_dict: Dictionary = ActCatalog.ZONES[sel_zone] if sel_zone >= 0 and sel_zone < ActCatalog.ZONES.size() else {}
	var acts: Array = zone_dict.get("actos", [])
	var act_index := 0
	if not complete:
		var pending := SaveStore.pending_act(data)
		act_index = clampi(int(pending.get("act_index", 0)), 0, maxi(acts.size() - 1, 0))
	var act_badge := str((acts[act_index] as Dictionary).get("nombre", "ACT 1")) if not acts.is_empty() else "ACT 1"

	return {
		"kind": DataSelectColumns.Kind.SLOT_OCCUPIED,
		"occupied": true,
		"game_complete": complete,
		"selected": is_sel,
		"delete_mode": delete_mode,
		"hide_label": delete_mode and is_sel,
		"column_label": "SLOT %d" % col,
		"character_id": char_id,
		"form_name": FormQuestion.label(SaveStore.slot_form(data)),
		"zone_name": str(zone_dict.get("nombre", "")),
		"zone_thumb_path": str(zone_dict.get("miniatura", "")),
		"act_badge": act_badge,
		"can_zone_up": complete and zone_pos > 0,
		"can_zone_down": complete and zone_pos >= 0 and zone_pos < zones.size() - 1,
		"portrait_path": str(ch_data.get("retrato", "")),
		"emeralds": data.get("emeralds", []),
		"lives": int(data.get("lives", SaveStore.DEFAULT_LIVES)),
	}


func _on_classic_accept() -> void:
	if _is_asking():
		_answer(confirm_choice)
	elif not _activate_selected():
		_views.refuse()


func _toggle_answer() -> void:
	confirm_choice = 1 - confirm_choice
	_refresh_all()
	if phase == Phase.FORM_SELECT:
		MenuAudio.cursor()
	else:
		MenuAudio.delete_move()


## Atrás: cierra la pregunta, sale del modo borrado o vuelve al menú principal.
## cue false: el sonido ya salió al tocar.
func _go_back_step(cue := true) -> void:
	if cue:
		MenuAudio.back()
	if phase == Phase.DELETE_CONFIRM:
		# La vista táctil no tiene modo borrado.
		phase = Phase.BROWSE if touch_view().visible else Phase.DELETE_SELECT
		confirm_choice = 0
		confirm_slot = 0
		_refresh_all()
	elif phase == Phase.FORM_SELECT:
		phase = Phase.BROWSE
		confirm_choice = 0
		_refresh_all()
	elif phase == Phase.DELETE_SELECT:
		phase = Phase.BROWSE
		selected_column = COL_DELETE
		_refresh_all()
	else:
		_go_back_to_main_menu()


## Respuesta a la pregunta abierta. cue false: el sonido ya salió al tocar.
## after: fase en la que se queda tras la de borrar.
func _answer(choice: int, cue := true, after := Phase.DELETE_SELECT) -> void:
	if phase == Phase.FORM_SELECT:
		_start_new_game(FormQuestion.FORMS[choice], cue)
	else:
		_execute_confirm_choice(choice, cue, after)


func _execute_confirm_choice(choice: int, cue: bool, after: Phase) -> void:
	if choice == 1 and confirm_slot >= 1 and confirm_slot <= SaveStore.SLOT_COUNT:
		SaveStore.delete(confirm_slot)
		_slot_zone_selection.erase(confirm_slot)
		if cue:
			MenuAudio.erase_slot()
	elif cue:
		MenuAudio.accept()
	confirm_choice = 0
	confirm_slot = 0
	phase = after
	_refresh_all()


func _move_column(delta: int) -> void:
	var min_col := _min_allowed_column()
	var max_col := _max_allowed_column()
	var next_col := clampi(selected_column + delta, min_col, max_col)
	if next_col == selected_column:
		return
	_set_column(next_col)


## Cambio de columna pedido por el jugador. Refresca aunque no cambie (encaja la
## fila tras un arrastre), pero solo suena si cambia.
func _set_column(col: int) -> void:
	var moved := col != selected_column
	selected_column = col
	_refresh_all()
	if not moved:
		return
	if phase == Phase.DELETE_SELECT:
		MenuAudio.delete_move()
	else:
		MenuAudio.accept()


func _change_vertical(delta: int) -> void:
	if selected_column == COL_DELETE:
		return
	if selected_column == COL_NO_SAVE:
		_cycle_character(delta)
		return
	var data := SaveStore.get_slot(selected_column)
	if not bool(data.get("occupied", false)):
		_cycle_character(delta)
		return
	if not SaveStore.is_complete(data):
		return
	var zones := _playable_zones_for(data)
	if zones.size() <= 1:
		return
	var cur_zone := int(_slot_zone_selection.get(selected_column, zones[0]))
	var pos := zones.find(cur_zone)
	if pos < 0:
		pos = 0
	var nxt := clampi(pos + delta, 0, zones.size() - 1)
	if nxt != pos:
		_slot_zone_selection[selected_column] = zones[nxt]
		_refresh_all()
		MenuAudio.pick()


func _cycle_character(delta: int) -> void:
	if _characters.size() <= 1:
		return
	if selected_column == COL_DELETE:
		return
	if selected_column >= COL_FIRST_SLOT and selected_column <= COL_LAST_SLOT:
		var data := SaveStore.get_slot(selected_column)
		if bool(data.get("occupied", false)):
			return
	_col_char_index[selected_column] = posmod(_col_char_index[selected_column] + delta, _characters.size())
	_refresh_all()
	MenuAudio.pick()


## cue false: el sonido ya salió al tocar.
func _activate_selected(cue := true) -> bool:
	if phase == Phase.DELETE_SELECT:
		if selected_column < COL_FIRST_SLOT or selected_column > COL_LAST_SLOT:
			return false
		var data := SaveStore.get_slot(selected_column)
		if not bool(data.get("occupied", false)):
			return false
		confirm_slot = selected_column
		confirm_choice = 0 # foco inicial siempre en NO
		phase = Phase.DELETE_CONFIRM
		_refresh_all()
		MenuAudio.accept()
		return true

	if selected_column == COL_DELETE:
		phase = Phase.DELETE_SELECT
		var target_col := clampi(SaveStore.last_slot, COL_FIRST_SLOT, COL_LAST_SLOT)
		if not bool(SaveStore.get_slot(target_col).get("occupied", false)):
			var found := _first_occupied_column()
			if found >= COL_FIRST_SLOT:
				target_col = found
		selected_column = target_col
		_refresh_all()
		MenuAudio.eraser()
		return true

	var slot_num := selected_column
	var slot_data := SaveStore.get_slot(slot_num)
	if slot_num != COL_NO_SAVE and bool(slot_data.get("occupied", false)):
		if not SaveStore.start_session(slot_num):
			return false
		if SaveStore.is_complete(slot_data):
			var zones := _playable_zones_for(slot_data)
			var sel_zone := int(_slot_zone_selection.get(slot_num, zones[0] if not zones.is_empty() else -1))
			if zones.has(sel_zone) and sel_zone >= 0 and sel_zone < ActCatalog.ZONES.size():
				# Completada: la zona elegida se juega desde su primer acto sin perder COMPLETE.
				SaveStore.update_progress({"zone_id": str(ActCatalog.ZONES[sel_zone].get("id", "")), "act_index": 0})
		var char_id := str(slot_data.get("character_id", CharacterCatalog.default_character_id(_character_source)))
		var started := _begin_fade_to_session(slot_num, char_id, false)
		if started and cue:
			MenuAudio.start_game()
		return started

	if not CharacterCatalog.is_ready(str(selected_character_for_column(slot_num).get("id", "")), _character_source):
		return false
	confirm_choice = 0
	phase = Phase.FORM_SELECT
	_refresh_all()
	if cue:
		MenuAudio.accept()
	return true


## Crea la partida (o la sesión NO SAVE) con la forma elegida y la abre.
func _start_new_game(form: UserSettings.DoomsdayForm, cue: bool) -> void:
	var slot := SaveStore.NO_SAVE if selected_column == COL_NO_SAVE else selected_column
	var character := str(selected_character_for_column(selected_column).get("id", ""))
	phase = Phase.BROWSE
	confirm_choice = 0
	if SaveStore.new_game(slot, character, _character_source, form):
		if slot != SaveStore.NO_SAVE:
			_init_slot_zone(slot)
		_begin_fade_to_session(slot, character, true)
		if cue:
			_play_new_game_cue()
	_refresh_all()


func _play_new_game_cue() -> void:
	if selected_column == COL_NO_SAVE:
		MenuAudio.start_game()
	else:
		MenuAudio.new_game()


func _first_occupied_column() -> int:
	for col in range(COL_FIRST_SLOT, COL_LAST_SLOT + 1):
		if bool(SaveStore.get_slot(col).get("occupied", false)):
			return col
	return -1


func _begin_fade_to_session(slot: int, character_id: String, use_intro: bool) -> bool:
	var target := SaveStore.start_scene(slot)
	if use_intro:
		var intro := CharacterCatalog.start_cutscene(character_id, _character_source)
		if intro != "" and ActCatalog.scene_exists(intro):
			target = intro
	if target == "":
		return false
	MenuRoutes.set_selected_character(character_id)
	pending_slot = slot
	pending_scene_path = target
	pending_character_id = character_id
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
	MenuAudio.stop_music()
	MenuRoutes.register_act_launch(target, pending_character_id)
	if is_inside_tree():
		DebugLevelReturn.arm_for_level(get_tree())
	session_launched.emit(pending_slot, target, pending_character_id)
	scene_requested.emit(target)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			LevelGate.go(tree, target)


func _go_back_to_main_menu() -> void:
	DebugLevelReturn.disarm()
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_START)
	scene_requested.emit(main_menu_scene_path)
	if auto_change_scene and main_menu_scene_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(main_menu_scene_path)


func _apply_fade_visuals() -> void:
	MenuScreenSetup.show_fade(_fade_rect, phase == Phase.FADE_OUT, fade_tick, FADE_OUT_TICKS)


func _sync_views() -> void:
	var was_touch := touch_view().visible
	var shown := _views.sync(_prepare_touch_view)
	if was_touch and not shown:
		_refresh_all()
		classic_view().snap_camera()


## La táctil entra con la elegida a la vista, sin recorrido desde donde quedó.
func _prepare_touch_view() -> void:
	_push_touch_state()
	touch_view().snap_to_selection()
