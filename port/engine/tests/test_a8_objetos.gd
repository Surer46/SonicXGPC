extends RefCounted
## Bloque A8: pushspring de Final Fall 2 (eventos #1152, #2204, #2205), su
## carga desde el layout del acto 2 y la medición del suelo bajo la posición
## propuesta para el Monitor_1up 2 (id 318).
##
## Valores esperados calculados a mano (cuentas en cada prueba).
##
## Mapa común (el de test_a7_objetos): 128 x 64 celdas, superficie y = 800.
## De pie el jugador queda en y = 780. El pushspring (media altura 27) apoyado
## en el suelo tiene centro y = 800 - 27 = 773.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const LAYOUT2 := "res://assets/final_fall/layout/act2.json"
const FF2 := "res://assets/final_fall/collision/act2.json"


static func _lv(springs: Array) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	lv.set_objects([], [], springs)
	return lv


static func _standing(lv: Level, x: int, src: InputSource) -> Player:
	var p := lv.add_player(src, x, 780)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


## Corre n ticks y devuelve la x del pushspring tras cada uno.
static func _run(lv: Level, ps: PushSpring, n: int) -> Array:
	var xs := []
	for i in n:
		lv.tick()
		xs.append(ps.x)
	return xs


## Pasos de la historia de x: todos deben ser 0 o step; devuelve cuántos son step
## (-1 si hay otro valor).
static func _steps(x0: int, xs: Array, step: int) -> int:
	var prev := x0
	var n := 0
	for v: int in xs:
		var d := v - prev
		if d == step:
			n += 1
		elif d != 0:
			return -1
		prev = v
	return n


## Límites del acto 2. LBlock: imagen 1381 (32 x 32, hotspot (16, 16)) en
## (3156, 1003) -> rect x [3140, 3172). RBlock en (3445, 1009) -> x desde 3429.
## Pushspring: imagen de 33 de ancho, centro = izquierda + 17, derecha =
## centro + 15. min = 3172 + 17 = 3189; max = 3428 - 15 = 3413.
func test_pushspring_limites() -> Variant:
	var lim := PushSpring.limits_from_blocks(Rect2i(3140, 987, 32, 32), Rect2i(3429, 993, 32, 32), 33)
	if lim != Vector2i(3189, 3413):
		return "límites: %s" % str(lim)
	var none := PushSpring.limits_from_blocks(Rect2i(), Rect2i(), 33)
	if none != Vector2i(PushSpring.NO_LIMIT, PushSpring.NO_LIMIT):
		return "sin bloques: %s" % str(none)
	return true


## Carga real del acto 2: id 181 (imagen 1652, 33 x 54, hotspot (16, 59)) en
## (3223, 1025) -> centro (3223 - 16 + 17, 1025 - 59 + 27) = (3224, 993).
## Es el único PushSpring y los bloques siguen inertes.
func test_pushspring_carga_ff2() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT2)
	if not res.ok:
		return "no cargó %s" % LAYOUT2
	var found: Array = []
	for s: Spring in res.springs:
		if s is PushSpring:
			found.append(s)
	if found.size() != 1:
		return "pushsprings: %d" % found.size()
	var ps: PushSpring = found[0]
	var r := [ps.id, ps.x, ps.y, ps.min_x, ps.max_x, ps.force, ps.dir]
	if r != [181, 3224, 993, 3189, 3413, -0xA00, Spring.Dir.UP]:
		return "pushspring: %s" % str(r)
	var blocks := []
	for e: Dictionary in res.inert:
		if int(e["id"]) in [174, 176]:
			blocks.append(int(e["id"]))
	if blocks != [174, 176]:
		return "bloques inertes: %s" % str(blocks)
	return true


## Empujado a la derecha con límite 310 desde 300: avanza de 1 en 1 px hasta
## 310 (10 pasos) y ahí se queda; el jugador queda pegado a su izquierda.
func test_pushspring_empuje_derecha() -> Variant:
	var ps := PushSpring.create_push(1, "ps", 300, 773, 200, 310)
	var lv := _lv([ps])
	var p := _standing(lv, 240, H.hold(true, false, 400))
	var xs := _run(lv, ps, 300)
	var r := [ps.x, _steps(300, xs, 1), p.pixel_x() < ps.x, ps.x - p.pixel_x() <= 30]
	lv.free()
	if r != [310, 10, true, true]:
		return "derecha: %s" % str(r)
	return true


## Empujado a la izquierda con límite 290 desde 300: 10 pasos de -1.
func test_pushspring_empuje_izquierda() -> Variant:
	var ps := PushSpring.create_push(1, "ps", 300, 773, 290, 400)
	var lv := _lv([ps])
	var p := _standing(lv, 360, H.hold(false, true, 400))
	var xs := _run(lv, ps, 300)
	var r := [ps.x, _steps(300, xs, -1), p.pixel_x() > ps.x]
	lv.free()
	if r != [290, 10, true]:
		return "izquierda: %s" % str(r)
	return true


## Sin entrada no se mueve: empuja 40 ticks y suelta; desde ese momento la x
## del pushspring no cambia en 60 ticks. Sin límite (NO_LIMIT) a la derecha
## tampoco se mueve.
func test_pushspring_sin_empuje_quieto() -> Variant:
	var ps := PushSpring.create_push(1, "ps", 300, 773, 200, 400)
	var lv := _lv([ps])
	var src := ReplayInput.new().add(InputState.make(false, true), 40).add(InputState.make(), 60)
	_standing(lv, 260, src)
	_run(lv, ps, 40)
	var at_release := ps.x
	_run(lv, ps, 60)
	var after := ps.x
	lv.free()
	var ps2 := PushSpring.create_push(2, "ps", 300, 773, 200, PushSpring.NO_LIMIT)
	var lv2 := _lv([ps2])
	_standing(lv2, 260, H.hold(true, false, 200))
	_run(lv2, ps2, 200)
	var unbounded := ps2.x
	lv2.free()
	if at_release <= 300 or after != at_release or unbounded != 300:
		return "soltar / sin límite: %d %d %d" % [at_release, after, unbounded]
	return true


## Por arriba (#1152) es un resorte amarillo: el jugador que cae encima sale
## con y_vel -$A00 = -2560 y en el aire. El pushspring no se mueve.
func test_pushspring_arriba() -> Variant:
	var ps := PushSpring.create_push(1, "ps", 300, 773, 200, 400)
	var lv := _lv([ps])
	var p := lv.add_player(ReplayInput.new(), 300, 700)
	p.grounded = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	var n := 0
	while p.ysp >= 0 and n < 120:
		lv.tick()
		n += 1
	var r := [p.ysp, p.grounded, ps.x]
	lv.free()
	if r != [C.SPRING_FORCE_YELLOW, false, 300]:
		return "arriba (%d ticks): %s" % [n, str(r)]
	return true


## A8, punto 6: suelo bajo la posición propuesta del Monitor_1up 2 en FF2,
## centro (14898, 1538), base y = 1554. Se mide con TileSensor en la capa A
## (la que usa el monitor) y se imprime; la prueba solo exige que haya suelo
## a menos de un tile (|d| < 16) del pie del monitor (radio $F).
func test_1up_ff2_suelo() -> Variant:
	var map := LevelCollisionMap.load_json(FF2)
	if map == null:
		return "no cargó %s" % FF2
	var d_a := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, 14898, 1538, C.MONITOR_Y_RADIUS)
	var d_b := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.B, 14898, 1538, C.MONITOR_Y_RADIUS)
	print("A8 Monitor_1up 2 (14898, 1538) r%d: suelo capa A %d, capa B %d" % [C.MONITOR_Y_RADIUS, d_a, d_b])
	# Orquestador (auditoría A8): la posición propuesta cae dentro de un bloque
	# macizo (y 1512-1600); un barrido de y da la superficie en y = 1512, así
	# que el centro va en y = 1497 (41 px más arriba), donde d = 0.
	var d_ok := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, 14898, 1497, C.MONITOR_Y_RADIUS)
	print("A8 Monitor_1up 2 (14898, 1497): suelo capa A %d" % d_ok)
	if d_a >= 0 or d_ok != 0:
		return "suelo inesperado: capa A %d (y 1538), %d (y 1497)" % [d_a, d_ok]
	return true

