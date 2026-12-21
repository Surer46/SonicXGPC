extends RefCounted
## Bloque A129: la barrera de personaje de Final Fall ("Great! A WALL!",
## platform con behavior character_barrier) solo existe para Knuckles. En el
## original se destruye al empezar el acto con Sonic o Tails (Acto 1
## #2204/#2205, Acto 2 #2171/#2172: GlobalVal B == 0 o == 1).

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const ACT1 := "res://assets/final_fall/layout/act1.json"
const ACT2 := "res://assets/final_fall/layout/act2.json"
const COLLISION1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const WALL := "Great! A WALL!"


## Ids de las barreras que quedan cargadas (en platforms o en inert), ordenados.
static func _barrier_ids(res: ObjectLoader.Result) -> Array:
	var ids: Array = []
	for o: LevelObject in res.platforms:
		if o.object_name == WALL:
			ids.append(o.id)
	for e: Dictionary in res.inert:
		if str(e["object"]) == WALL:
			ids.append(int(e["id"]))
	ids.sort()
	return ids


## a) Con Sonic y Tails no hay ninguna barrera en ninguno de los dos actos; con
## Knuckles están las que quedan dentro del mapa (Acto 1: id 74; Acto 2:
## ids 12 y 194; la id 0 del Acto 2 está en y = -608 y la descarta el filtro).
func test_barrera_solo_para_knuckles() -> Variant:
	var expected := {
		C.CHARACTER_SONIC: {ACT1: [], ACT2: []},
		C.CHARACTER_TAILS: {ACT1: [], ACT2: []},
		C.CHARACTER_KNUCKLES: {ACT1: [74], ACT2: [12, 194]},
	}
	for who: int in expected:
		for path: String in expected[who]:
			var res := ObjectLoader.load_layout(path, who)
			if not res.ok:
				return "no cargó %s con personaje %d" % [path, who]
			var got := _barrier_ids(res)
			if got != expected[who][path]:
				return "%s personaje %d: barreras %s (esperado %s)" % [
					path.get_file(), who, str(got), str(expected[who][path])]
	# Sin argumento se juega Sonic: tampoco hay barrera.
	var d1 := ObjectLoader.load_layout(ACT1)
	var d2 := ObjectLoader.load_layout(ACT2)
	if not d1.ok or not d2.ok or not _barrier_ids(d1).is_empty() or not _barrier_ids(d2).is_empty():
		return "sin personaje (Sonic por omisión) quedan barreras: %s %s" % [
			str(_barrier_ids(d1)), str(_barrier_ids(d2))]
	return true


## b) En el Acto 1, Sonic anda por el suelo de x = 4520..4576 sin chocar con la
## barrera: la cruza y esta no está cargada en el nivel.
func test_sonic_pasa_por_la_barrera_acto1() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	if not lv.load_level(COLLISION1, WATER, 9, H.apply_ff_zone(lv, 1), ACT1):
		lv.free()
		return "no cargó el Acto 1"
	# Suelo real del tramo: superficie en y = 1088. Centro = 1088 - height_radius.
	var p := lv.add_player(H.hold(true, false, 240), 4480, 1088 - C.SONIC_HEIGHT_RADIUS)
	p.grounded = true
	p.ground_angle = 0
	var crossed := false
	for i in 240:
		lv.tick()
		if p.pixel_x() > 4620:
			crossed = true
			break
	var px := p.pixel_x()
	var barrier := false
	for e: Dictionary in lv.inert_objects:
		if str(e["object"]) == WALL:
			barrier = true
	lv.free()
	if barrier or not crossed:
		return "Sonic no cruzó x=4520..4576: x=%d barrera_cargada=%s" % [px, str(barrier)]
	return true
