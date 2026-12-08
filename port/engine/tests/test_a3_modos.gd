extends RefCounted
## Bloque A3: modos de 360° (AnglePos: suelo, pared derecha, techo, pared
## izquierda), Sonic_SlopeRepel con move_lock y el Loop 1 real de Final Fall
## acto 1 (recorte x 3350..4150, y 1920..2620).
##
## Los fotogramas de cada evento y los hashes son LITERALES GRABADOS de una
## corrida (no salen de una cuenta a mano: dependen de cientos de lecturas de
## sensores). Lo que sí se verifica por construcción en cada frame son las
## invariantes: el píxel central del jugador nunca está dentro de terreno, no
## sale del recorte, los modos aparecen en el orden correcto y move_lock = 30
## al soltarse. Si un cambio de física mueve un literal, hay que revisar que las
## invariantes sigan en pie antes de regrabarlo.

const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a3_terreno.gd")
const M := 1000000007


# --- Utilidades ---------------------------------------------------------------------

## true si el píxel (px, py) es sólido en la capa dada, leyendo las alturas
## (columnas contiguas desde arriba o desde abajo). Las plataformas top_only
## no cuentan: el centro del jugador puede pasar a través de ellas.
static func _solid_px(m: LevelCollisionMap, layer: int, px: int, py: int) -> bool:
	var t := m.get_cell(layer, px >> 4, py >> 4)
	if t == null or t.solidity == TileCollision.Solidity.TOP_ONLY:
		return false
	var h: int = t.heights[px & 15]
	var r := py & 15
	if h > 0:
		return r >= 16 - h
	if h < 0:
		return r < -h
	return false


static func _quadrant(a: int) -> int:
	return (a + 0x20) & 0xC0


static func _hash_step(h: int, p: Player) -> int:
	for v in [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, 1 if p.grounded else 0]:
		h = (h * 31 + ((v % M) + M) % M) % M
	return h


## Corre frames frames y devuelve un resumen:
## {first_q: {0xC0: f, 0x80: f, 0x40: f, 0: f (al volver)}, detach: f,
##  detach_lock: move_lock en ese frame, layer_b: primer frame en capa B,
##  hash, bad: "" o la primera invariante rota, player: estado final}.
static func _trace(p: Player, frames: int, crop: Rect2i, stop_x := 1 << 30) -> Dictionary:
	var m := p.collision_map
	var r := {"first_q": {}, "detach": -1, "detach_lock": -1, "land": -1, "land_angle": -1,
		"layer_b": -1, "hash": 0, "bad": "", "frames": 0}
	var seen := [false, false, false]   # 0xC0, 0x80, 0x40 ya vistos
	var h := 0
	for f in range(1, frames + 1):
		var was_grounded := p.grounded
		p.step()
		h = _hash_step(h, p)
		r["frames"] = f
		if r["bad"] == "":
			if _solid_px(m, p.collision_layer_index, p.pixel_x(), p.pixel_y()):
				r["bad"] = "frame %d: centro dentro del terreno en (%d, %d)" % [f, p.pixel_x(), p.pixel_y()]
			elif not crop.has_point(Vector2i(p.pixel_x(), p.pixel_y())):
				r["bad"] = "frame %d: fuera del recorte en (%d, %d)" % [f, p.pixel_x(), p.pixel_y()]
		if p.grounded:
			var q := _quadrant(p.ground_angle)
			var i := [0xC0, 0x80, 0x40].find(q)
			if i >= 0 and not seen[i]:
				if (i > 0 and not seen[i - 1]) and r["bad"] == "":
					r["bad"] = "frame %d: modo %d antes que el anterior" % [f, q]
				seen[i] = true
				r["first_q"][q] = f
			if q == 0 and seen[2] and not r["first_q"].has(0):
				r["first_q"][0] = f
			if not was_grounded and r["detach"] >= 0 and r["land"] < 0:
				r["land"] = f
				r["land_angle"] = p.ground_angle
		elif was_grounded and r["detach"] < 0:
			r["detach"] = f
			r["detach_lock"] = p.move_lock
		if p.collision_layer_index == LevelCollisionMap.Layer.B and r["layer_b"] < 0:
			r["layer_b"] = f
		if p.pixel_x() >= stop_x:
			break
	r["hash"] = h
	return r


# --- Círculo armado en la prueba -------------------------------------------------------

## Mapa de 64x64 celdas: todo sólido salvo un círculo hueco de radio 128 con
## centro (512, 512) (esquina de celda: cada celda cae en un solo cuadrante).
## Píxel sólido si (2px + 1 - 1024)^2 + (2py + 1 - 1024)^2 >= (2R)^2.
## Alturas con signo: abajo del centro desde abajo (+), arriba desde arriba (-).
## Anchos: a la derecha desde la derecha (+), a la izquierda desde la izquierda (-).
## Ángulo: el de la normal hacia el centro, (CalcAngle(dx, dy) - $40) & $FF,
## medido en el centro de la celda (255 se evita: es la marca).
static func circle_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 64)
	var full := m.add_tile(TileCollision.make_full())
	var r2 := 256 * 256
	for cy in 64:
		for cx in 64:
			var t := TileCollision.new()
			var n := 0
			for c in 16:
				var k := 0
				for rr in 16:
					var dx := 2 * (cx * 16 + c) + 1 - 1024
					var dy := 2 * (cy * 16 + rr) + 1 - 1024
					if dx * dx + dy * dy >= r2:
						k += 1
				t.heights[c] = k if cy >= 32 else -k
				n += k
			for rr in 16:
				var k := 0
				for c in 16:
					var dx := 2 * (cx * 16 + c) + 1 - 1024
					var dy := 2 * (cy * 16 + rr) + 1 - 1024
					if dx * dx + dy * dy >= r2:
						k += 1
				t.widths[rr] = k if cx >= 32 else -k
			if n == 0:
				continue
			if n == 256:
				m.set_cell(LevelCollisionMap.Layer.A, cx, cy, full)
				m.set_cell(LevelCollisionMap.Layer.B, cx, cy, full)
				continue
			var a := (MdTrig.calc_angle(cx * 16 + 8 - 512, cy * 16 + 8 - 512) - 0x40) & 0xFF
			t.angle = 254 if a == TileCollision.FLAGGED_ANGLE else a
			var idx := m.add_tile(t)
			m.set_cell(LevelCollisionMap.Layer.A, cx, cy, idx)
			m.set_cell(LevelCollisionMap.Layer.B, cx, cy, idx)
	return m


static var _circle: LevelCollisionMap = null

static func _circle_player(gsp: int, input: ReplayInput) -> Player:
	if _circle == null:
		_circle = circle_map()
	# Pies en y + 19 = 639: último píxel libre sobre el fondo (y 640).
	var p := H.make_player(_circle, input)
	p.set_pixel_position(512, 620)
	p.gsp = gsp
	return p


const CIRCLE_CROP := Rect2i(384, 384, 256, 256)


func test_circulo_rapido_recorre_los_cuatro_modos() -> Variant:
	var p := _circle_player(3072, H.hold(true, false, 120))
	var r := _trace(p, 120, CIRCLE_CROP)
	p.free()
	if r["bad"] != "":
		return r["bad"]
	if r["detach"] != -1:
		return "se soltó en el frame %d" % r["detach"]
	var q: Dictionary = r["first_q"]
	var got := [q.get(0xC0, -1), q.get(0x80, -1), q.get(0x40, -1), q.get(0, -1)]
	if got != [9, 24, 42, 58]:
		return "modos (pared der., techo, pared izq., suelo): %s, esperado [9, 24, 42, 58]" % str(got)
	return true


func test_circulo_lento_se_suelta_con_move_lock() -> Variant:
	var p := _circle_player(1536, ReplayInput.new().add(InputState.new(), 120))
	var r := _trace(p, 120, CIRCLE_CROP)
	p.free()
	if r["bad"] != "":
		return r["bad"]
	var got := [r["first_q"].get(0xC0, -1), r["detach"], r["detach_lock"], r["first_q"].has(0x80)]
	# Sube por la pared derecha (frame 20) y con |gsp| < $280 en pared
	# Sonic_SlopeRepel lo suelta (frame 30) con move_lock 30; no llega al techo.
	if got != [20, 30, 30, false]:
		return "pared der., soltarse, move_lock, techo: %s, esperado [20, 30, 30, false]" % str(got)
	return true


# --- Loop 1 real (Final Fall acto 1) ------------------------------------------------------

const LOOP_CROP := Rect2i(3350, 1920, 800, 700)


## Inicio: suelo plano antes del loop, x 3400, y 2216, capa A.
static func _loop_player(gsp: int, input: ReplayInput) -> Player:
	var p := H.make_player(T.act1(), input)
	p.set_pixel_position(3400, 2216)
	p.gsp = gsp
	return p


func test_loop1_con_velocidad_lo_recorre() -> Variant:
	if T.act1() == null:
		return "act1.json no cargó"
	var p := _loop_player(3072, H.hold(true, false, 100))
	var r := _trace(p, 100, LOOP_CROP, 4100)
	var fin := [r["frames"], p.pixel_x(), p.pixel_y(), p.grounded, p.ground_angle, p.collision_layer_index]
	p.free()
	if r["bad"] != "":
		return r["bad"]
	if r["detach"] != -1:
		return "se soltó en el frame %d" % r["detach"]
	var q: Dictionary = r["first_q"]
	var got := [q.get(0xC0, -1), q.get(0x80, -1), r["layer_b"], q.get(0x40, -1), q.get(0, -1)]
	if got != [29, 41, 45, 51, 63]:
		return "eventos (pared der., techo, capa B, pared izq., suelo): %s, esperado [29, 41, 45, 51, 63]" % str(got)
	# Frame 100: de vuelta en suelo plano (y 2328) a la derecha del loop, en la
	# capa B (el cambiador del techo la fija; ver la entrega A3).
	if fin != [100, 4073, 2328, true, 0, LevelCollisionMap.Layer.B]:
		return "final: %s, esperado [100, 4073, 2328, true, 0, 1]" % str(fin)
	if r["hash"] != 891873873:  # B10: ángulos de loop corregidos (antes 63729194)
		return "hash %d, esperado 891873873" % r["hash"]
	return true


func test_loop1_sin_velocidad_se_suelta_y_cae() -> Variant:
	if T.act1() == null:
		return "act1.json no cargó"
	var p := _loop_player(2048, ReplayInput.new().add(InputState.new(), 140))
	var r := _trace(p, 140, LOOP_CROP)
	var fin := [p.collision_layer_index, r["first_q"].has(0x80)]
	p.free()
	if r["bad"] != "":
		return r["bad"]
	var got := [r["detach"], r["detach_lock"], r["land"], r["land_angle"]]
	if got != [67, 30, 99, 212]:
		return "soltarse, move_lock, aterrizar, ángulo: %s, esperado [67, 30, 99, 212]" % str(got)
	if fin != [LevelCollisionMap.Layer.A, false]:
		return "capa / llegó al techo: %s" % str(fin)
	return true


func test_loop1_determinista() -> Variant:
	if T.act1() == null:
		return "act1.json no cargó"
	var hs := []
	for i in 2:
		var p := _loop_player(3072, H.hold(true, false, 100))
		hs.append(_trace(p, 100, LOOP_CROP, 4100)["hash"])
		p.free()
	if hs[0] != hs[1]:
		return "hashes distintos: %s" % str(hs)
	return true
