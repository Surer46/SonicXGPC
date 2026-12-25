extends "res://levels/shared/act_scene.gd"
## Primera escena jugable (A13): Final Fall acto 1. El montaje está en
## levels/shared/act_scene.gd.

const COLLISION := FinalFallRules.ASSETS_DIR + "/" + FinalFallRules.ACT_1_COLLISION_FILE
const FRAME := 9
const LAYOUT := FinalFallRules.ASSETS_DIR + "/" + FinalFallRules.ACT_1_LAYOUT_FILE


func _init() -> void:
	_declare("final_fall_1", FRAME)


func _create_zone() -> ZoneRules:
	return FinalFallRules.create(1)


func _start_act_card() -> ActCard:
	return FinalFallActCard.start(self, level, 1)
