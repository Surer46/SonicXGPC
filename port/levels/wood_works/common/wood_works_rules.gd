extends ZoneRules
## Reglas de simulación de Wood Works (Actos 1 y 2, frames 13 y 14 del .mfa).
## Cada objeto y jefe propio está en su archivo y toma del layout lo suyo
## (claim); lo que nadie toma queda inerte.
##
## El agua sale de water.json (inicial 1907 y 2455), que ya trae los cambios por
## posición del jugador. Lo que depende de tocar `waterrise` / `waterlower` se
## engancha en common/objects/water_triggers.gd.
##
## Fondo: solo el exterior. Los marcadores `inside` y `outside` del original están
## fuera del mapa (docs/eventos/wood-works.md, defecto 1), así que no se declaran
## estados de fondo.

const ASSETS_DIR := "res://assets/wood_works"

## Inicios: "player_start" de los layouts en x. La Y es la de reposo en el port
## sobre ese suelo, medida con la altura de Sonic: con la del layout (1578 y
## 1729) el jugador empieza hundido y no puede andar.
const ACT_1_START := Vector2i(294, 1560)
const ACT_1_START_KNUCKLES := Vector2i(324, 1560)
const ACT_2_START := Vector2i(129, 1712)
const ACT_2_START_KNUCKLES := Vector2i(109, 1712)

const MUSIC_ACT_1 := "Wood Works Act 1"
const MUSIC_ACT_2 := "Wood Works Act 2"
const MUSIC_VOLUME := 70

## Secret Sensor (A1 #2312; A2 #2517). Los sensores están fuera del mapa.
const SECRET_SOUND := "54"

## Objetos con el punto fuera del mapa y la caja dentro que cuentan al jugar, por
## acto: el tramo alto del muro `Active 86`, el disparador `Active 119` (A1 #52)
## y el generador de peces del fondo del Acto 2.
const KEEP_OUTSIDE_MAP := {
	1: ["Active 86", "Active 119"],
	2: ["FishSpawn"],
}

const C := preload("res://engine/physics_constants.gd")
const PARALLAX := preload("res://levels/wood_works/common/wood_works_parallax.gd")
## Objetos que salen en los dos actos, en el orden en que se avanzan y se dibujan.
const COMMON_OBJECTS: Array[Script] = [
	preload("res://levels/wood_works/common/objects/water_triggers.gd"),
	preload("res://levels/wood_works/common/objects/water_slide.gd"),
	preload("res://levels/wood_works/common/objects/updraft.gd"),
	preload("res://levels/wood_works/common/objects/conveyor.gd"),
	preload("res://levels/wood_works/common/objects/spin_wheel.gd"),
	preload("res://levels/wood_works/common/objects/moving_hang_grip.gd"),
	preload("res://levels/wood_works/common/objects/angle_ground.gd"),
	preload("res://levels/wood_works/common/objects/door.gd"),
	preload("res://levels/wood_works/common/objects/bobbing_pieces.gd"),
	preload("res://levels/wood_works/common/objects/blades.gd"),
	preload("res://levels/wood_works/common/objects/arrow_launcher.gd"),
	preload("res://levels/wood_works/common/objects/sawfly.gd"),
	preload("res://levels/wood_works/common/objects/flybot.gd"),
	preload("res://levels/wood_works/common/objects/worm.gd"),
	preload("res://levels/wood_works/common/objects/monkey.gd"),
	preload("res://levels/wood_works/common/objects/jumping_fish.gd"),
	preload("res://levels/wood_works/common/objects/swimming_fish.gd"),
]
## Los que solo salen en uno; van después de los comunes.
const ACT_OBJECTS := {
	1: [
		preload("res://levels/wood_works/act_1/objects/water_trail.gd"),
	],
	2: [
		preload("res://levels/wood_works/act_2/objects/tilting_platform.gd"),
		preload("res://levels/wood_works/act_2/objects/lift_chamber.gd"),
		preload("res://levels/wood_works/act_2/objects/curved_tube.gd"),
		preload("res://levels/wood_works/act_2/objects/eggman_bridge_scene.gd"),
	],
}
## Jefes de cada acto, en el orden en que se avanzan y se dibujan.
const BOSSES := {
	1: [
		preload("res://levels/wood_works/act_1/boss/eggman_drill.gd"),
	],
	2: [
		preload("res://levels/wood_works/act_2/boss/fang_turret.gd"),
		preload("res://levels/wood_works/act_2/boss/eggman_conveyor.gd"),
	],
}
## Al cargarse el script, LevelParallax conoce el perfil de los dos actos.
static var _parallax_registered := PARALLAX.register()


func _init(p_act: int) -> void:
	act = p_act
	assets_dir = ASSETS_DIR
	layout_file = "layout/act%d.json" % p_act
	collision_file = "collision/act%d.json" % p_act
	music_volume = MUSIC_VOLUME
	secret_sound = SECRET_SOUND
	keep_outside_map.assign(KEEP_OUTSIDE_MAP[p_act])
	var knuckles_start := ACT_1_START_KNUCKLES
	if p_act == 1:
		start_position = ACT_1_START
		music_track = MUSIC_ACT_1
	else:
		start_position = ACT_2_START
		knuckles_start = ACT_2_START_KNUCKLES
		music_track = MUSIC_ACT_2
	character_starts = {C.CHARACTER_KNUCKLES: {
		"position": knuckles_start, "facing_left": false}}
	for script: Script in COMMON_OBJECTS + ACT_OBJECTS[act] + BOSSES[act]:
		trigger_types.append_array(script.TRIGGER_TYPES)


func create_objects(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	for script: Script in COMMON_OBJECTS + ACT_OBJECTS[act]:
		out.append_array(script.claim(inert, params))
	return out


func create_bosses(inert: Array, params: Dictionary, character := C.CHARACTER_SONIC) -> Array:
	var out: Array = []
	for script: Script in BOSSES[act]:
		out.append_array(script.claim(inert, params, character))
	return out
