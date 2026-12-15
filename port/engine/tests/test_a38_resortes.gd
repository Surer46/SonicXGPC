extends RefCounted
## Bloque A38: cada resorte (color x dirección) da al jugador exactamente la
## velocidad del original (decisión de Zuy 2026-12-08), en niveles sintéticos.
##
## Los esperados son literales copiados de los eventos (px/tick x 256 =
## subpíxeles/tick), no de las constantes del motor. Evento citado: acto 1.
## La velocidad se lee al final del tick del disparo (los resortes actúan
## después del paso del jugador, así que aún no se sumó gravedad ni fricción).

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _lv(map: LevelCollisionMap, springs: Array) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(map)
	lv.set_objects([], [], springs)
	return lv


## 128 x 64 celdas, suelo lleno en las filas 50..63: superficie y = 800.
static func _tall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	return m


static func _airborne(lv: Level, x: int, y: int, ysp: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = false
	p.jumping = false
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	return p


## Hacia arriba y diagonales: el jugador cae sobre el resorte; el disparo es el
## primer tick con ysp < 0. Devuelve [xsp, ysp] o [] si no dispara.
static func _fall_on(spring: Spring, start_y := 740) -> Array:
	var lv := _lv(_tall_map(), [spring])
	var p := _airborne(lv, 120, start_y, 0)
	var r := []
	for f in 40:
		lv.tick()
		if p.ysp < 0:
			r = [p.xsp, p.ysp]
			break
	lv.free()
	return r


## Hacia abajo: el jugador sube contra el resorte; el disparo es el primer tick
## con ysp > 0 (sin resorte tardaría más y valdría menos de 56).
static func _rise_into(color: String) -> Array:
	var lv := _lv(_tall_map(), [Spring.create(1, "Spring", 120, 400, color, "down")])
	var p := _airborne(lv, 120, 460, -1024)
	var r := []
	for f in 40:
		lv.tick()
		if p.ysp > 0:
			r = [p.xsp, p.ysp]
			break
	lv.free()
	return r


## Laterales: jugador quieto en la zona de cercanía, dispara en el tick 1.
## Devuelve [xsp, gsp].
static func _near(color: String, direction: String, player_x: int) -> Array:
	var lv := _lv(H.flat_floor_map(), [Spring.create(1, "Spring", 200, 144, color, direction)])
	var p := lv.add_player(ReplayInput.new(), player_x, 140)
	lv.tick()
	var r := [p.xsp, p.gsp]
	lv.free()
	return r


static func _check(label: String, got: Array, want: Array) -> Variant:
	if got != want:
		return "%s: %s; esperado %s" % [label, str(got), str(want)]
	return true


static func _up(color: String) -> Array:
	return _fall_on(Spring.create(1, "Spring", 120, 792, color, "up"))


static func _diagonal(color: String, direction: String) -> Array:
	return _fall_on(Spring.create(1, "Spring", 120, 784, color, direction))


# --- Rojos -------------------------------------------------------------------

func test_rojo_arriba() -> Variant:
	return _check("#1229 G = -14", _up("red"), [0, -3584])


func test_rojo_derecha() -> Variant:
	return _check("#1231 B = 16", _near("red", "right", 220), [4096, 4096])


func test_rojo_izquierda() -> Variant:
	return _check("#1232 B = -16", _near("red", "left", 180), [-4096, -4096])


func test_rojo_abajo() -> Variant:
	return _check("#1233 G = 16", _rise_into("red"), [0, 4096])


func test_rojo_arriba_derecha() -> Variant:
	return _check("#1234 B = 12, G = -12", _diagonal("red", "diagonal_up_right"), [3072, -3072])


func test_rojo_arriba_izquierda() -> Variant:
	return _check("#1235 B = -12, G = -12", _diagonal("red", "diagonal_up_left"), [-3072, -3072])


# --- Amarillos ---------------------------------------------------------------

func test_amarillo_arriba() -> Variant:
	return _check("#1238 G = -10", _up("yellow"), [0, -2560])


func test_amarillo_derecha() -> Variant:
	return _check("#1239 B = 10", _near("yellow", "right", 220), [2560, 2560])


func test_amarillo_izquierda() -> Variant:
	return _check("#1240 B = -10", _near("yellow", "left", 180), [-2560, -2560])


func test_amarillo_abajo() -> Variant:
	return _check("#1241 G = 10", _rise_into("yellow"), [0, 2560])


func test_amarillo_arriba_derecha() -> Variant:
	return _check("#1242 B = 6, G = -6", _diagonal("yellow", "diagonal_up_right"), [1536, -1536])


func test_amarillo_arriba_izquierda() -> Variant:
	return _check("#1243 B = -8, G = -8", _diagonal("yellow", "diagonal_up_left"), [-2048, -2048])


# --- Pushspring (acto 2) -----------------------------------------------------

func test_pushspring_arriba() -> Variant:
	var ps := PushSpring.create_push(1, "pushspring", 120, 773, PushSpring.NO_LIMIT, PushSpring.NO_LIMIT)
	# Su caja es más alta que la de Obj41_Up: se suelta desde más arriba.
	return _check("#1152 (frame 10) G = -10", _fall_on(ps, 690), [0, -2560])
