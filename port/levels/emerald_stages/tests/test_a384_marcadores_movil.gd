extends RefCounted
## A384: en móvil, RINGS y TIME van más arriba y no tocan los controles; en PC no
## se mueven.


class _NullInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


static func _rects(mobile: bool, view: Vector2i) -> Dictionary:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	var stage := (load(SpecialStageConstants.SCENE_PATH) as PackedScene).instantiate() as SpecialStage
	stage.auto_step = false
	stage.setup(1, PhysicsConstants.CHARACTER_SONIC, _NullInput.new(), view, 1, [], 0, null)
	for i in SpecialStageConstants.CARD_EXIT_END_TICK:
		stage.step()
	var out := {
		"rings": stage.hud.rings_counter_rect(), "time": stage.hud.time_counter_rect(),
		"stick": Rect2(stage.touch_controls.piece_rect("stick")),
		"jump": Rect2(stage.touch_controls.piece_rect("jump")),
		"pause": Rect2(stage.touch_controls.piece_rect("pause")),
	}
	stage.free()
	TouchAvailability.reset_runtime_state()
	return out


func test_marcadores_mas_arriba_solo_en_movil() -> Variant:
	for view: Vector2i in [Vector2i(320, 240), Vector2i(427, 240), Vector2i(520, 240)]:
		var pc := _rects(false, view)
		var phone := _rects(true, view)
		for id: String in ["rings", "time"]:
			var up: Vector2 = pc[id].position - phone[id].position
			if up != Vector2(0.0, SpecialStageConstants.HUD_MOBILE_RAISE):
				return "%s en %s se movió %s" % [id, view, up]
			for piece: String in ["stick", "jump", "pause"]:
				if (phone[id] as Rect2).grow(4.0).intersects(phone[piece]):
					return "%s toca %s en %s" % [id, piece, view]
		var top := floorf((view.y - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
		if pc["rings"].position.y != SpecialStageConstants.HUD_RINGS_PANEL.position.y + top:
			return "en PC se movió: %s" % pc["rings"]
	return true
