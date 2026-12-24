extends "res://levels/shared/act_scene.gd"
## Primera escena jugable (A13): Final Fall acto 1. El montaje está en
## levels/shared/act_scene.gd.

const COLLISION := "res://assets/final_fall/collision/act1.json"
const FRAME := 9
const LAYOUT := "res://assets/final_fall/layout/act1.json"


func _init() -> void:
	_declare("final_fall_1", COLLISION, LAYOUT, FRAME)


func _create_zone() -> ZoneRules:
	return FinalFallRules.create(1)


func _start_act_card() -> ActCard:
	return FinalFallActCard.start(self, level, 1)
