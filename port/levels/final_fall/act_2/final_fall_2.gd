extends "res://levels/shared/act_scene.gd"
## Escena jugable de Final Fall acto 2 (A20). El montaje está en
## levels/shared/act_scene.gd.

const COLLISION := FinalFallRules.ASSETS_DIR + "/" + FinalFallRules.ACT_2_COLLISION_FILE
const FRAME := 10
const LAYOUT := FinalFallRules.ASSETS_DIR + "/" + FinalFallRules.ACT_2_LAYOUT_FILE
## F10 #2284: el acto empieza con el jugador mirando a la izquierda
## ("player_start" de act2.json, "facing_left").
const START_FACING_LEFT := true


func _init() -> void:
	_declare("final_fall_2", FRAME, START_FACING_LEFT)


func _create_zone() -> ZoneRules:
	return FinalFallRules.create(2)


func _start_act_card() -> ActCard:
	return FinalFallActCard.start(self, level, 2)
