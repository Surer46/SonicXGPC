extends "res://levels/wood_works/common/wood_works_scene.gd"
## Wood Works acto 2.

const PARALLAX := preload("res://levels/wood_works/common/wood_works_parallax.gd")


func _init() -> void:
	act_number = 2
	_declare("wood_works_2", PARALLAX.FRAME_ACT_2)
