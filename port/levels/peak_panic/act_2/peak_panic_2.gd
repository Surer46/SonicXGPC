extends "res://levels/shared/act_scene.gd"
## Peak Panic acto 2. El montaje está en levels/shared/act_scene.gd.

const RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ACT_CARD := preload("res://levels/peak_panic/common/peak_panic_act_card.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const LOOP_INTERIOR := preload("res://levels/peak_panic/act_2/loop_interior.gd")


func _init() -> void:
	_declare("peak_panic_2", BG.FRAME_ACT_2)


func _create_zone() -> ZoneRules:
	return RULES.new(2)


func _build_level(p_screen: Vector2i, p_decor: bool, p_input: InputSource,
		character: int) -> bool:
	if not super(p_screen, p_decor, p_input, character):
		return false
	LOOP_INTERIOR.apply(level.collision_map)
	return true


func _start_act_card() -> ActCard:
	return ACT_CARD.start(self, level, 2)
