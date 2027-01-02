extends "res://levels/desert_dash/common/desert_dash_scene.gd"
## Desert Dash acto 1.

const BG := preload("res://levels/desert_dash/common/desert_dash_background.gd")


func _init() -> void:
	act_number = 1
	_declare("desert_dash_1", BG.FRAME_ACT_1)
