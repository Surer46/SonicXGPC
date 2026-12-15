extends RefCounted
## Bloque A6: resortes (Obj41 de Sonic 2) y SolidObject, en niveles sintéticos
## cargados en memoria (Level.load_map + set_objects).
##
## Esperados calculados a mano (entrega A6, sección "Cálculos a mano"), no
## llamando al motor. Fuerzas del original (A38): amarillo arriba/lados/abajo
## -2560, amarillo arriba-derecha -1536, rojo arriba -3584, rojo lateral -4096.
## Gravedad 56 ($38); en el aire el jugador se mueve con la velocidad vieja y
## después suma gravedad. Sin salto, Sonic_UpVelCap recorta ysp < -$FC0
## (-4032); ningún lanzamiento vertical llega a ese tope.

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


## Jugador cayendo (sin salto, radios de pie 9/19, ysp 0) desde (x, y).
static func _dropped(lv: Level, x: int, y: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = false
	p.jumping = false
	p.ysp = 0
	p.xsp = 0
	p.gsp = 0
	return p


# --- Resorte hacia arriba ----------------------------------------------------
# Resorte Up en (120, 792); jugador cae desde (120, 740): y_sub(n) = 189440 +
# 28n(n-1). SolidObject: h = 8 + 19 = 27, dy = py - 792 + 4 + 27 = py - 761.
# Frame 14: y_sub 194536 -> py 759 (dy < 0). Frame 15: y_sub 195320 -> py 762,
# dy = 1; d0 = 27 > 1 -> TopBottom -> Landed: dy - 4 = -3, y += 2 -> py 764
# (= 792 - 8 - 20). Mismo frame: standing -> loc_189CA: y += 8 -> y_sub
# 197880 (py 772), ysp = fuerza.
# Amarillo: y_sub(k) = 197880 - 2560k + 28k(k-1) tras k frames de vuelo;
# mínimo en k = 46 (frame 61): 197880 - 117760 + 57960 = 138080 (py 539).
# Rojo (-3584, sin recorte): y_sub(k) = 197880 - 3584k + 28k(k-1);
# mínimo (empate k = 64 y 65) primero en el frame 79: 197880 - 229376 +
# 112896 = 81400 (py 317).

static func _run_up(color: String, frames: int) -> Array:
	var lv := _lv(_tall_map(), [Spring.create(1, "Spring", 120, 792, color, "up")])
	var p := _dropped(lv, 120, 740)
	var at15 := []
	var min_y := 1 << 30
	var min_f := -1
	for f in range(1, frames + 1):
		lv.tick()
		if f == 14:
			at15.append(p.pixel_y())
		if f == 15:
			at15.append_array([p.pixel_y(), p.y_sub, p.ysp, p.grounded])
		if f > 15 and p.y_sub < min_y:
			min_y = p.y_sub
			min_f = f
	lv.free()
	return [at15, min_f, min_y, min_y >> 8]


func test_resorte_amarillo_arriba() -> Variant:
	var r := _run_up("yellow", 80)
	if r != [[759, 772, 197880, -2560, false], 61, 138080, 539]:
		return "amarillo: %s; esperado [[759, 772, 197880, -2560, false], 61, 138080, 539]" % str(r)
	return true


func test_resorte_rojo_arriba() -> Variant:
	var r := _run_up("red", 100)
	if r != [[759, 772, 197880, -3584, false], 79, 81400, 317]:
		return "rojo: %s; esperado [[759, 772, 197880, -3584, false], 79, 81400, 317]" % str(r)
	return true


# --- Resorte lateral ---------------------------------------------------------
# Resorte "left" (x_flip) en (200, 144) sobre el suelo plano (y = 160);
# d1 = $13 = 19, d2 = $E = 14. El jugador camina a la derecha desde
# (64, 140): x_sub = 16384 + 6n(n+1). La zona de cercanía (con flip,
# [180, 200) x [120, 168)) exige -gsp >= 0: caminando a la derecha no dispara.
# SolidObject: d0 = px - 200 + 19 >= 0 -> px >= 181. Frame 70: 16384 + 29820
# = 46204 -> px 180 (d0 = -1). Frame 71: 16384 + 30672 = 47056 -> px 183,
# d0 = 2; h = 33, dy = 140 - 144 + 4 + 33 = 33 (= h) -> dist_y 33 >= dist_x
# 2 -> LeftRight: d0 > 0 y xsp >= 0 -> gsp = xsp = 0, x -= 2 -> x_sub 46544
# (px 181); empuje. Obj41: jugador a la izquierda con flip -> loc_18AEE:
# xsp = -2560, x += 8 -> x_sub 48592 (px 189), move_lock $F = 15,
# gsp = -2560, mira a la izquierda.
# Frames 72..86: move_lock > 0 (Sonic_SlopeRepel lo descuenta después de
# mover): sin input ni fricción (derecha sostenida), gsp -2560:
# x_sub(86) = 48592 - 15 * 2560 = 10192 (px 39), move_lock 0 al final del 86.
# Frame 87: derecha contra gsp < 0 -> deceleración $80: gsp -2432,
# x_sub 7760 (px 30).
# La anim 3 (disparo) dura los frames 71..80: el jugador sale de la zona de
# cercanía en el frame 73 (px 169), así que no vuelve a disparar.

func test_resorte_lateral_velocidad_y_bloqueo() -> Variant:
	var lv := _lv(H.flat_floor_map(), [Spring.create(1, "Spring", 200, 144, "yellow", "left")])
	var p := lv.add_player(H.hold(true, false, 100), 64, 140)
	var snap := {}
	for f in range(1, 88):
		lv.tick()
		if f in [70, 71, 72, 85, 86, 87]:
			snap[f] = [p.pixel_x(), p.x_sub, p.xsp, p.gsp, p.move_lock, p.grounded]
	var facing := p.facing_left
	lv.free()
	var want := {
		70: [180, 46204, 840, 840, 0, true],
		71: [189, 48592, -2560, -2560, 15, true],
		72: [179, 46032, -2560, -2560, 14, true],
		85: [49, 12752, -2560, -2560, 1, true],
		86: [39, 10192, -2560, -2560, 0, true],
		87: [30, 7760, -2432, -2432, 0, true],
	}
	for f in want:
		if snap[f] != want[f]:
			return "frame %d: %s; esperado %s" % [f, str(snap[f]), str(want[f])]
	if not facing:
		return "debería mirar a la izquierda"
	return true


## Resorte "right" (sin flip) en (200, 144): el jugador quieto (gsp = 0) en
## la zona de delante [200, 240) x [120, 168) dispara por cercanía
## (loc_18BC6, "tst.w d4 / bmi"). Rojo: xsp = -(-4096) = 4096, x += 8 - 16.
## Jugador en (220, 140), frame 1: suelo sin input, no se mueve; resorte:
## SolidObject d0 = 220 - 200 + 19 = 39 > 38 -> sin contacto; cercanía:
## dispara -> x_sub 56320 - 2048 = 54272 (px 212), gsp 2560, move_lock 15.
func test_resorte_lateral_por_cercania() -> Variant:
	var lv := _lv(H.flat_floor_map(), [Spring.create(1, "Spring", 200, 144, "red", "right")])
	var p := lv.add_player(ReplayInput.new(), 220, 140)
	lv.tick()
	var r := [p.pixel_x(), p.x_sub, p.xsp, p.gsp, p.move_lock, p.facing_left]
	lv.free()
	if r != [212, 54272, 4096, 4096, 15, false]:
		return "cercanía: %s; esperado [212, 54272, 4096, 4096, 15, false]" % str(r)
	return true


# --- Resorte diagonal --------------------------------------------------------
# Resorte diagonal_up_right en (120, 784); jugador cae desde (120, 740).
# SlopedSolid: d1 = 27, d2 = $10; d0 = 27 -> d5 = 13; slope[13] - slope[0] =
# $0C - $10 = -4 -> techo en 784 + 4 = 788; h = 35; dy = py - 788 + 4 + 35 =
# py - 749. y_sub(n) = 189440 + 28n(n-1): frame 9 py 747, frame 10
# y_sub 191960 -> py 749, dy 0 -> TopBottom -> Landed: dy - 4 = -4,
# y += 3 -> y_sub 192728 (py 752). Standing, sin flip: 120 - 4 < 120 ->
# loc_18DB4: ysp = xsp = -1536 (#1242), y += 6, x += 6, x -= 12, xsp = 1536:
# x_sub 30720 - 1536 = 29184 (px 114), y_sub 194264 (py 758).
# Frame 11: x_sub 30720 (px 120), y_sub 192728 (py 752), ysp -1480.

func test_resorte_diagonal() -> Variant:
	var lv := _lv(_tall_map(), [Spring.create(1, "Spring", 120, 784, "yellow", "diagonal_up_right")])
	var p := _dropped(lv, 120, 740)
	var snap := []
	for f in range(1, 12):
		lv.tick()
		if f >= 9:
			snap.append([p.pixel_x(), p.pixel_y(), p.xsp, p.ysp, p.grounded])
	var facing := p.facing_left
	lv.free()
	var want := [
		[120, 747, 0, 504, false],
		[114, 758, 1536, -1536, false],
		[120, 752, 1536, -1480, false],
	]
	if snap != want:
		return "diagonal: %s; esperado %s" % [str(snap), str(want)]
	if facing:
		return "debería mirar a la derecha"
	return true


# --- Resorte hacia abajo -----------------------------------------------------
# Resorte Down en (120, 400); jugador sube desde (120, 460) con ysp -1024 (sin
# salto). y_sub(n) = 117760 - 1024n + 28n(n-1); h = 27, dy = py - 400 + 31,
# contacto si dy < 54 -> py <= 422. Frame 14: 108520 -> py 423 (dy 54, no).
# Frame 15: 108280 -> py 422, ysp -184; dy 53 > h -> dy = 53 - 4 - 54 = -5,
# dist_y 5 < dist_x 27 -> TopBottom: dy < 0, ysp < 0 -> y -= -5 ->
# y_sub 109560, ysp 0 -> BOTTOM -> loc_18CC6: y -= 8 -> 107512 (py 419),
# ysp = 2560.
# Frame 16: y_sub 110072 (py 429), ysp 2616; dy = 60 -> sin contacto.

func test_resorte_abajo_desde_abajo() -> Variant:
	var lv := _lv(_tall_map(), [Spring.create(1, "Spring", 120, 400, "yellow", "down")])
	var p := _dropped(lv, 120, 460)
	p.ysp = -1024
	var snap := []
	for f in range(1, 17):
		lv.tick()
		if f >= 14:
			snap.append([p.pixel_y(), p.y_sub, p.ysp, p.grounded])
	lv.free()
	var want := [
		[423, 108520, -240, false],
		[419, 107512, 2560, false],
		[429, 110072, 2616, false],
	]
	if snap != want:
		return "abajo: %s; esperado %s" % [str(snap), str(want)]
	return true


# --- SolidObject -------------------------------------------------------------
# De pie: resorte "right" en (200, 144), d3 = $F. Jugador cae desde (200, 100):
# y_sub(n) = 25600 + 28n(n-1); h = 33, dy = py - 107. Frame 8: 27168 -> py
# 106. Frame 9: 27616 -> py 107, dy 0 -> Landed: y += 3 -> y_sub 28384
# (py 110). Desde el frame 10 MvSonicOnPtfm: y = 144 - 15 - 19 = 110.
# Cercanía: py 110 < 144 - 24 = 120 -> no dispara.

func test_solido_de_pie_sobre_lateral() -> Variant:
	var lv := _lv(H.flat_floor_map(), [Spring.create(1, "Spring", 200, 144, "yellow", "right")])
	var p := _dropped(lv, 200, 100)
	var snap := []
	for f in range(1, 41):
		lv.tick()
		if f in [8, 9, 40]:
			snap.append([p.pixel_x(), p.pixel_y(), p.grounded, p.on_object, p.xsp])
	lv.free()
	var want := [
		[200, 106, false, false, 0],
		[200, 110, true, true, 0],
		[200, 110, true, true, 0],
	]
	if snap != want:
		return "de pie: %s; esperado %s" % [str(snap), str(want)]
	return true


## Empujando de lado sin pasar: resorte "right" (sin flip) en (200, 144) y el
## jugador llega por la izquierda (lado de atrás: no dispara). Frame 71 como en
## el lateral: px 183 -> x -= 2 -> x_sub 46544 (px 181, sub 208), xsp 0.
## Frame 72: gsp 12 -> sub 220. Frame 73: 24 -> 244 (px 181). Frame 74: 36 ->
## sub 280 (px 182), d0 = 1 -> x -= 1 -> x_sub 46360 (px 181, sub 24), xsp 0.
## Al final de cada tick queda en px 181 (cada vez que llega a 182, d0 = 1 lo
## devuelve): nunca pasa ni sale disparado.
func test_solido_empuje_lateral_sin_pasar() -> Variant:
	var lv := _lv(H.flat_floor_map(), [Spring.create(1, "Spring", 200, 144, "yellow", "right")])
	var p := lv.add_player(H.hold(true, false, 200), 64, 140)
	var snap := {}
	var max_px := 0
	for f in range(1, 201):
		lv.tick()
		max_px = maxi(max_px, p.pixel_x())
		if f in [71, 73, 74]:
			snap[f] = [p.x_sub, p.xsp, p.pushing]
	var r := [snap[71], snap[73], snap[74], max_px, p.move_lock, p.pushing]
	lv.free()
	var want := [[46544, 0, true], [46580, 24, true], [46360, 0, true], 181, 0, true]
	if r != want:
		return "empuje: %s; esperado %s" % [str(r), str(want)]
	return true
