extends ZoneRules
## Reglas de simulación de Peak Panic (Actos 1 y 2, frames 11 y 12 del .mfa).
## Cada objeto y jefe propio está en su archivo y toma del layout lo suyo
## (claim); lo que nadie toma queda inerte.
##
## El agua sale de water.json (1648 en el Acto 1; 7000 / 5285 según la x en el
## Acto 2).

const ASSETS_DIR := "res://assets/peak_panic"

## Inicios: "player_start" de los layouts; la Y es la de reposo en el port sobre
## ese suelo, medida con la altura de Sonic. En el Acto 2 el original pone a
## Tails en el inicio de Knuckles (#524): en el port empieza donde Sonic.
const ACT_1_START := Vector2i(410, 801)
const ACT_1_START_KNUCKLES := Vector2i(778, 273)
const ACT_2_START := Vector2i(29, 204)
const ACT_2_START_KNUCKLES := Vector2i(14894, 5096)

const MUSIC_ACT_1 := "Peak Panic Act 1"
const MUSIC_ACT_2 := "Peak Panic Act 2"
const MUSIC_VOLUME := 70

## Secret Sensor (A1 #2330; A2 #2498). Los sensores están fuera del mapa.
const SECRET_SOUND_ACT_1 := "54"
const SECRET_SOUND_ACT_2 := "You are one dedicated player"

## Objetos mal puestos en el .mfa (ZoneRules.layout_fixes), por acto e id.
## Los postes 576 (A1) y 148 (A2) están sobre el vacío. Los sensores secretos y
## el anillo gigante fuera del mapa se conservan fuera: el original no los usa.
const LAYOUT_FIXES := {
	1: {576: null},
	2: {148: null},
}

const C := preload("res://engine/physics_constants.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PARALLAX := preload("res://levels/peak_panic/common/peak_panic_parallax.gd")
const SWING := preload("res://levels/peak_panic/act_2/objects/swing.gd")
## Objetos que salen en los dos actos, en el orden en que se avanzan y se dibujan.
const COMMON_OBJECTS: Array[Script] = [
	preload("res://levels/peak_panic/common/objects/icicle.gd"),
	preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd"),
	preload("res://levels/peak_panic/common/objects/icer.gd"),
	preload("res://levels/peak_panic/common/objects/ice_piston.gd"),
	preload("res://levels/peak_panic/common/objects/snowboard.gd"),
	preload("res://levels/peak_panic/common/objects/falling_solid.gd"),
	preload("res://engine/simulation/objects/gimmicks/hang_bar.gd"),
	preload("res://engine/simulation/objects/gimmicks/air_bubbler.gd"),
]
## Los que solo salen en uno; van después de los comunes.
const ACT_OBJECTS := {
	1: [
		preload("res://levels/peak_panic/act_1/objects/floating_block.gd"),
		preload("res://levels/peak_panic/act_1/objects/oscillating_spikes.gd"),
	],
	2: [
		preload("res://levels/peak_panic/act_2/objects/fluffy_cloud.gd"),
		preload("res://levels/peak_panic/act_2/objects/pendulum_ball.gd"),
		SWING,
		preload("res://levels/peak_panic/act_2/objects/water_currents.gd"),
		preload("res://levels/peak_panic/act_2/objects/launcher.gd"),
		preload("res://levels/peak_panic/common/objects/snowfall.gd"),
		preload("res://levels/peak_panic/act_2/boss/arena_walls.gd"),
	],
}
## Jefes de cada acto, en el orden en que se avanzan y se dibujan.
const BOSSES := {
	1: [
		preload("res://levels/peak_panic/act_1/boss/fang_arena.gd"),
		preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd"),
	],
	2: [
		preload("res://levels/peak_panic/act_2/boss/fang_vehicle.gd"),
		preload("res://levels/peak_panic/act_2/boss/metal_sonic.gd"),
		preload("res://levels/peak_panic/act_2/boss/eggman_pendulum.gd"),
	],
}
const FANG_2 := preload("res://levels/peak_panic/act_2/boss/fang_vehicle.gd")
const FANG_ROUTE := preload("res://levels/peak_panic/act_2/boss/fang_route.gd")
## Fang del Acto 2 si este nivel lo tiene (A610): su ruta se crea con él.
var _fang: BossActor = null
## Al cargarse el script, LevelParallax conoce el perfil de los dos actos.
static var _parallax_registered := PARALLAX.register()


func _init(p_act: int) -> void:
	act = p_act
	assets_dir = ASSETS_DIR
	layout_file = "layout/act%d.json" % p_act
	collision_file = "collision/act%d.json" % p_act
	music_volume = MUSIC_VOLUME
	layout_fixes = LAYOUT_FIXES[p_act]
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
		keep_outside_map.append("Active 55")
	character_starts = {C.CHARACTER_KNUCKLES: {
		"position": knuckles_start, "facing_left": false}}
	for script: Script in COMMON_OBJECTS + ACT_OBJECTS[act] + BOSSES[act]:
		trigger_types.append_array(script.TRIGGER_TYPES)


func create_objects(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	for script: Script in COMMON_OBJECTS + ACT_OBJECTS[act]:
		out.append_array(script.claim(inert, params))
	if act == 2:
		SWING.attach_layout(out, JSON.parse_string(FileAccess.get_file_as_string(layout_path())))
	if _fang != null:
		out.append(FANG_ROUTE.create(out, _fang))
	return out


func create_bosses(inert: Array, params: Dictionary, character := C.CHARACTER_SONIC) -> Array:
	var out: Array = []
	_fang = null
	for script: Script in BOSSES[act]:
		var made: Array = script.claim(inert, params, character)
		if script == FANG_2 and not made.is_empty():
			_fang = made[0]
		out.append_array(made)
	return out
