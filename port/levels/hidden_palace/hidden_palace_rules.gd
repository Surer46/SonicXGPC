class_name HiddenPalaceRules
extends ZoneRules
## Reglas de zona para Hidden Palace (frame 4 del .mfa, A314).
##
## Declara la carpeta de datos de la sala, sin agua, HUD, reloj, muerte por
## tiempo ni tarjeta de acto, con parallax plano y música «Hidden Palace».

const Data := preload("res://levels/hidden_palace/hidden_palace_data.gd")
const Room := preload("res://levels/hidden_palace/hidden_palace_room.gd")

var target_stage: int = 1
var won_stages: Array[int] = []


func _init() -> void:
	act = 1
	assets_dir = Data.ASSETS_DIR
	has_water = false
	has_hud = false
	has_time = false
	has_act_card = false
	has_time_over = false
	confines_players = true
	plain_parallax = true
	start_position = Data.START_POSITION
	music_track = Data.MUSIC_TRACK
	music_volume = Data.MUSIC_VOLUME


static func create(p_target_stage: int = 1, p_won_stages: Array = []) -> HiddenPalaceRules:
	var rules := HiddenPalaceRules.new()
	rules.target_stage = p_target_stage
	rules.won_stages = Data.normalize_won_stages(p_won_stages)
	return rules


func create_scenes(inert: Array) -> RefCounted:
	return Room.create(inert, target_stage, won_stages)
