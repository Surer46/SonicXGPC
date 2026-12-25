class_name SpecialStageHud
extends CanvasLayer
## HUD de la fase especial: contador de anillos/meta (UiText de presentation/ui)
## y tarjeta de entrada (#26-#32), anclados a los bordes de la zona segura.
## Solo lectura de SpecialStageRun; nunca modifica la simulación.

var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
## Altura superior reservada (botón táctil de pausa centrado arriba).
var top_clearance_y: float = 0.0

var _run: SpecialStageRun = null
var _results: SpecialStageResults = null
var _safe_rect := Rect2i()

var _root: Node2D = null
var _rings_group: Node2D = null
var _rings_label: UiText = null
var _rings_value: UiText = null
var _slash_sprite: Sprite2D = null
var _goal_value: UiText = null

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
	_rings_group.visible = not hide_all
	if not hide_all:
		if _run.rings != _last_rings or _run.ring_goal != _last_goal:
			_last_rings = _run.rings
			_last_goal = _run.ring_goal
			_rings_value.text = str(_run.rings)
			_goal_value.text = str(_run.ring_goal)
			_layout_rings_counter()
	_update_card()


func is_card_visible() -> bool:
	return _card_group != null and _card_group.visible


func rings_counter_rect() -> Rect2:
	if _rings_group == null or not _rings_group.visible:
		return Rect2()
	var w_top := float(UiText.text_width(_rings_label.text))
	var slash_w := float(_slash_sprite.texture.get_width()) if _slash_sprite.texture != null else 0.0
	var w_bot := float(UiText.text_width(_rings_value.text)) + slash_w + float(UiText.text_width(_goal_value.text)) + float(SpecialStageConstants.HUD_SLASH_GAP * 2)
	var row_h := float(UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	var total_h := row_h * 2.0 + float(SpecialStageConstants.HUD_ROW_GAP)
	return Rect2(_rings_group.position, Vector2(maxf(w_top, w_bot), total_h))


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
	var rr := rings_counter_rect()
	if rr.size.x > 0.0 and rr.size.y > 0.0:
		out.append(rr)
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

	_rings_label = UiText.new()
	_rings_label.name = "RingsLabel"
	_rings_label.selected = true
	_rings_label.text = "RINGS"
	_rings_group.add_child(_rings_label)

	_rings_value = UiText.new()
	_rings_value.name = "RingsValue"
	_rings_value.selected = false
	_rings_value.text = "0"
	_rings_group.add_child(_rings_value)

	_slash_sprite = Sprite2D.new()
	_slash_sprite.name = "GoalSlash"
	_slash_sprite.centered = false
	_slash_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var slash_h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_HUD_SLASH, 0, 0)
	_slash_sprite.texture = SpecialStageAssets.get_texture(slash_h)
	_rings_group.add_child(_slash_sprite)

	_goal_value = UiText.new()
	_goal_value.name = "GoalValue"
	_goal_value.selected = true
	_goal_value.text = "30"
	_rings_group.add_child(_goal_value)

	_card_group = Node2D.new()
	_card_group.name = "EntryCard"
	_root.add_child(_card_group)

	_card_ribbon = _make_card_sprite("CardRibbon", SpecialStageConstants.OBJ_CARD_RIBBON)
	_card_word1 = _make_card_sprite("CardWord1", SpecialStageConstants.OBJ_CARD_WORD1)
	_card_word2 = _make_card_sprite("CardWord2", SpecialStageConstants.OBJ_CARD_WORD2)


func _make_card_sprite(node_name: String, obj_name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var h := SpecialStageAssets.get_frame_handle(obj_name, 0, 0)
	sp.texture = SpecialStageAssets.get_texture(h)
	_card_group.add_child(sp)
	return sp


func _layout_rings_counter() -> void:
	if _rings_group == null:
		return
	var row_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	_rings_group.position = Vector2(
		float(_safe_rect.position.x + SpecialStageConstants.HUD_MARGIN_X),
		float(_safe_rect.position.y + SpecialStageConstants.HUD_MARGIN_Y)
	)
	_rings_label.position = Vector2.ZERO
	var row2_y := float(row_h + SpecialStageConstants.HUD_ROW_GAP)
	_rings_value.position = Vector2(0.0, row2_y)
	var rings_w := float(UiText.text_width(_rings_value.text))
	var gap := float(SpecialStageConstants.HUD_SLASH_GAP)
	var slash_w := float(_slash_sprite.texture.get_width()) if _slash_sprite.texture != null else 0.0
	var slash_h := float(_slash_sprite.texture.get_height()) if _slash_sprite.texture != null else float(row_h)
	_slash_sprite.position = Vector2(rings_w + gap, row2_y + floorf((float(row_h) - slash_h) * 0.5))
	var goal_x := rings_w + gap + slash_w + gap
	if _run != null and _run.ring_goal >= SpecialStageConstants.HUD_GOAL_WIDE_THRESHOLD:
		goal_x += 1.0
	_goal_value.position = Vector2(goal_x, row2_y)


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
