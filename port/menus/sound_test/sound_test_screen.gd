class_name SoundTestScreen
extends Node2D
## Pantalla Sound Test, disponible solo en compilaciones de depuración (A90).
##
## Reutiliza MenuBackground, MenuHeader, UiTabBar, UiText, UiBar, UiInput,
## UiInputHints, MenuTouchControls, AudioCatalog y GameAudio.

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

const MAX_VISIBLE_ROWS := 8
const ROW_STEP_Y := 16
const TAB_Y := 26
const LIST_TOP_Y := 44
const MARGIN_WIDE := 36
const MARGIN_CLASSIC := 16
const TAB_MARGIN_WIDE := 64
const TAB_MARGIN_CLASSIC := 36
const ARROW_TEXT := ">"
const ARROW_GAP := 4
const PANEL_NAME_BAR_GAP := 4
const BAR_TIME_GAP := 6
const TIME_PAIR_GAP := 8
const PANEL_BOTTOM_PAD := 4
const LIST_PANEL_GAP := 6
const TOUCH_MARGIN_PAD := 4
const MIN_PANEL_WIDTH := 208
const DRAG_THRESHOLD_PX := 6.0

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			if _background != null:
				_background.view_size = value
			if _touch_controls != null:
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

var _visible_row_count: int = MAX_VISIBLE_ROWS
var _content_left: int = MARGIN_WIDE
var _content_right: int = VIEW_WIDE.x - MARGIN_WIDE
var _text_left: int = MARGIN_WIDE
var _list_area_rect: Rect2 = Rect2()

var _now_playing_kind: NowPlayingKind = NowPlayingKind.NONE
var _manual_progress_override := false
## Ya se cortó el audio al pulsar atrás.
var _left := false

var _drag_active := false
var _drag_finger := -1
var _drag_is_mouse := false
var _drag_start_y := 0.0
var _drag_start_scroll := 0
var _drag_moved := false

var _background: MenuBackground = null
var _header: MenuHeader = null
var _tab_bar: UiTabBar = null
var _list_root: Node2D = null
var _row_labels: Array[UiText] = []
var _playing_arrow: UiText = null
var _panel_root: Node2D = null
var _now_name_text: UiText = null
var _progress_bar: UiBar = null
var _time_cur_text: UiText = null
var _time_tot_text: UiText = null
var _input_hints: UiInputHints = null
var _touch_controls: MenuTouchControls = null
var _touch_view: SoundTestTouchView = null
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()
## TouchAvailability.view_state() con el que está montada la pantalla.
var _view_state: Array = []


static func sanitize_name(raw: String) -> String:
	UiStyle.ensure_loaded()
	var upper := raw.to_upper()
	var out := ""
	for i in upper.length():
		var ch := upper.substr(i, 1)
		if ch == " " or UiStyle.has_glyph(ch):
			out += ch
		else:
			out += " "
	return out.strip_edges()


static func fit_text_width(text: String, max_width: int) -> String:
	return SoundTestTouchView.fit_text_width(text, max_width)


static func format_time(seconds: float) -> String:
	var total := maxi(int(floorf(maxf(seconds, 0.0))), 0)
	@warning_ignore("integer_division")
	var mins := total / 60
	var secs := total % 60
	return "%d:%02d" % [mins, secs]


static func progress_segments(position_sec: float, duration_sec: float) -> int:
	if duration_sec <= 0.0:
		return 0
	var ratio := clampf(position_sec / duration_sec, 0.0, 1.0)
	return clampi(int(roundf(ratio * float(UiStyle.BAR_SEGMENTS))), 0, UiStyle.BAR_SEGMENTS)


func _ready() -> void:
	if not _setup_done:
		var s := UserSettings.active()
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size, null, s)
		ScreenMode.apply_display(get_window(), size, s.fullscreen, s.scaling, _is_mobile)


func _exit_tree() -> void:
	if not _left and _audio != null and is_instance_valid(_audio):
		_audio.on_screen_exit()


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	p_settings: UserSettings = null,
	p_audio: GameAudio = null
) -> void:
	DebugLevelReturn.disarm()
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_settings = p_settings if p_settings != null else UserSettings.active()
	_audio = p_audio if p_audio != null else GameAudio.shared()

	missing_assets.clear()
	selected_tab = TAB_MUSIC
	selected_index = 0
	scroll_offset = 0
	_tab_selected_indices = [0, 0]
	_tab_scroll_offsets = [0, 0]
	_now_playing_kind = NowPlayingKind.NONE
	_manual_progress_override = false
	_left = false
	_reset_drag()

	_load_catalog()
	_clear_children()
	_build_nodes()

	_setup_done = true
	_sync_controls_and_hints()
	_apply_layout()
	_refresh_list_visuals()
	# Sigue la de los menús hasta que se reproduzca una pista.
	MenuAudio.enter(_audio)
	_sync_playback_ui()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func step() -> void:
	if not _setup_done:
		return
	var next := ScreenMode.follow_menu(get_window() if is_inside_tree() else null, view_size, _safe)
	if next != Vector2i.ZERO:
		view_size = next
	if _background != null:
		_background.step()
	if _touch_controls != null:
		_touch_controls.step()
	if TouchAvailability.view_state() != _view_state:
		_sync_controls_and_hints()
	if not _manual_progress_override:
		_sync_playback_ui()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false

	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false

	var touch_was_visible := _touch_view != null and _touch_view.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	_sync_controls_and_hints()

	event = TouchAvailability.as_pointer(event)
	if TouchAvailability.is_real_touch_event(event):
		# El toque que cambia de vista no activa nada.
		if touch_was_visible and _touch_view != null:
			_touch_view.handle_input(event)
		return _touch_view != null and _touch_view.visible

	if TouchAvailability.is_touch_forced() \
			and (_touch_view.is_blinking() or not UiInput.is_back(event)):
		return _touch_view.handle_pad(event)

	if _touch_controls != null and _touch_controls.handle_input(event):
		return true

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		if touch.pressed:
			return _on_pointer_press(touch.position, touch.index, false)
		return _on_pointer_release(touch.position, touch.index, false)

	if event is InputEventMouseButton:
		if _touch_view != null and _touch_view.visible:
			return false
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_scroll_by(-1)
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_scroll_by(1)
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				return _on_pointer_press(mb.position, -1, true)
			return _on_pointer_release(mb.position, -1, true)
		return false

	if event is InputEventMouseMotion:
		if _touch_view != null and _touch_view.visible:
			return false
		if _drag_active and _drag_is_mouse:
			return _on_pointer_drag((event as InputEventMouseMotion).position, -1, true)
		return false

	if UiInput.is_tab_prev(event):
		set_tab(TAB_MUSIC if selected_tab == TAB_SOUNDS else TAB_SOUNDS)
		return true
	if UiInput.is_tab_next(event):
		set_tab(TAB_SOUNDS if selected_tab == TAB_MUSIC else TAB_MUSIC)
		return true
	if UiInput.is_up(event):
		_move_selection(-1)
		return true
	if UiInput.is_down(event):
		_move_selection(1)
		return true
	if UiInput.is_left(event):
		_move_selection(-_visible_row_count)
		return true
	if UiInput.is_right(event):
		_move_selection(_visible_row_count)
		return true
	if UiInput.is_back(event):
		_go_back()
		return true
	if UiInput.is_accept(event):
		return _activate_selected()
	return false


func set_tab(tab_index: int) -> void:
	var clamped := clampi(tab_index, TAB_MUSIC, TAB_SOUNDS)
	if clamped == selected_tab and _tab_bar != null and _tab_bar.selected_index == clamped:
		return
	_tab_selected_indices[selected_tab] = selected_index
	_tab_scroll_offsets[selected_tab] = scroll_offset
	selected_tab = clamped
	selected_index = _tab_selected_indices[selected_tab]
	scroll_offset = _tab_scroll_offsets[selected_tab]
	if _tab_bar != null:
		_tab_bar.selected_index = selected_tab
	_clamp_selection_and_scroll()
	_refresh_list_visuals()
	MenuAudio.cursor(_audio)
	_sync_playback_ui()
	_push_touch_tabs()


func set_progress_display(position_sec: float, duration_sec: float) -> void:
	_manual_progress_override = true
	_apply_progress_values(position_sec, duration_sec)


func audio() -> GameAudio:
	return _audio


func header() -> MenuHeader:
	return _header


func tab_bar() -> UiTabBar:
	return _tab_bar


func progress_bar() -> UiBar:
	return _progress_bar


func now_name_node() -> UiText:
	return _now_name_text


func time_cur_node() -> UiText:
	return _time_cur_text


func time_tot_node() -> UiText:
	return _time_tot_text


func playing_arrow_node() -> UiText:
	return _playing_arrow


func input_hints() -> UiInputHints:
	return _input_hints


func touch_controls() -> MenuTouchControls:
	return _touch_controls


func touch_view() -> SoundTestTouchView:
	return _touch_view


func visible_row_count() -> int:
	return _visible_row_count


func current_items() -> Array[Dictionary]:
	return _music_items if selected_tab == TAB_MUSIC else _sound_items


func selected_item_id() -> String:
	var items := current_items()
	if selected_index < 0 or selected_index >= items.size():
		return ""
	return str(items[selected_index]["id"])


func row_hit_rect(slot_index: int) -> Rect2:
	if slot_index < 0 or slot_index >= _visible_row_count or slot_index >= _row_labels.size():
		return Rect2()
	var y := LIST_TOP_Y + slot_index * ROW_STEP_Y
	return Rect2(_content_left, y - 3, _content_right - _content_left, ROW_STEP_Y)


func all_visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _touch_view != null and _touch_view.visible:
		out.assign(_touch_view.occupied_rects())
		var touch_hr := _header.rect() if _header != null else Rect2()
		if touch_hr.size != Vector2.ZERO:
			out.append(touch_hr)
		return out
	var hr := _header.rect() if _header != null else Rect2()
	if hr.size != Vector2.ZERO:
		out.append(hr)
	if _tab_bar != null:
		for r in _tab_bar.text_rects():
			if r.size != Vector2.ZERO:
				out.append(r)
	for i in mini(_visible_row_count, _row_labels.size()):
		var tr := _text_rect(_row_labels[i])
		if tr.size != Vector2.ZERO:
			out.append(tr)
	var ar := _text_rect(_playing_arrow)
	if ar.size != Vector2.ZERO:
		out.append(ar)
	var nr := _text_rect(_now_name_text)
	if nr.size != Vector2.ZERO:
		out.append(nr)
	if _progress_bar != null and _progress_bar.visible:
		out.append(Rect2(_progress_bar.position, Vector2(UiStyle.BAR_WIDTH, UiStyle.BAR_HEIGHT)))
	var cr := _text_rect(_time_cur_text)
	if cr.size != Vector2.ZERO:
		out.append(cr)
	var tr_tot := _text_rect(_time_tot_text)
	if tr_tot.size != Vector2.ZERO:
		out.append(tr_tot)
	if _input_hints != null and _input_hints.visible:
		for r in _input_hints.visible_rects():
			out.append(r)
	if _touch_controls != null and _touch_controls.visible:
		for r in _touch_controls.occupied_rects():
			out.append(r)
	return out


func _load_catalog() -> void:
	_music_items.clear()
	_sound_items.clear()
	for entry in AudioCatalog.music_entries():
		var item := entry.duplicate()
		item["display_name"] = sanitize_name(str(entry.get("nombre", entry.get("id", ""))))
		_music_items.append(item)
	for entry in AudioCatalog.effect_entries():
		var item := entry.duplicate()
		item["display_name"] = sanitize_name(str(entry.get("nombre", entry.get("id", ""))))
		_sound_items.append(item)


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_row_labels.clear()
	_background = null
	_header = null
	_tab_bar = null
	_list_root = null
	_playing_arrow = null
	_panel_root = null
	_now_name_text = null
	_progress_bar = null
	_time_cur_text = null
	_time_tot_text = null
	_input_hints = null
	_touch_controls = null
	_touch_view = null


func _build_nodes() -> void:
	_background = MenuBackground.new()
	_background.name = "Background"
	_background.auto_step = false
	add_child(_background)
	_background.setup(view_size)
	for path in _background.missing_assets:
		missing_assets.append(path)

	_header = MenuHeader.new()
	_header.name = "Header"
	add_child(_header)
	_header.setup(UiStyle.SOUND_TEST_HEADER_PATH, view_size)
	for path in _header.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)

	_tab_bar = UiTabBar.new()
	_tab_bar.name = "TabBar"
	add_child(_tab_bar)
	_tab_bar.set_tabs(TAB_LABELS)
	_tab_bar.selected_index = selected_tab

	_list_root = Node2D.new()
	_list_root.name = "List"
	add_child(_list_root)

	_playing_arrow = UiText.new()
	_playing_arrow.name = "PlayingArrow"
	_playing_arrow.text = ARROW_TEXT
	_playing_arrow.selected = true
	_playing_arrow.align = UiText.Align.LEFT
	_playing_arrow.visible = false
	_list_root.add_child(_playing_arrow)

	for i in MAX_VISIBLE_ROWS:
		var lbl := UiText.new()
		lbl.name = "Row%d" % i
		lbl.align = UiText.Align.LEFT
		_list_root.add_child(lbl)
		_row_labels.append(lbl)

	_panel_root = Node2D.new()
	_panel_root.name = "NowPlaying"
	add_child(_panel_root)

	_now_name_text = UiText.new()
	_now_name_text.name = "NowName"
	_now_name_text.align = UiText.Align.LEFT
	_panel_root.add_child(_now_name_text)

	_progress_bar = UiBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.selected = true
	_progress_bar.value = 0
	_panel_root.add_child(_progress_bar)

	_time_cur_text = UiText.new()
	_time_cur_text.name = "TimeCur"
	_time_cur_text.selected = true
	_time_cur_text.align = UiText.Align.LEFT
	_time_cur_text.text = "0:00"
	_panel_root.add_child(_time_cur_text)

	_time_tot_text = UiText.new()
	_time_tot_text.name = "TimeTot"
	_time_tot_text.selected = false
	_time_tot_text.align = UiText.Align.RIGHT
	_time_tot_text.text = "0:00"
	_panel_root.add_child(_time_tot_text)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)

	_touch_controls = MenuTouchControls.new()
	_touch_controls.name = "MenuTouchControls"
	add_child(_touch_controls)
	_touch_controls.setup(view_size, _settings)
	_touch_controls.action_event_fallback.connect(_on_touch_fallback_event)
	for path in _touch_controls.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)
	_build_touch_view()


func _build_touch_view() -> void:
	_touch_view = SoundTestTouchView.new()
	_touch_view.name = "TouchView"
	add_child(_touch_view)
	_touch_view.visible = false
	_touch_view.tab_selected.connect(_on_touch_tab_selected)
	_touch_view.row_activated.connect(_on_touch_row_activated)
	_touch_view.playback_pressed.connect(_on_touch_playback_pressed)
	_touch_view.back_tapped.connect(_on_touch_back_tapped)
	_touch_view.back_requested.connect(_leave)
	_touch_view.row_moved.connect(_move_selection)
	_touch_view.cursor_moved.connect(func() -> void: MenuAudio.cursor(_audio))
	_touch_view.scrolled.connect(_on_touch_scrolled)


func _on_touch_fallback_event(ev: InputEventAction) -> void:
	handle_input(ev)


func _sync_controls_and_hints() -> void:
	var touch_shown := TouchAvailability.use_touch_view()
	_view_state = TouchAvailability.view_state()
	if _touch_controls != null:
		_touch_controls.suppressed = touch_shown or TouchAvailability.is_classic_forced()
		_touch_controls.sync_visibility()
	if _touch_view != null:
		_touch_view.show_cursor = TouchAvailability.show_cursor()
		_touch_view.set_active(touch_shown)
	if _tab_bar != null:
		_tab_bar.visible = not touch_shown
	if _list_root != null:
		_list_root.visible = not touch_shown
	if _panel_root != null:
		_panel_root.visible = not touch_shown
	if _input_hints != null:
		_input_hints.visible = (not _is_mobile) and (not touch_shown)
	if _setup_done:
		_apply_layout()


func _width_factor() -> float:
	return clampf(
		float(view_size.x - VIEW_CLASSIC.x) / float(VIEW_WIDE.x - VIEW_CLASSIC.x),
		0.0,
		1.0
	)


func _apply_layout() -> void:
	if not _setup_done:
		return

	if _header != null:
		_header.layout(view_size)
	var header_r := _header.rect() if _header != null else Rect2()
	if _input_hints != null and _input_hints.visible:
		_input_hints.layout(view_size, header_r)
	if _touch_view != null:
		_touch_view.set_layout(view_size, _header.bottom_y() if _header != null else MenuHeader.DEFAULT_HEIGHT)

	_safe = ScreenMode.safe_rect(view_size)
	var min_margin := ScreenMode.side_inset(view_size) + PANEL_BOTTOM_PAD
	var wf := _width_factor()
	var base_margin := maxi(roundi(lerpf(float(MARGIN_CLASSIC), float(MARGIN_WIDE), wf)), min_margin)
	var tab_margin := maxi(roundi(lerpf(float(TAB_MARGIN_CLASSIC), float(TAB_MARGIN_WIDE), wf)), min_margin)
	if _tab_bar != null:
		_tab_bar.layout(view_size.x, tab_margin, TAB_Y)

	var arrow_w := UiText.text_width(ARROW_TEXT)
	var left_edge := base_margin
	var right_edge := view_size.x - base_margin
	var bottom_limit := _safe.end.y - PANEL_BOTTOM_PAD

	if _input_hints != null and _input_hints.visible:
		bottom_limit = mini(bottom_limit, _input_hints.top_y() - PANEL_BOTTOM_PAD)

	if _touch_controls != null and _touch_controls.visible:
		var touch_rects := _touch_controls.occupied_rects()
		if not touch_rects.is_empty():
			var half_x := float(view_size.x) * 0.5
			var safe_left := left_edge
			var safe_right := right_edge
			var touch_top := view_size.y
			for r in touch_rects:
				touch_top = mini(touch_top, int(floorf(r.position.y)))
				if r.get_center().x < half_x:
					safe_left = maxi(safe_left, int(ceilf(r.end.x)) + TOUCH_MARGIN_PAD)
				else:
					safe_right = mini(safe_right, int(floorf(r.position.x)) - TOUCH_MARGIN_PAD)
			if safe_right - (safe_left + arrow_w + ARROW_GAP) >= MIN_PANEL_WIDTH:
				left_edge = safe_left
				right_edge = safe_right
			else:
				bottom_limit = mini(bottom_limit, touch_top - PANEL_BOTTOM_PAD)

	_content_left = left_edge
	_content_right = right_edge
	_text_left = _content_left + arrow_w + ARROW_GAP

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var panel_h := text_h + PANEL_NAME_BAR_GAP + UiStyle.BAR_HEIGHT
	var panel_top := bottom_limit - panel_h
	var avail_list_h := panel_top - LIST_TOP_Y - LIST_PANEL_GAP
	if avail_list_h >= text_h:
		@warning_ignore("integer_division")
		_visible_row_count = clampi((avail_list_h - text_h) / ROW_STEP_Y + 1, 1, MAX_VISIBLE_ROWS)
	else:
		_visible_row_count = 1

	var list_h := (_visible_row_count - 1) * ROW_STEP_Y + text_h
	_list_area_rect = Rect2(_content_left, LIST_TOP_Y - 3, _content_right - _content_left, list_h + 6)

	for i in _row_labels.size():
		var lbl := _row_labels[i]
		lbl.position = Vector2(_text_left, LIST_TOP_Y + i * ROW_STEP_Y)

	var bar_y := panel_top + text_h + PANEL_NAME_BAR_GAP
	@warning_ignore("integer_division")
	var time_y := bar_y + (UiStyle.BAR_HEIGHT - text_h) / 2
	_now_name_text.position = Vector2(_text_left, panel_top)
	_progress_bar.position = Vector2(_text_left, bar_y)
	_time_cur_text.position = Vector2(_text_left + UiStyle.BAR_WIDTH + BAR_TIME_GAP, time_y)
	_time_tot_text.position = Vector2(_content_right, time_y)

	_clamp_selection_and_scroll()
	_refresh_list_visuals()
	if not _manual_progress_override:
		_sync_playback_ui()
	else:
		_refresh_now_name_truncation()
	_push_touch_tabs()


func _clamp_selection_and_scroll() -> void:
	var count := current_items().size()
	if count <= 0:
		selected_index = 0
		scroll_offset = 0
		return
	selected_index = clampi(selected_index, 0, count - 1)
	var max_scroll := maxi(0, count - _visible_row_count)
	scroll_offset = clampi(scroll_offset, 0, max_scroll)
	if selected_index < scroll_offset:
		scroll_offset = selected_index
	elif selected_index >= scroll_offset + _visible_row_count:
		scroll_offset = selected_index - _visible_row_count + 1
	scroll_offset = clampi(scroll_offset, 0, max_scroll)


func _refresh_list_visuals() -> void:
	var items := current_items()
	var max_text_w := maxi(0, _content_right - _text_left)
	var playing_id := _playing_id_for_current_tab()
	_playing_arrow.visible = false

	for i in _row_labels.size():
		var lbl := _row_labels[i]
		if i >= _visible_row_count:
			lbl.visible = false
			continue
		var item_idx := scroll_offset + i
		if item_idx < 0 or item_idx >= items.size():
			lbl.visible = false
			continue
		var entry: Dictionary = items[item_idx]
		lbl.visible = true
		lbl.text = fit_text_width(str(entry["display_name"]), max_text_w)
		lbl.selected = (item_idx == selected_index)
		if playing_id != "" and str(entry["id"]) == playing_id:
			_playing_arrow.visible = true
			_playing_arrow.position = Vector2(_content_left, lbl.position.y)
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

	var max_w := maxi(0, _content_right - _text_left)
	var clean := ""
	if active_id != "":
		var entry := AudioCatalog.get_entry(active_id)
		clean = sanitize_name(str(entry.get("nombre", active_id)))
		_now_name_text.text = fit_text_width(clean, max_w)
	else:
		_now_name_text.text = ""

	_apply_progress_values(pos, dur)
	_refresh_playing_arrow()
	if _touch_view != null:
		_touch_view.set_playing(_playing_id_for_current_tab())
		_touch_view.set_playback(
			clean,
			progress_segments(pos, dur),
			format_time(pos),
			format_time(dur),
			_now_playing_kind == NowPlayingKind.MUSIC and _audio.is_music_playing(),
			_audio.music_paused()
		)


func _refresh_now_name_truncation() -> void:
	var max_w := maxi(0, _content_right - _text_left)
	_now_name_text.text = fit_text_width(_now_name_text.text, max_w)


func _apply_progress_values(position_sec: float, duration_sec: float) -> void:
	_progress_bar.value = progress_segments(position_sec, duration_sec)
	_time_cur_text.text = format_time(position_sec)
	_time_tot_text.text = format_time(duration_sec)


func _refresh_playing_arrow() -> void:
	var items := current_items()
	var playing_id := _playing_id_for_current_tab()
	_playing_arrow.visible = false
	if playing_id == "":
		return
	for i in mini(_visible_row_count, _row_labels.size()):
		var item_idx := scroll_offset + i
		if item_idx >= 0 and item_idx < items.size() and str(items[item_idx]["id"]) == playing_id:
			_playing_arrow.visible = true
			_playing_arrow.position = Vector2(_content_left, _row_labels[i].position.y)
			return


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


func _scroll_by(delta: int) -> void:
	var count := current_items().size()
	var max_scroll := maxi(0, count - _visible_row_count)
	var next_scroll := clampi(scroll_offset + delta, 0, max_scroll)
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
	selected_index = clampi(selected_index, scroll_offset, mini(count - 1, scroll_offset + _visible_row_count - 1))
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


func _on_touch_row_activated(index: int) -> void:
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
	if _touch_view != null:
		_touch_view.set_tabs(TAB_LABELS, selected_tab)


func _push_touch_list() -> void:
	if _touch_view != null:
		_touch_view.set_list(current_items(), selected_index, scroll_offset)


func _reset_drag() -> void:
	_drag_active = false
	_drag_finger = -1
	_drag_is_mouse = false
	_drag_start_y = 0.0
	_drag_start_scroll = 0
	_drag_moved = false


func _on_pointer_press(pos: Vector2, finger: int, is_mouse: bool) -> bool:
	if _tab_bar != null:
		var hit_tab := _tab_bar.hit_test(pos)
		if hit_tab >= 0:
			set_tab(hit_tab)
			return true
	if _list_area_rect.has_point(pos):
		_drag_active = true
		_drag_finger = finger
		_drag_is_mouse = is_mouse
		_drag_start_y = pos.y
		_drag_start_scroll = scroll_offset
		_drag_moved = false
		return true
	return false


func _on_pointer_drag(pos: Vector2, finger: int, is_mouse: bool) -> bool:
	if not _drag_active or _drag_is_mouse != is_mouse or _drag_finger != finger:
		return false
	var dy := pos.y - _drag_start_y
	if not _drag_moved and absf(dy) >= DRAG_THRESHOLD_PX:
		_drag_moved = true
	if _drag_moved:
		var delta_rows := int(roundf(-dy / float(ROW_STEP_Y)))
		var count := current_items().size()
		var max_scroll := maxi(0, count - _visible_row_count)
		var next_scroll := clampi(_drag_start_scroll + delta_rows, 0, max_scroll)
		if next_scroll != scroll_offset:
			scroll_offset = next_scroll
			_drag_selection_into_view()
			_refresh_list_visuals()
	return true


func _on_pointer_release(pos: Vector2, finger: int, is_mouse: bool) -> bool:
	if not _drag_active or _drag_is_mouse != is_mouse or _drag_finger != finger:
		return false
	var was_moved := _drag_moved
	_reset_drag()
	if not was_moved:
		var items := current_items()
		for i in _visible_row_count:
			if row_hit_rect(i).has_point(pos):
				var item_idx := scroll_offset + i
				if item_idx >= 0 and item_idx < items.size():
					selected_index = item_idx
					_refresh_list_visuals()
					_activate_selected()
				return true
	return true


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)
