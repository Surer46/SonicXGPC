extends ZoneRules
## Reglas de simulación de Desert Dash (Actos 1 y 2, frames 15 y 16 del .mfa).
## Sin agua (A1 #4/#441, A2 #4/#264).
##
## Fondo: en el Acto 1 `inside`/`outside` y `Active 13`/`Active 15` alternan
## exterior (0) e interior (1). En el Acto 2 ningún `inside` ni `outside` está
## dentro del mapa (docs/eventos/desert-dash.md, defecto 8), así que permanece
## en exterior sin declarar estados de fondo.

const ASSETS_DIR := "res://assets/desert_dash"

## Inicios: X del "player_start" de los layouts. La Y es la de reposo en el port
## sobre ese suelo (superficie en y=821, centro de Sonic en 801): con la del
## layout (818 y 816) el jugador empieza hundido en el terreno.
const ACT_1_START := Vector2i(319, 801)
const ACT_1_START_KNUCKLES := Vector2i(289, 801)
const ACT_2_START := Vector2i(269, 801)
const ACT_2_START_KNUCKLES := Vector2i(299, 801)

const MUSIC_ACT_1 := "Desert Dash Act 1"
const MUSIC_ACT_2 := "Desert Dash Act 2"
const MUSIC_VOLUME_ACT_1 := 90
const MUSIC_VOLUME_ACT_2 := 60

## Secret Sensor (A1 #2482; A2 #2392). Los sensores están fuera del mapa.
const SECRET_SOUND := "54"

const C := preload("res://engine/physics_constants.gd")
const BG := preload("res://levels/desert_dash/common/desert_dash_background.gd")
const PARALLAX := preload("res://levels/desert_dash/common/desert_dash_parallax.gd")

## Objetos que salen en los dos actos, en el orden en que se avanzan y se dibujan.
const COMMON_OBJECTS: Array[Script] = [
	preload("res://levels/desert_dash/common/objects/oil_pool.gd"),
	preload("res://levels/desert_dash/common/objects/oil_tube.gd"),
	preload("res://levels/desert_dash/common/objects/quicksand.gd"),
	preload("res://levels/desert_dash/common/objects/vertical_tube.gd"),
	preload("res://levels/desert_dash/common/objects/switch_door.gd"),
	preload("res://levels/desert_dash/common/objects/falling_block.gd"),
	preload("res://levels/desert_dash/common/objects/exploding_block.gd"),
	preload("res://levels/desert_dash/common/objects/crushing_pillar.gd"),
	preload("res://levels/desert_dash/common/objects/mosquito.gd"),
	preload("res://levels/desert_dash/common/objects/robo_wasp.gd"),
	preload("res://levels/desert_dash/common/objects/crocodile.gd"),
]

## Al cargarse el script, LevelParallax conoce el perfil de los dos actos.
static var _parallax_registered := PARALLAX.register()


func _init(p_act: int) -> void:
	act = p_act
	assets_dir = ASSETS_DIR
	layout_file = "layout/act%d.json" % p_act
	collision_file = "collision/act%d.json" % p_act
	has_water = false
	secret_sound = SECRET_SOUND
	var knuckles_start := ACT_1_START_KNUCKLES
	if p_act == 1:
		start_position = ACT_1_START
		music_track = MUSIC_ACT_1
		music_volume = MUSIC_VOLUME_ACT_1
		bg_states = {"bg_outside": BG.OUTSIDE, "bg_inside": BG.INSIDE}
		bg_order.assign(["bg_outside", "bg_inside"])
	else:
		start_position = ACT_2_START
		knuckles_start = ACT_2_START_KNUCKLES
		music_track = MUSIC_ACT_2
		music_volume = MUSIC_VOLUME_ACT_2
	character_starts = {C.CHARACTER_KNUCKLES: {
		"position": knuckles_start, "facing_left": false}}
	for script: Script in COMMON_OBJECTS:
		trigger_types.append_array(script.TRIGGER_TYPES)


func create_objects(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	for script: Script in COMMON_OBJECTS:
		out.append_array(script.claim(inert, params, act))
	return out
