class_name SpecialStageResultsView
extends CanvasLayer
## Pantalla de resultados de la fase especial (#485-#522).
## Lee SpecialStageResults y UserSettings.active().doomsday_form; nunca modifica
## la simulación.

const SLIDE := SpecialStageConstants.RESULTS_SLIDE_DISTANCE
const SUPER_SLIDE := SpecialStageConstants.RESULTS_SUPER_SLIDE_DISTANCE

var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _results: SpecialStageResults = null
var _origin: Vector2 = Vector2.ZERO

var _root: Node2D = null
var _bg_rect: ColorRect = null
var _title_sprite: Sprite2D = null
var _super_msg_sprite: Sprite2D = null
var _ring_label: Sprite2D = null
var _perfect_label: Sprite2D = null
var _total_label: Sprite2D = null
var _ring_value: SpecialStageCounter = null
var _perfect_value: SpecialStageCounter = null
var _total_value: SpecialStageCounter = null
var _exit_fade_rect: ColorRect = null

## Por cada una de las 7 fases: {stone, super_color, chaos_small, sparkle}.
var _emerald_slots: Array[Dictionary] = []
var _hyper_stone: Texture2D = null
var _last_ring_val: int = -1
var _last_perfect_val: int = -1
var _last_total_val: int = -1


func _init() -> void:
	name = "SpecialStageResultsView"
	layer = SpecialStageConstants.RESULTS_LAYER


func setup(p_results: SpecialStageResults, p_view_size: Vector2i) -> void:
	_results = p_results
	view_size = p_view_size
	_last_ring_val = -1
	_last_perfect_val = -1
	_last_total_val = -1
	_ensure_nodes()
	set_view_size(view_size)
	sync()


func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	_origin = Vector2(
		floorf((float(view_size.x) - SpecialStageConstants.BASE_VIEW_WIDTH) * 0.5),
		floorf((float(view_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	)
	var vsize_f := Vector2(float(view_size.x), float(view_size.y))
	if _bg_rect != null:
		_bg_rect.size = vsize_f
	if _exit_fade_rect != null:
		_exit_fade_rect.size = vsize_f
	sync()


func sync() -> void:
	if _root == null:
		return
	var show := _results != null and _results.active
	visible = show
	if not show:
		return
	_sync_titles()
	_sync_emeralds()
	_sync_scores()
	_sync_exit_fade()


func title_anim_index() -> int:
	if _results == null:
		return 0
	var base := _char_anim_index(_results.character_id)
	return base + 3 if _results.all_seven_owned else base


func super_msg_anim_index() -> int:
	if _results == null:
		return 0
	return _char_anim_index(_results.character_id)


func counter_texts() -> Dictionary:
	return {
		"ring_bonus": _ring_value.text if _ring_value != null else "",
		"perfect": _perfect_value.text if _perfect_value != null else "",
		"total": _total_value.text if _total_value != null else "",
	}


func emerald_slot_state(index: int) -> Dictionary:
	if index < 0 or index >= _emerald_slots.size():
		return {}
	var slot: Dictionary = _emerald_slots[index]
	var stone: Sprite2D = slot["stone"]
	var super_col: Sprite2D = slot["super_color"]
	var chaos: Sprite2D = slot["chaos_small"]
	var sparkle: Sprite2D = slot["sparkle"]
	return {
		"stone_visible": stone.visible,
		"stone_pos": stone.position,
		"super_color_visible": super_col.visible,
		"super_color_alpha": super_col.modulate.a,
		"chaos_visible": chaos.visible,
		"chaos_pos": chaos.position,
		"chaos_alpha": chaos.modulate.a,
		"sparkle_visible": sparkle.visible,
	}


func _ensure_nodes() -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "ResultsRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	_bg_rect = ColorRect.new()
	_bg_rect.name = "ResultsBg"
	_bg_rect.color = SpecialStageConstants.RESULTS_BG_COLOR
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg_rect)

	_title_sprite = _make_sprite("TitleSprite")
	_super_msg_sprite = _make_sprite("SuperMsgSprite")
	_ring_label = _make_sprite("RingBonusLabel")
	_perfect_label = _make_sprite("PerfectLabel")
	_total_label = _make_sprite("TotalLabel")

	_build_emerald_slots()

	_ring_value = _make_counter("RingBonusValue")
	_perfect_value = _make_counter("PerfectValue")
	_total_value = _make_counter("TotalValue")

	_exit_fade_rect = ColorRect.new()
	_exit_fade_rect.name = "ExitFade"
	_exit_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_exit_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_exit_fade_rect)


func _build_emerald_slots() -> void:
	_emerald_slots.clear()
	_hyper_stone = load(SpecialStageConstants.RESULTS_HYPER_STONE_PATH)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	for i in SpecialStageConstants.STAGE_COUNT:
		var stone := _make_sprite("Stone_%d" % i)

		var super_col := _make_sprite("SuperColor_%d" % i)
		var super_obj := String(SpecialStageConstants.EMERALD_SUPER_SMALL_OBJECTS[i])
		var super_h := SpecialStageAssets.get_frame_handle(super_obj, 0, 0)
		super_col.texture = (
			SpecialStageAssets.get_purple_recolored_texture(super_h)
			if i == SpecialStageConstants.PURPLE_STAGE_INDEX
			else SpecialStageAssets.get_texture(super_h)
		)

		var chaos := _make_sprite("ChaosSmall_%d" % i)
		chaos.texture = SpecialStageAssets.get_small_chaos_emerald_texture(i)

		var sparkle := _make_sprite("ChaosSparkle_%d" % i)
		sparkle.material = add_mat
		sparkle.visible = false

		_emerald_slots.append({
			"stone": stone,
			"super_color": super_col,
			"chaos_small": chaos,
			"sparkle": sparkle,
			"super_handle": super_h,
		})


func _make_sprite(node_name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(sp)
	return sp


func _make_counter(node_name: String) -> SpecialStageCounter:
	var counter := SpecialStageCounter.new()
	counter.name = node_name
	_root.add_child(counter)
	return counter


func _sync_titles() -> void:
	var t_anim := title_anim_index()
	var t_h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_RESULTS_TITLE, t_anim, 0)
	_title_sprite.texture = SpecialStageAssets.get_texture(t_h)
	var t_hs := SpecialStageAssets.get_hotspot(t_h)
	_title_sprite.position = _origin + SpecialStageConstants.RESULTS_TITLE_POS - t_hs + Vector2(
		_slide(_results.title_offset, SLIDE) - _slide(_results.title_exit_shift, SUPER_SLIDE),
		0.0
	)

	_super_msg_sprite.visible = _results.super_message_active
	if _results.super_message_active:
		var s_anim := super_msg_anim_index()
		var s_h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_RESULTS_SUPER_MSG, s_anim, 0)
		_super_msg_sprite.texture = SpecialStageAssets.get_texture(s_h)
		var s_hs := SpecialStageAssets.get_hotspot(s_h)
		_super_msg_sprite.position = _origin + SpecialStageConstants.RESULTS_TITLE_POS - s_hs + Vector2(
			_slide(_results.super_msg_offset, SUPER_SLIDE),
			0.0
		)


## El recorrido de la simulación es el de la vista de 320 px; en una más ancha
## se alarga lo que sobra a cada lado, para que todo espere y salga fuera de la
## pantalla en los mismos ticks.
func _slide(offset: float, distance: float) -> float:
	return roundf(offset * (distance + maxf(_origin.x, 0.0)) / distance)


func _sync_emeralds() -> void:
	var is_hyper := UserSettings.active().doomsday_form == UserSettings.DoomsdayForm.HYPER
	var won_idx := _results.stage_number - 1
	var stone_h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.STONE_SOURCE_OBJECT, 0, 0)
	var stone_hs := SpecialStageAssets.get_hotspot(stone_h)
	var stone_tex := SpecialStageAssets.get_stone_emerald_texture()
	var xs: Array = SpecialStageConstants.RESULTS_EMERALD_XS
	var row_y := SpecialStageConstants.RESULTS_EMERALD_Y
	if is_hyper:
		stone_tex = _hyper_stone
		stone_hs = (stone_tex.get_size() * 0.5).floor()
		xs = SpecialStageConstants.RESULTS_HYPER_XS
		row_y = SpecialStageConstants.RESULTS_HYPER_STONE_Y

	for i in _emerald_slots.size():
		var slot: Dictionary = _emerald_slots[i]
		var stone: Sprite2D = slot["stone"]
		var super_col: Sprite2D = slot["super_color"]
		var chaos: Sprite2D = slot["chaos_small"]
		var sparkle: Sprite2D = slot["sparkle"]

		var center := _origin + Vector2(float(xs[i]), row_y)
		stone.visible = true
		stone.texture = stone_tex
		stone.position = center - stone_hs

		var had_before := i < _results.owned_before.size() and _results.owned_before[i]
		var is_won_now := i == won_idx

		if is_hyper:
			super_col.visible = false
			_sync_hyper_slot(chaos, sparkle, center, had_before, is_won_now)
		else:
			chaos.visible = false
			sparkle.visible = false
			_sync_super_slot(super_col, String(slot["super_handle"]), center, had_before, is_won_now)


func _sync_super_slot(
	super_col: Sprite2D,
	handle: String,
	center: Vector2,
	had_before: bool,
	is_won_now: bool
) -> void:
	var hs := SpecialStageAssets.get_hotspot(handle)
	super_col.position = center - hs
	if had_before:
		super_col.visible = true
		super_col.modulate = Color.WHITE
	elif is_won_now and _results.stone_color_alpha > 0:
		super_col.visible = true
		var a := float(_results.stone_color_alpha) / float(SpecialStageConstants.NOTICE_FADE_MAX)
		super_col.modulate = Color(1.0, 1.0, 1.0, a)
	else:
		super_col.visible = false


func _sync_hyper_slot(
	chaos: Sprite2D,
	sparkle: Sprite2D,
	center: Vector2,
	had_before: bool,
	is_won_now: bool
) -> void:
	var c_sz := chaos.texture.get_size() if chaos.texture != null else Vector2(12.0, 8.0)
	var rest_center := center - Vector2(0.0, SpecialStageConstants.RESULTS_HYPER_RISE_HEIGHT)
	if had_before:
		chaos.visible = true
		chaos.modulate = Color.WHITE
		chaos.position = _whole_pixel(rest_center, c_sz)
		sparkle.visible = false
		return
	if not is_won_now or _results.hyper_rise_ticks <= 0:
		chaos.visible = false
		sparkle.visible = false
		return

	var p := _results.hyper_rise_progress()
	var ease_p := 1.0 - pow(1.0 - p, 2.0)
	var cur_center := center.lerp(rest_center, ease_p)
	chaos.visible = true
	chaos.modulate = Color(1.0, 1.0, 1.0, clampf(p * 2.5, 0.0, 1.0))
	chaos.position = _whole_pixel(cur_center, c_sz)

	var sparkle_window := SpecialStageConstants.RESULTS_HYPER_RISE_TICKS + SpecialStageConstants.RESULTS_HYPER_SPARKLE_TICKS
	var elapsed := _results.timer - SpecialStageConstants.RESULTS_EMERALD_REVEAL_TICK
	if elapsed > 0 and elapsed <= sparkle_window:
		var sp_frame := int(elapsed / 3) % 2
		var sp_h := SpecialStageAssets.get_frame_handle(
			SpecialStageConstants.OBJ_RING_SPARKLE,
			SpecialStageConstants.SPARKLE_ANIM,
			sp_frame
		)
		sparkle.texture = SpecialStageAssets.get_texture(sp_h)
		var sp_hs := SpecialStageAssets.get_hotspot(sp_h)
		sparkle.visible = sparkle.texture != null
		var sp_alpha := clampf(1.0 - float(elapsed) / float(sparkle_window), 0.15, 1.0)
		sparkle.modulate = Color(1.0, 1.0, 1.0, sp_alpha)
		sparkle.position = cur_center - sp_hs
	else:
		sparkle.visible = false


## La esmeralda chica mide 19 px: a medio píxel perdería la simetría.
static func _whole_pixel(center: Vector2, size: Vector2) -> Vector2:
	return (center - size * 0.5).floor()


func _sync_scores() -> void:
	_place_label(
		_ring_label,
		SpecialStageConstants.OBJ_RESULTS_RING_BONUS,
		SpecialStageConstants.RESULTS_RING_LABEL_Y,
		_results.ring_bonus_offset
	)
	_place_label(
		_perfect_label,
		SpecialStageConstants.OBJ_RESULTS_PERFECT,
		SpecialStageConstants.RESULTS_PERFECT_LABEL_Y,
		_results.perfect_offset
	)
	_place_label(
		_total_label,
		SpecialStageConstants.OBJ_RESULTS_TOTAL,
		SpecialStageConstants.RESULTS_TOTAL_LABEL_Y,
		_results.total_offset
	)

	if _results.ring_bonus != _last_ring_val:
		_last_ring_val = _results.ring_bonus
		_ring_value.text = str(_results.ring_bonus)
	if _results.perfect_bonus != _last_perfect_val:
		_last_perfect_val = _results.perfect_bonus
		_perfect_value.text = str(_results.perfect_bonus)
	if _results.total_score != _last_total_val:
		_last_total_val = _results.total_score
		_total_value.text = str(_results.total_score)

	_ring_value.position = _origin + Vector2(
		SpecialStageConstants.RESULTS_COUNTER_RIGHT_X + _slide(_results.ring_bonus_offset, SLIDE),
		SpecialStageConstants.RESULTS_RING_VALUE_Y
	)
	_perfect_value.position = _origin + Vector2(
		SpecialStageConstants.RESULTS_COUNTER_RIGHT_X + _slide(_results.perfect_offset, SLIDE),
		SpecialStageConstants.RESULTS_PERFECT_VALUE_Y
	)
	_total_value.position = _origin + Vector2(
		SpecialStageConstants.RESULTS_COUNTER_RIGHT_X + _slide(_results.total_offset, SLIDE),
		SpecialStageConstants.RESULTS_TOTAL_VALUE_Y
	)


func _place_label(sprite: Sprite2D, obj_name: String, base_y: float, offset_x: float) -> void:
	var h := SpecialStageAssets.get_frame_handle(obj_name, 0, 0)
	sprite.texture = SpecialStageAssets.get_texture(h)
	var hs := SpecialStageAssets.get_hotspot(h)
	sprite.position = _origin + Vector2(SpecialStageConstants.RESULTS_LABEL_X + _slide(offset_x, SLIDE), base_y) - hs


func _sync_exit_fade() -> void:
	_exit_fade_rect.visible = _results.exit_fade_alpha > 0.0
	_exit_fade_rect.color = Color(1.0, 1.0, 1.0, clampf(_results.exit_fade_alpha, 0.0, 1.0))


static func _char_anim_index(character_id: int) -> int:
	match character_id:
		PhysicsConstants.CHARACTER_TAILS:
			return 1
		PhysicsConstants.CHARACTER_KNUCKLES:
			return 2
	return 0
