class_name MainMenuScreen
extends Node2D
## Pantalla de menú principal (A85).
##
## Estado y reglas: qué filas hay, cuál está elegida o bloqueada, sonidos y rutas.
## Dibujan MainMenuClassicView (filas) o, con la pantalla táctil en uso,
## MainMenuTouchView (carrusel de medallones); el fondo y el encabezado MAIN MENU
## son comunes.

signal scene_requested(scene_path: String)
signal quit_requested

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const ROW_ID_CONTINUE := "continue"
const ROW_ID_START := "start_game"
const ROW_ID_TIME_ATTACK := "time_attack"
const ROW_ID_ACT_SELECT := "act_select"
const ROW_ID_SOUND_TEST := "sound_test"
const ROW_ID_OPTIONS := "options"
const ROW_ID_QUIT := "quit"

const ROW_DEFS := [
	{"id": ROW_ID_CONTINUE, "label": "CONTINUE"},
	{"id": ROW_ID_START, "label": "START GAME"},
	{"id": ROW_ID_TIME_ATTACK, "label": "TIME ATTACK"},
	{"id": ROW_ID_ACT_SELECT, "label": "ACT SELECT"},
	{"id": ROW_ID_SOUND_TEST, "label": "SOUND TEST"},
	{"id": ROW_ID_OPTIONS, "label": "OPTIONS"},
	{"id": ROW_ID_QUIT, "label": "EXIT"},
]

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
var auto_quit: bool = true

var title_scene_path: String = MenuRoutes.TITLE_SCENE
var continue_scene_path: String = ""
var start_game_scene_path: String = MenuRoutes.DATA_SELECT_SCENE
var time_attack_scene_path: String = MenuRoutes.TIME_ATTACK_SCENE:
	set(value):
		time_attack_scene_path = value
		if _setup_done:
			refresh_rows()
var act_select_scene_path: String = MenuRoutes.ACT_SELECT_SCENE:
	set(value):
		act_select_scene_path = value
		if _setup_done:
			refresh_rows()
var sound_test_scene_path: String = MenuRoutes.SOUND_TEST_SCENE
var options_scene_path: String = MenuRoutes.OPTIONS_SCENE

var selected_index: int = 0
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false

var _views := MenuViews.new()
## Las filas que se ven, en orden: {id, label, locked}.
var _visible_rows: Array[Dictionary] = []


func _ready() -> void:
	if not _setup_done:
		MenuViews.boot(self)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	_p_settings: UserSettings = null
) -> void:
	MenuScreenSetup.begin(self, p_size, p_mobile)
	selected_index = 0
	TouchAvailability.forget_buttons()

	_build_nodes()

	_setup_done = true
	ScreenOccupancy.register(self)
	refresh_rows()

	var target_row := MenuRoutes.consume_main_menu_row()
	if target_row != "":
		var found := visible_row_ids().find(target_row)
		if found >= 0:
			selected_index = found

	_apply_layout()
	_sync_views()
	# La fila de vuelta se elige después de crear la vista.
	_push_state()
	MenuAudio.enter()
	_prepare_continue()


## A245: el nivel que abriría CONTINUE se prepara al enseñarse el menú.
func _prepare_continue() -> void:
	var slot := SaveStore.last_slot
	if not auto_change_scene or slot == SaveStore.NO_SAVE \
			or not visible_row_ids().has(ROW_ID_CONTINUE) \
			or not bool(SaveStore.get_slot(slot).get("occupied", false)):
		return
	LevelGate.prepare_ahead(SaveStore.start_scene(slot))


func _physics_process(_delta: float) -> void:
	ScenePreloader.advance()
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	MenuScreenSetup.route_input(self, event)


func step() -> void:
	if not _setup_done:
		return
	_views.step(self)
	if _views.changed():
		_sync_views()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false

	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false

	event = _views.observe(event, _sync_views)
	if TouchAvailability.is_real_touch_event(event):
		return _views.take_touch(event)

	if touch_view().visible and TouchAvailability.is_touch_forced():
		return touch_view().handle_pad(event)

	return _views.classic_input(event)


func refresh_rows() -> void:
	var prev_id := selected_row_id()
	_visible_rows.clear()
	for def: Dictionary in ROW_DEFS:
		var id := str(def["id"])
		if _is_row_visible(id):
			_visible_rows.append({"id": id, "label": str(def["label"]), "locked": _is_row_locked(id)})

	selected_index = maxi(visible_row_ids().find(prev_id), 0)
	if _setup_done:
		_apply_layout()
		_push_state()


func is_mobile() -> bool:
	return _is_mobile


func background() -> MenuBackground:
	return _views.background


func header() -> MenuHeader:
	return _views.header


func classic_view() -> MainMenuClassicView:
	return _views.classic as MainMenuClassicView


func touch_view() -> MainMenuTouchView:
	return _views.touch as MainMenuTouchView


func visible_row_ids() -> Array[String]:
	var ids: Array[String] = []
	for row in _visible_rows:
		ids.append(str(row["id"]))
	return ids


func selected_row_id() -> String:
	if selected_index < 0 or selected_index >= _visible_rows.size():
		return ""
	return str(_visible_rows[selected_index]["id"])


func is_row_locked(row_id: String) -> bool:
	for row in _visible_rows:
		if str(row["id"]) == row_id:
			return bool(row["locked"])
	return _is_row_locked(row_id)


func all_visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not _setup_done:
		return out
	var view: Node2D = touch_view() if touch_view().visible else classic_view()
	out.assign(view.call("occupied_rects"))
	if header().rect().size != Vector2.ZERO:
		out.append(header().rect())
	return out


func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	if not _setup_done or not shown:
		return out
	return all_visible_rects()


func _build_nodes() -> void:
	MenuViews.clear(self)
	_views = MenuViews.new(missing_assets)
	_views.add_background(self, view_size)

	var classic := MainMenuClassicView.new()
	classic.show_hints = not _is_mobile
	classic.build(ROW_DEFS)
	_views.add_classic(self, classic)
	classic.row_stepped.connect(_move_selection)
	classic.row_clicked.connect(_on_classic_row_clicked)
	classic.accept_requested.connect(_on_classic_accept)
	classic.back_requested.connect(_go_back)

	_views.add_header(self, UiStyle.MAIN_MENU_HEADER_PATH, view_size)

	var touch := MainMenuTouchView.new()
	_views.add_touch(self, touch)
	touch.option_focused.connect(_on_touch_focused)
	touch.option_tapped.connect(_on_touch_tapped)
	touch.back_tapped.connect(_cue_back)
	touch.option_activated.connect(_on_touch_activated)
	touch.back_requested.connect(_go_back.bind(false))


func _push_state() -> void:
	classic_view().set_options(_visible_rows, selected_index)
	_push_touch_options()


func _push_touch_options() -> void:
	var options: Array[Dictionary] = []
	for row in _visible_rows:
		var option := row.duplicate()
		if str(row["id"]) == ROW_ID_CONTINUE:
			option["thumbnail"] = _saved_zone_thumbnail()
		options.append(option)
	touch_view().set_options(options, selected_index)
	_views.collect_missing(touch_view().missing_assets)


## Miniatura de la zona de la partida que abriría CONTINUE, o "" si no la hay.
func _saved_zone_thumbnail() -> String:
	var zone_id := str(SaveStore.get_slot(SaveStore.last_slot).get("zone_id", ""))
	for zone in ActCatalog.ZONES:
		if str(zone["id"]) == zone_id:
			return str(zone["miniatura"])
	return ""


func _select(index: int) -> void:
	selected_index = clampi(index, 0, maxi(_visible_rows.size() - 1, 0))
	classic_view().set_selected(selected_index)


func _on_touch_focused(index: int) -> void:
	_select(index)
	MenuAudio.cursor()


## El sonido sale al tocar; la opción se abre al acabar el parpadeo.
func _on_touch_tapped(index: int) -> void:
	_select(index)
	_cue_selected()


func _on_touch_activated(index: int) -> void:
	_select(index)
	_activate_selected(false)


func _on_classic_row_clicked(index: int) -> void:
	var moved := index != selected_index
	_select(index)
	if not bool(_visible_rows[index]["locked"]):
		_activate_selected()
	elif moved:
		MenuAudio.cursor()


func _on_classic_accept() -> void:
	if not _activate_selected():
		_views.refuse()


func _cue_selected() -> void:
	var row_id := selected_row_id()
	if row_id == ROW_ID_CONTINUE and _continue_enters_level():
		MenuAudio.start_game()
	elif row_id == ROW_ID_CONTINUE or row_id == ROW_ID_QUIT or _row_scene(row_id) != "":
		MenuAudio.accept()


func _row_scene(row_id: String) -> String:
	match row_id:
		ROW_ID_START:
			return start_game_scene_path
		ROW_ID_TIME_ATTACK:
			return time_attack_scene_path
		ROW_ID_ACT_SELECT:
			return act_select_scene_path
		ROW_ID_SOUND_TEST:
			return sound_test_scene_path
		ROW_ID_OPTIONS:
			return options_scene_path
	return ""


## Lo que hará _activate_continue(), sin abrir la sesión todavía.
func _continue_enters_level() -> bool:
	return continue_scene_path != "" or SaveStore.last_slot == SaveStore.NO_SAVE \
			or bool(SaveStore.get_slot(SaveStore.last_slot).get("occupied", false))


func _cue_back() -> void:
	if title_scene_path != "":
		MenuAudio.back()


func _go_back(cue := true) -> void:
	if cue:
		_cue_back()
	_go_to_scene(title_scene_path)


func _is_row_visible(row_id: String) -> bool:
	match row_id:
		ROW_ID_CONTINUE:
			return GameProgress.has_save()
		ROW_ID_SOUND_TEST:
			return GameProgress.is_debug_build()
		_:
			return true


func _is_row_locked(row_id: String) -> bool:
	match row_id:
		ROW_ID_TIME_ATTACK:
			return (not GameProgress.is_time_attack_unlocked()) or (not _scene_exists(time_attack_scene_path))
		ROW_ID_ACT_SELECT:
			return (not GameProgress.is_act_select_unlocked()) or (not _scene_exists(act_select_scene_path))
		_:
			return false


func _scene_exists(path: String) -> bool:
	if path == "":
		return false
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)


func _apply_layout() -> void:
	if not _setup_done:
		return
	_views.layout(view_size)


func _sync_views() -> void:
	# La táctil vuelve con la opción que se eligió con mando o teclado.
	_views.sync(_push_touch_options)
	if _setup_done:
		_apply_layout()


func _move_selection(delta: int) -> void:
	if _visible_rows.size() <= 1:
		return
	_select(posmod(selected_index + delta, _visible_rows.size()))
	MenuAudio.cursor()


## cue false: el sonido ya salió al tocar.
func _activate_selected(cue := true) -> bool:
	if _visible_rows.is_empty():
		return false
	var row: Dictionary = _visible_rows[selected_index]
	if bool(row["locked"]):
		return true
	var row_id := str(row["id"])
	match row_id:
		ROW_ID_CONTINUE:
			_activate_continue(cue)
		ROW_ID_START, ROW_ID_TIME_ATTACK, ROW_ID_ACT_SELECT, ROW_ID_OPTIONS:
			_accept_and_go(_row_scene(row_id), cue)
		ROW_ID_SOUND_TEST:
			if not GameProgress.is_debug_build():
				return false
			_accept_and_go(_row_scene(row_id), cue)
		ROW_ID_QUIT:
			if cue:
				MenuAudio.accept()
			quit_requested.emit()
			if auto_quit and is_inside_tree():
				var tree := get_tree()
				if tree != null:
					tree.quit()
		_:
			return false
	return true


func _activate_continue(cue := true) -> void:
	if continue_scene_path != "":
		_enter_level(continue_scene_path, cue)
		return
	if SaveStore.start_session(SaveStore.last_slot):
		var slot_data := SaveStore.get_slot(SaveStore.active_slot)
		var target := SaveStore.start_scene(SaveStore.active_slot)
		var char_id := str(slot_data.get("character_id", ""))
		MenuRoutes.register_act_launch(target, char_id)
		_enter_level(target, cue)
		return
	_accept_and_go(MenuRoutes.DATA_SELECT_SCENE, cue)


## CONTINUE entra sin fundido de pantalla: la música se corta en el acto.
func _enter_level(target: String, cue: bool) -> void:
	if target == "":
		return
	if cue:
		MenuAudio.start_game()
	MenuAudio.stop_music()
	_go_to_scene(target)


func _accept_and_go(target: String, cue: bool) -> void:
	if target == "":
		return
	if cue:
		MenuAudio.accept()
	_go_to_scene(target)


func _go_to_scene(target: String) -> void:
	if target == "":
		return
	if is_inside_tree():
		if not target.begins_with("res://menus/"):
			DebugLevelReturn.arm_for_level(get_tree())
		else:
			DebugLevelReturn.disarm()
	scene_requested.emit(target)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			LevelGate.go(tree, target)
