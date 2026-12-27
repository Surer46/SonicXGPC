extends ZoneRules
## Reglas de simulación de Peak Panic (Actos 1 y 2, frames 11 y 12 del .mfa).
## Objetos propios y jefes aún sin portar: quedan inertes.
##
## El agua sale de water.json (1648 en el Acto 1; 7000 / 5285 según la x en el
## Acto 2).

const ASSETS_DIR := "res://assets/peak_panic"

## Inicios: "player_start" de los layouts; la Y es la de reposo en el port sobre
## ese suelo, medida con la altura de Sonic. En el Acto 2 el original pone a
## Tails en el inicio de Knuckles (#524): en el port empieza donde Sonic.
const ACT_1_START := Vector2i(410, 818)
const ACT_1_START_KNUCKLES := Vector2i(778, 290)
const ACT_2_START := Vector2i(29, 204)
const ACT_2_START_KNUCKLES := Vector2i(14894, 5096)

const MUSIC_ACT_1 := "Peak Panic Act 1"
const MUSIC_ACT_2 := "Peak Panic Act 2"
const MUSIC_VOLUME := 70

## Secret Sensor (A1 #2330; A2 #2498). Los sensores están fuera del mapa.
const SECRET_SOUND_ACT_1 := "54"
const SECRET_SOUND_ACT_2 := "You are one dedicated player"

const C := preload("res://engine/physics_constants.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PARALLAX := preload("res://levels/peak_panic/common/peak_panic_parallax.gd")
## Al cargarse el script, LevelParallax conoce el perfil de los dos actos.
static var _parallax_registered := PARALLAX.register()


func _init(p_act: int) -> void:
	act = p_act
	assets_dir = ASSETS_DIR
	layout_file = "layout/act%d.json" % p_act
	collision_file = "collision/act%d.json" % p_act
	music_volume = MUSIC_VOLUME
	bg_states = {"bg_outside": BG.OUTSIDE, "bg_inside": BG.INSIDE}
	bg_order.assign(["bg_outside", "bg_inside"])
	var knuckles_start := ACT_1_START_KNUCKLES
	if p_act == 1:
		start_position = ACT_1_START
		music_track = MUSIC_ACT_1
		secret_sound = SECRET_SOUND_ACT_1
	else:
		start_position = ACT_2_START
		knuckles_start = ACT_2_START_KNUCKLES
		music_track = MUSIC_ACT_2
		secret_sound = SECRET_SOUND_ACT_2
		# #2578: "outside 2" pone el fondo de interior.
		bg_states["bg_outside_2"] = BG.INSIDE
		bg_order.append("bg_outside_2")
	character_starts = {C.CHARACTER_KNUCKLES: {
		"position": knuckles_start, "facing_left": false}}
