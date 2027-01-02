extends "res://levels/desert_dash/common/desert_dash_scene.gd"
## Desert Dash acto 2.

const BG := preload("res://levels/desert_dash/common/desert_dash_background.gd")


func _init() -> void:
	act_number = 2
	_declare("desert_dash_2", BG.FRAME_ACT_2)
