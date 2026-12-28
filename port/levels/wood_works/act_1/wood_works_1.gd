extends "res://levels/wood_works/common/wood_works_scene.gd"
## Wood Works acto 1.

const PARALLAX := preload("res://levels/wood_works/common/wood_works_parallax.gd")


func _init() -> void:
	act_number = 1
	_declare("wood_works_1", PARALLAX.FRAME_ACT_1)
