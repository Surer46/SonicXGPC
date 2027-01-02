extends RefCounted
## Dibujante del marcador de la fase especial al estilo de la demo de 2007:
## discos RINGS y TIME, anclados a los bordes de la zona segura.

var _root: Node2D = null
var _rings_group: Node2D = null
var _rings_value: SpecialStageCounter = null
var _goal_value: SpecialStageCounter = null
var _time_group: Node2D = null
var _time_value: SpecialStageCounter = null

var _last_rings: int = -1
var _last_goal: int = -1


func setup(parent: Node2D) -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "DemoHud"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(_root)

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


func reset() -> void:
	_last_rings = -1
	_last_goal = -1


func set_active(active: bool) -> void:
	if _root != null:
		_root.visible = active


func layout(view_size: Vector2i, safe_rect: Rect2i, _run: SpecialStageRun) -> void:
	if _rings_group == null:
		return
	var top := floorf((float(view_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	if TouchAvailability.is_mobile():
		top -= SpecialStageConstants.HUD_MOBILE_RAISE
	_rings_group.position = Vector2(float(safe_rect.position.x), top)
	_time_group.position = Vector2(
		float(safe_rect.end.x) - SpecialStageConstants.BASE_VIEW_WIDTH,
		_rings_group.position.y
	)


func sync(
	run: SpecialStageRun,
	hide_all: bool,
	view_size: Vector2i,
	safe_rect: Rect2i
) -> void:
	if _root == null or run == null:
		return
	var fade := clampf(
		float(run.roads.start_fade_ticks - SpecialStageConstants.HUD_SHOW_TICK)
				/ SpecialStageConstants.HUD_FADE_TICKS,
		0.0,
		1.0
	)
	for group: Node2D in [_rings_group, _time_group]:
		group.visible = not hide_all and fade > 0.0
		group.modulate.a = fade
	if not hide_all:
		if run.rings != _last_rings or run.ring_goal != _last_goal:
			_last_rings = run.rings
			_last_goal = run.ring_goal
			_rings_value.text = str(run.rings)
			_goal_value.text = str(run.ring_goal)
			layout(view_size, safe_rect, run)
		_time_value.text = str(run.seconds_left())


func rings_counter_rect() -> Rect2:
	return _panel_rect(_rings_group, SpecialStageConstants.HUD_RINGS_PANEL)


func time_counter_rect() -> Rect2:
	return _panel_rect(_time_group, SpecialStageConstants.HUD_TIME_PANEL)


func _panel_rect(group: Node2D, panel: Rect2) -> Rect2:
	if _root == null or not _root.visible or group == null or not group.visible:
		return Rect2()
	return Rect2(group.position + panel.position, panel.size)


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
