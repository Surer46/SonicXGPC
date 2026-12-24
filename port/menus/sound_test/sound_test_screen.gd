class_name SoundTestScreen
extends Node2D
## Pantalla Sound Test, disponible solo en compilaciones de depuración (A90).
##
## Estado y reglas: catálogo, pestaña, fila elegida, reproducción y salida.
## Dibujan SoundTestClassicView o SoundTestTouchView; el fondo y el encabezado son
## comunes.

signal scene_requested(scene_path: String)

enum NowPlayingKind {
	NONE,
	MUSIC,
	EFFECT,
}

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const TAB_MUSIC := 0
const TAB_SOUNDS := 1
const TAB_LABELS: Array[String] = ["MUSIC", "SOUNDS"]

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			_views.resize(value)
			_touch_controls.view_size = value
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var selected_tab: int = TAB_MUSIC
var selected_index: int = 0
var scroll_offset: int = 0
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _settings: UserSettings = null
var _audio: GameAudio = null

var _music_items: Array[Dictionary] = []
var _sound_items: Array[Dictionary] = []
var _tab_selected_indices: Array[int] = [0, 0]
var _tab_scroll_offsets: Array[int] = [0, 0]

var _now_playing_kind: NowPlayingKind = NowPlayingKind.NONE
var _manual_progress_override := false
## Ya se cortó el audio al pulsar atrás.
var _left := false

var _views := MenuViews.new()
var _touch_controls: MenuTouchControls = null


static func progress_segments(position_sec: float, duration_sec: float) -> int:
	if duration_sec <= 0.0:
		return 0
	var ratio := clampf(position_sec / duration_sec, 0.0, 1.0)
	return clampi(int(roundf(ratio * float(UiStyle.BAR_SEGMENTS))), 0, UiStyle.BAR_SEGMENTS)


func _notification(what: int) -> void:
	MenuGoBack.handle_notification(self, what, _on_go_back_request)


func _on_go_back_request() -> void:
	if not _setup_done or _left or touch_view().is_blinking():
		return
	_on_touch_back_tapped()
	_leave()


func _ready() -> void:
	if not _setup_done:
		MenuViews.boot(self)


func _exit_tree() -> void:
	if not _left and _audio != null and is_instance_valid(_audio):
		_audio.on_screen_exit()


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	p_settings: UserSettings = null,
	p_audio: GameAudio = null
) -> void:
	MenuScreenSetup.begin(self, p_size, p_mobile)
	_settings = p_settings if p_settings != null else UserSettings.active()
	_audio = p_audio if p_audio != null else GameAudio.shared()

	selected_tab = TAB_MUSIC
	selected_index = 0
	scroll_offset = 0
	_tab_selected_indices = [0, 0]
	_tab_scroll_offsets = [0, 0]
	_now_playing_kind = NowPlayingKind.NONE
	_manual_progress_override = false
	_left = false

	_load_catalog()
	_build_nodes()

	_setup_done = true
	ScreenOccupancy.register(self)
	_sync_views()
	_apply_layout()
	_refresh_list_visuals()
	# Sigue la de los menús hasta que se reproduzca una pista.
	MenuAudio.enter(_audio)
	_sync_playback_ui()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	MenuScreenSetup.route_input(self, event)


func step() -> void:
	if not _setup_done:
		return
	_views.step(self)
	_touch_controls.step()
	if _views.changed():
		_sync_views()
	if not _manual_progress_override:
		_sync_playback_ui()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false

	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false

	event = _views.observe(event, _sync_views)
	if TouchAvailability.is_real_touch_event(event):
		return _views.take_touch(event)

	if TouchAvailability.is_touch_forced() \
			and (touch_view().is_blinking() or not UiInput.is_back(event)):
		return touch_view().handle_pad(event)

	if _touch_controls.handle_input(event):
		return true

	return _views.classic_input(event)


func set_tab(tab_index: int) -> void:
	var clamped := clampi(tab_index, TAB_MUSIC, TAB_SOUNDS)
	if clamped == selected_tab and classic_view().tab_bar().selected_index == clamped:
		return
	_tab_selected_indices[selected_tab] = selected_index
	_tab_scroll_offsets[selected_tab] = scroll_offset
	selected_tab = clamped
	selected_index = _tab_selected_indices[selected_tab]
	scroll_offset = _tab_scroll_offsets[selected_tab]
	classic_view().set_tabs(TAB_LABELS, selected_tab)
	_clamp_selection_and_scroll()
	_refresh_list_visuals()
	MenuAudio.cursor(_audio)
	_sync_playback_ui()
	_push_touch_tabs()


func set_progress_display(position_sec: float, duration_sec: float) -> void:
	_manual_progress_override = true
	classic_view().set_progress(
		progress_segments(position_sec, duration_sec),
		SoundTestText.format_time(position_sec),
		SoundTestText.format_time(duration_sec)
	)


func audio() -> GameAudio:
	return _audio


func header() -> MenuHeader:
	return _views.header


func touch_controls() -> MenuTouchControls:
	return _touch_controls


func classic_view() -> SoundTestClassicView:
	return _views.classic as SoundTestClassicView


func touch_view() -> SoundTestTouchView:
	return _views.touch as SoundTestTouchView


func current_items() -> Array[Dictionary]:
	return _music_items if selected_tab == TAB_MUSIC else _sound_items


func selected_item_id() -> String:
	var items := current_items()
	if selected_index < 0 or selected_index >= items.size():
		return ""
	return str(items[selected_index]["id"])


func all_visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not _setup_done:
		return out
	var touch_shown := touch_view().visible
	var view: Node2D = touch_view() if touch_shown else classic_view()
	out.assign(view.call("occupied_rects"))
	if header().rect().size != Vector2.ZERO:
		out.append(header().rect())
	if not touch_shown and _touch_controls.visible:
		out.append_array(_touch_controls.occupied_rects())
	return out


func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	if not _setup_done or not shown:
		return out
	return all_visible_rects()


func _load_catalog() -> void:
	_music_items.clear()
	_sound_items.clear()
	for entry in AudioCatalog.music_entries():
		_music_items.append(_catalog_item(entry))
	for entry in AudioCatalog.effect_entries():
		_sound_items.append(_catalog_item(entry))


func _catalog_item(entry: Dictionary) -> Dictionary:
	var item := entry.duplicate()
	item["display_name"] = SoundTestText.sanitize_name(str(entry.get("nombre", entry.get("id", ""))))
	return item


func _build_nodes() -> void:
	MenuViews.clear(self)
	_views = MenuViews.new(missing_assets)
	_views.add_background(self, view_size)
	_views.add_header(self, UiStyle.SOUND_TEST_HEADER_PATH, view_size)
	_build_classic_view()

	_touch_controls = MenuTouchControls.new()
	_touch_controls.name = "MenuTouchControls"
	add_child(_touch_controls)
	_touch_controls.setup(view_size, _settings)
	_touch_controls.action_event_fallback.connect(_on_touch_fallback_event)
	_views.collect_missing(_touch_controls.missing_assets)
	_build_touch_view()


func _build_classic_view() -> void:
	var view := SoundTestClassicView.new()
	view.show_hints = not _is_mobile
	view.set_tabs(TAB_LABELS, selected_tab)
	_views.add_classic(self, view)
	view.tab_selected.connect(set_tab)
	view.tab_stepped.connect(_step_tab)
	view.row_moved.connect(_move_selection)
	view.row_activated.connect(_on_row_activated)
	view.scrolled.connect(_scroll_to)
	view.accept_requested.connect(_on_classic_accept)
	view.back_requested.connect(_go_back)


func _build_touch_view() -> void:
	var view := SoundTestTouchView.new()
	_views.add_touch(self, view)
	view.tab_selected.connect(_on_touch_tab_selected)
	view.row_activated.connect(_on_row_activated)
	view.playback_pressed.connect(_on_touch_playback_pressed)
	view.back_tapped.connect(_on_touch_back_tapped)
	view.back_requested.connect(_leave)
	view.row_moved.connect(_move_selection)
	view.cursor_moved.connect(func() -> void: MenuAudio.cursor(_audio))
	view.scrolled.connect(_on_touch_scrolled)


func _on_touch_fallback_event(ev: InputEventAction) -> void:
	handle_input(ev)


func _sync_views() -> void:
	_touch_controls.suppressed = TouchAvailability.use_touch_view() or TouchAvailability.is_classic_forced()
	_touch_controls.sync_visibility()
	_views.sync()
	if _setup_done:
		_apply_layout()


func _apply_layout() -> void:
	if not _setup_done:
		return

	var avoid: Array[Rect2] = []
	if _touch_controls.visible:
		avoid.assign(_touch_controls.occupied_rects())
	classic_view().avoid_rects = avoid
	_views.layout(view_size)

	_clamp_selection_and_scroll()
	_refresh_list_visuals()
	if not _manual_progress_override:
		_sync_playback_ui()
	_push_touch_tabs()


func _clamp_selection_and_scroll() -> void:
	var count := current_items().size()
	if count <= 0:
		selected_index = 0
		scroll_offset = 0
		return
	var rows := classic_view().visible_row_count()
	selected_index = clampi(selected_index, 0, count - 1)
	var max_scroll := maxi(0, count - rows)
	scroll_offset = clampi(scroll_offset, 0, max_scroll)
	if selected_index < scroll_offset:
		scroll_offset = selected_index
	elif selected_index >= scroll_offset + rows:
		scroll_offset = selected_index - rows + 1
	scroll_offset = clampi(scroll_offset, 0, max_scroll)


func _refresh_list_visuals() -> void:
	classic_view().set_playing(_playing_id_for_current_tab())
	classic_view().set_list(current_items(), selected_index, scroll_offset)
	_push_touch_list()


func _playing_id_for_current_tab() -> String:
	if _audio == null:
		return ""
	if selected_tab == TAB_MUSIC:
		return _audio.current_music_id() if _audio.is_music_playing() else ""
	return _audio.last_effect_id() if _audio.is_effect_playing() else ""


func _sync_playback_ui() -> void:
	if _audio == null:
		return
	var active_id := ""
	var pos := 0.0
	var dur := 0.0

	if _now_playing_kind == NowPlayingKind.EFFECT and _audio.is_effect_playing():
		active_id = _audio.last_effect_id()
		pos = _audio.last_effect_position()
		dur = _audio.last_effect_duration()
	elif _audio.is_music_playing():
		_now_playing_kind = NowPlayingKind.MUSIC
		active_id = _audio.current_music_id()
		pos = _audio.music_position()
		dur = _audio.music_duration()
	else:
		_now_playing_kind = NowPlayingKind.NONE

	var clean := ""
	if active_id != "":
		var entry := AudioCatalog.get_entry(active_id)
		clean = SoundTestText.sanitize_name(str(entry.get("nombre", active_id)))

	var playing_id := _playing_id_for_current_tab()
	var music_active := _now_playing_kind == NowPlayingKind.MUSIC and _audio.is_music_playing()
	for view: Node2D in [classic_view(), touch_view()]:
		view.call("set_playing", playing_id)
		view.call(
			"set_playback", clean, progress_segments(pos, dur),
			SoundTestText.format_time(pos), SoundTestText.format_time(dur),
			music_active, _audio.music_paused()
		)


func _step_tab(_delta: int) -> void:
	# Con dos pestañas, adelante y atrás llevan a la otra.
	set_tab(TAB_MUSIC if selected_tab == TAB_SOUNDS else TAB_SOUNDS)


func _move_selection(delta: int) -> void:
	var count := current_items().size()
	if count <= 0:
		return
	var next_idx := clampi(selected_index + delta, 0, count - 1)
	if next_idx == selected_index:
		return
	selected_index = next_idx
	_clamp_selection_and_scroll()
	_refresh_list_visuals()
	MenuAudio.cursor(_audio)


## Rueda o arrastre de la vista clásica.
func _scroll_to(first_row: int) -> void:
	var max_scroll := maxi(0, current_items().size() - classic_view().visible_row_count())
	var next_scroll := clampi(first_row, 0, max_scroll)
	if next_scroll == scroll_offset:
		return
	scroll_offset = next_scroll
	_drag_selection_into_view()
	_refresh_list_visuals()


## Tras desplazar la lista, arrastra el cursor a la ventana visible.
func _drag_selection_into_view() -> void:
	var count := current_items().size()
	if count <= 0:
		return
	var previous := selected_index
	var last := scroll_offset + classic_view().visible_row_count() - 1
	selected_index = clampi(selected_index, scroll_offset, mini(count - 1, last))
	if selected_index != previous:
		MenuAudio.cursor(_audio)


func _activate_selected() -> bool:
	var items := current_items()
	if selected_index < 0 or selected_index >= items.size() or _audio == null:
		return false
	var id := str(items[selected_index]["id"])
	_manual_progress_override = false
	if selected_tab == TAB_MUSIC:
		if _audio.is_music_playing() and _audio.current_music_id() == id:
			_audio.stop_music()
			if _now_playing_kind == NowPlayingKind.MUSIC:
				_now_playing_kind = NowPlayingKind.NONE
		else:
			if _audio.play_music(id, true, false):
				_now_playing_kind = NowPlayingKind.MUSIC
	else:
		if _audio.play_effect(id):
			_now_playing_kind = NowPlayingKind.EFFECT
	_sync_playback_ui()
	return true


func _on_classic_accept() -> void:
	if not _activate_selected():
		_views.refuse()


func _go_back() -> void:
	_stop_for_exit()
	MenuAudio.back_on_next_screen()
	_leave()


func _stop_for_exit() -> void:
	if _audio != null:
		_audio.stop_all()
	_left = true
	_now_playing_kind = NowPlayingKind.NONE


func _leave() -> void:
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_SOUND_TEST)
	scene_requested.emit(main_menu_scene_path)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(main_menu_scene_path)


func _on_touch_tab_selected(index: int) -> void:
	if index == selected_tab:
		MenuAudio.cursor(_audio)
	else:
		set_tab(index)


## Clic o toque en una fila: la elige y la activa.
func _on_row_activated(index: int) -> void:
	var items := current_items()
	if index < 0 or index >= items.size():
		return
	selected_index = index
	_refresh_list_visuals()
	_activate_selected()


func _on_touch_playback_pressed() -> void:
	if _audio == null:
		return
	if _now_playing_kind == NowPlayingKind.EFFECT and _audio.is_effect_playing():
		# Un efecto se repite; no lleva sonido de menú encima.
		_audio.play_effect(_audio.last_effect_id())
	elif _audio.is_music_playing():
		_audio.set_music_paused(not _audio.music_paused())
		MenuAudio.cursor(_audio)
	else:
		# Nada sonando: reproduce lo elegido, como la fila.
		_activate_selected()
	_sync_playback_ui()


## Botón redondo: «volver» suena ya, sin audio debajo; se sale tras el parpadeo.
func _on_touch_back_tapped() -> void:
	_stop_for_exit()
	MenuAudio.back(_audio)


func _on_touch_scrolled(first_row: int) -> void:
	var count := current_items().size()
	scroll_offset = clampi(first_row, 0, maxi(count - 1, 0))
	_tab_scroll_offsets[selected_tab] = scroll_offset


func _push_touch_tabs() -> void:
	touch_view().set_tabs(TAB_LABELS, selected_tab)


func _push_touch_list() -> void:
	touch_view().set_list(current_items(), selected_index, scroll_offset)
