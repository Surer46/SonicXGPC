extends RefCounted
## Dibujante clásico del marcador de la fase especial (frame 6 del original):
## solo el marcador de anillos y meta; el original no enseña el tiempo.

var _root: Node2D = null
var _rings_group: Node2D = null
var _rings_value: SpecialStageCounter = null
var _goal_value: SpecialStageCounter = null

var _last_rings: int = -1
var _last_goal: int = -1


func setup(parent: Node2D) -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "ClassicHud"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(_root)

	_rings_group = Node2D.new()
	_rings_group.name = "RingsCounter"
	_root.add_child(_rings_group)

	_add_sprite("RingsLabel", SpecialStageConstants.OBJ_HUD_LABEL,
			SpecialStageConstants.HUD_CLASSIC_LABEL_POS)
	_add_sprite("GoalSlash", SpecialStageConstants.OBJ_HUD_SLASH,
			SpecialStageConstants.HUD_CLASSIC_SLASH_POS)
	_rings_value = SpecialStageCounter.new()
	_rings_value.name = "RingsValue"
	_rings_value.position = SpecialStageConstants.HUD_CLASSIC_RINGS_POS
	_rings_group.add_child(_rings_value)
	_goal_value = SpecialStageCounter.new()
	_goal_value.name = "GoalValue"
	_rings_group.add_child(_goal_value)


func reset() -> void:
	_last_rings = -1
	_last_goal = -1


func set_active(active: bool) -> void:
	if _root != null:
		_root.visible = active


func layout(view_size: Vector2i, safe_rect: Rect2i, run: SpecialStageRun) -> void:
	if _rings_group == null:
		return
	_rings_group.position = Vector2(
		float(safe_rect.position.x),
		floorf((float(view_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	)
	_goal_value.position = SpecialStageConstants.HUD_CLASSIC_GOAL_POS
	if run != null and run.ring_goal >= SpecialStageConstants.HUD_GOAL_WIDE_THRESHOLD:
		_goal_value.position.x += SpecialStageConstants.HUD_GOAL_WIDE_SHIFT_X


func sync(
	run: SpecialStageRun,
	hide_all: bool,
	view_size: Vector2i,
	safe_rect: Rect2i
) -> void:
	if _root == null or run == null:
		return
	_rings_group.visible = not hide_all
	if not hide_all:
		if run.rings != _last_rings or run.ring_goal != _last_goal:
			_last_rings = run.rings
			_last_goal = run.ring_goal
			_rings_value.text = str(run.rings)
			_goal_value.text = str(run.ring_goal)
			layout(view_size, safe_rect, run)


func rings_counter_rect() -> Rect2:
	if _root == null or not _root.visible or _rings_group == null or not _rings_group.visible:
		return Rect2()
	return Rect2(
		_rings_group.position + SpecialStageConstants.HUD_CLASSIC_RECT.position,
		SpecialStageConstants.HUD_CLASSIC_RECT.size
	)


func time_counter_rect() -> Rect2:
	return Rect2()


func _add_sprite(node_name: String, obj_name: String, pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = SpecialStageAssets.get_texture(
			SpecialStageAssets.get_frame_handle(obj_name, 0, 0))
	sp.position = pos
	_rings_group.add_child(sp)
