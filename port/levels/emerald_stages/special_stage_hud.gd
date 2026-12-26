class_name SpecialStageHud
extends CanvasLayer
## HUD de la fase especial: marcador de la demo de 2007 (discos RINGS y TIME) y
## presentación (SpecialStageCard), anclados a los bordes de la zona segura.
## Solo lectura de SpecialStageRun; nunca modifica la simulación.

var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _run: SpecialStageRun = null
var _results: SpecialStageResults = null
var _safe_rect := Rect2i()

var _root: Node2D = null
var _rings_group: Node2D = null
var _rings_value: SpecialStageCounter = null
var _goal_value: SpecialStageCounter = null
var _time_group: Node2D = null
var _time_value: SpecialStageCounter = null

var _card: SpecialStageCard = null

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
	return _card != null and _card.visible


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
	return out if _card == null else _card.rects()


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

	_card = SpecialStageCard.new()
	_root.add_child(_card)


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
	if _card == null or _run == null:
		return
	_card.view_size = view_size
	_card.apply_tick(_run.roads.start_fade_ticks)
