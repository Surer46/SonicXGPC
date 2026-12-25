class_name SpecialStageHud
extends CanvasLayer
## HUD de la fase especial: marcador de la demo de 2007 (discos RINGS y TIME) y
## tarjeta de entrada (#26-#32), anclados a los bordes de la zona segura.
## Solo lectura de SpecialStageRun; nunca modifica la simulación.

var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
## Altura superior reservada (botón táctil de pausa centrado arriba).
var top_clearance_y: float = 0.0

var _run: SpecialStageRun = null
var _results: SpecialStageResults = null
var _safe_rect := Rect2i()

var _root: Node2D = null
var _rings_group: Node2D = null
var _rings_value: SpecialStageCounter = null
var _goal_value: SpecialStageCounter = null
var _time_group: Node2D = null
var _time_value: SpecialStageCounter = null

var _card_group: Node2D = null
var _card_ribbon: Sprite2D = null
var _card_word1: Sprite2D = null
var _card_word2: Sprite2D = null
var _card_ribbon_frame: float = 0.0

var _last_rings: int = -1
var _last_goal: int = -1


func _init() -> void:
	name = "SpecialStageHud"
	layer = SpecialStageConstants.HUD_LAYER


func setup(
	p_run: SpecialStageRun,
	p_results: SpecialStageResults,
	p_view_size: Vector2i
) -> void:
	_run = p_run
	_results = p_results
	view_size = p_view_size
	_card_ribbon_frame = 0.0
	_last_rings = -1
	_last_goal = -1
	_ensure_nodes()
	ScreenOccupancy.register(self)
	set_view_size(view_size)
	sync()


func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	_safe_rect = ScreenMode.safe_rect(view_size)
	_layout_rings_counter()
	_update_card()


func step_visual(dt: float) -> void:
	if _run == null:
		return
	var anim := SpecialStageAssets.get_animation(SpecialStageConstants.OBJ_CARD_RIBBON, 0)
	var frames: Array = anim.get("frames", [])
	if frames.size() > 1:
		var spd := float(anim.get("max_speed", 50)) / SpecialStageConstants.ANIM_SPEED_SCALE
		_card_ribbon_frame = fposmod(_card_ribbon_frame + spd * dt, float(frames.size()))
	sync()


func sync() -> void:
	if _run == null or _root == null:
		return
	var hide_all := _results != null and _results.active
	var fade := clampf(float(_run.roads.start_fade_ticks - SpecialStageConstants.HUD_SHOW_TICK)
			/ SpecialStageConstants.HUD_FADE_TICKS, 0.0, 1.0)
	for group: Node2D in [_rings_group, _time_group]:
		group.visible = not hide_all and fade > 0.0
		group.modulate.a = fade
	if not hide_all:
		if _run.rings != _last_rings or _run.ring_goal != _last_goal:
			_last_rings = _run.rings
			_last_goal = _run.ring_goal
			_rings_value.text = str(_run.rings)
			_goal_value.text = str(_run.ring_goal)
			_layout_rings_counter()
		_time_value.text = str(_run.seconds_left())
	_update_card()


func is_card_visible() -> bool:
	return _card_group != null and _card_group.visible


func rings_counter_rect() -> Rect2:
	return _panel_rect(_rings_group, SpecialStageConstants.HUD_RINGS_PANEL)


func time_counter_rect() -> Rect2:
	return _panel_rect(_time_group, SpecialStageConstants.HUD_TIME_PANEL)


static func _panel_rect(group: Node2D, panel: Rect2) -> Rect2:
	if group == null or not group.visible:
		return Rect2()
	return Rect2(group.position + panel.position, panel.size)


func card_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not is_card_visible():
		return out
	for sp in [_card_ribbon, _card_word1, _card_word2]:
		if sp != null and sp.visible and sp.texture != null:
			out.append(Rect2(sp.position, sp.texture.get_size()))
	return out


func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for rect in [rings_counter_rect(), time_counter_rect()]:
		if rect.has_area():
			out.append(rect)
	return out


func _ensure_nodes() -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "HudRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	_rings_group = Node2D.new()
	_rings_group.name = "RingsCounter"
	_root.add_child(_rings_group)

	_add_panel_sprite(_rings_group, "rings", SpecialStageConstants.HUD_RINGS_PANEL.position)
	_add_panel_sprite(_rings_group, "slash", SpecialStageConstants.HUD_SLASH_POS)
	_rings_value = _add_counter(_rings_group, "RingsValue", SpecialStageConstants.HUD_RINGS_POS)
	_goal_value = _add_counter(_rings_group, "GoalValue", SpecialStageConstants.HUD_GOAL_POS)

	_time_group = Node2D.new()
	_time_group.name = "TimeCounter"
	_root.add_child(_time_group)
	_add_panel_sprite(_time_group, "time", SpecialStageConstants.HUD_TIME_PANEL.position)
	_time_value = _add_counter(_time_group, "TimeValue", SpecialStageConstants.HUD_TIME_POS)
	_time_value.big = true

	_card_group = Node2D.new()
	_card_group.name = "EntryCard"
	_root.add_child(_card_group)

	_card_ribbon = _make_card_sprite("CardRibbon", SpecialStageConstants.OBJ_CARD_RIBBON)
	_card_word1 = _make_card_sprite("CardWord1", SpecialStageConstants.OBJ_CARD_WORD1)
	_card_word2 = _make_card_sprite("CardWord2", SpecialStageConstants.OBJ_CARD_WORD2)


static func _add_panel_sprite(group: Node2D, file: String, pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.name = file.capitalize()
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = load(SpecialStageConstants.HUD_ASSETS + file + ".png")
	sp.position = pos
	group.add_child(sp)


static func _add_counter(group: Node2D, node_name: String, pos: Vector2) -> SpecialStageCounter:
	var counter := SpecialStageCounter.new()
	counter.name = node_name
	counter.position = pos
	group.add_child(counter)
	return counter


func _make_card_sprite(node_name: String, obj_name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = SpecialStageAssets.get_texture(SpecialStageAssets.get_frame_handle(obj_name, 0, 0))
	_card_group.add_child(sp)
	return sp


func _layout_rings_counter() -> void:
	if _rings_group == null:
		return
	_rings_group.position = Vector2(
		float(_safe_rect.position.x),
		floorf((float(view_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	)
	_time_group.position = Vector2(
		float(_safe_rect.end.x) - SpecialStageConstants.BASE_VIEW_WIDTH, _rings_group.position.y)


func _update_card() -> void:
	if _card_group == null or _run == null:
		return
	var t := _run.roads.start_fade_ticks
	var hide_card := t >= SpecialStageConstants.CARD_EXIT_END_TICK or (_results != null and _results.active)
	_card_group.visible = not hide_card
	if hide_card:
		return

	var ribbon_h := SpecialStageAssets.get_frame_handle(
		SpecialStageConstants.OBJ_CARD_RIBBON,
		0,
		int(_card_ribbon_frame)
	)
	_card_ribbon.texture = SpecialStageAssets.get_texture(ribbon_h)
	var ribbon_w := float(_card_ribbon.texture.get_width()) if _card_ribbon.texture != null else 98.0
	var ribbon_rest_x := float(_safe_rect.position.x)
	var ribbon_off := _slide_offset(
		t,
		SpecialStageConstants.CARD_ENTER_START_TICK,
		SpecialStageConstants.CARD_ENTER_END_TICK,
		SpecialStageConstants.CARD_EXIT_START_TICK,
		SpecialStageConstants.CARD_EXIT_END_TICK,
		ribbon_w + float(_safe_rect.position.x) + 16.0
	)
	_card_ribbon.position = Vector2(ribbon_rest_x - ribbon_off, 0.0)

	var w1_h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_CARD_WORD1, 0, 0)
	var w2_h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_CARD_WORD2, 0, 0)
	var w1_hs := SpecialStageAssets.get_hotspot(w1_h)
	var w2_hs := SpecialStageAssets.get_hotspot(w2_h)
	var center_x := float(_safe_rect.position.x) + float(_safe_rect.size.x) * 0.5 + SpecialStageConstants.CARD_WORD_OFFSET_X
	var off_right := float(view_size.x) - center_x + 120.0
	var w1_off := _slide_offset(
		t,
		SpecialStageConstants.CARD_ENTER_START_TICK,
		SpecialStageConstants.CARD_ENTER_END_TICK,
		SpecialStageConstants.CARD_EXIT_START_TICK,
		SpecialStageConstants.CARD_EXIT_END_TICK,
		off_right
	)
	var w2_off := _slide_offset(
		t,
		SpecialStageConstants.CARD_WORD2_ENTER_START_TICK,
		SpecialStageConstants.CARD_WORD2_ENTER_END_TICK,
		SpecialStageConstants.CARD_WORD2_EXIT_START_TICK,
		SpecialStageConstants.CARD_WORD2_EXIT_END_TICK,
		off_right
	)
	var base_y1 := floorf(float(_safe_rect.position.y) + (float(_safe_rect.size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5 + SpecialStageConstants.CARD_WORD1_Y)
	var base_y2 := floorf(float(_safe_rect.position.y) + (float(_safe_rect.size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5 + SpecialStageConstants.CARD_WORD2_Y)
	var min_top := maxf(float(_safe_rect.position.y), top_clearance_y)
	var w1_top := base_y1 - w1_hs.y
	if w1_top < min_top:
		var push := min_top - w1_top
		base_y1 += push
		base_y2 += push
	_card_word1.position = Vector2(center_x - w1_hs.x + w1_off, base_y1 - w1_hs.y)
	_card_word2.position = Vector2(center_x - w2_hs.x + w2_off, base_y2 - w2_hs.y)


static func _slide_offset(
	tick: int,
	enter_start: int,
	enter_end: int,
	exit_start: int,
	exit_end: int,
	max_dist: float
) -> float:
	if tick <= enter_start:
		return max_dist
	if tick < enter_end:
		var progress := float(tick - enter_start) / float(enter_end - enter_start)
		return max_dist * (1.0 - progress)
	if tick <= exit_start:
		return 0.0
	if tick < exit_end:
		var progress := float(tick - exit_start) / float(exit_end - exit_start)
		return max_dist * progress
	return max_dist
