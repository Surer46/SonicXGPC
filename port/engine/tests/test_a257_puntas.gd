extends RefCounted
## A257: el centro de Sonic no entra en el terreno. Una prueba por regla con
## mapas pequeños, tiros reales contra puntas de Final Fall (misma semilla =
## mismo estado inicial y mismas entradas) y una pasada corta por las puntas.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")

const TICKS := 45

## [acto, capa, punta x, punta y, semilla, estado final [x_sub, y_sub]].
const SHOTS := [
	[1, 0, 3849, 2090, 7859034, 988365, 564773],
	[1, 0, 5593, 1280, 7890857, 1426713, 371037],
	[1, 0, 5600, 1212, 7892900, 1427124, 366212],
	[1, 0, 7371, 2551, 7933887, 1889900, 670121],
	[1, 0, 7371, 2551, 7933899, 1917317, 670087],
	[1, 1, 3526, 2150, 7843783, 892819, 549173],
	[1, 1, 5605, 1218, 7895012, 1437005, 339648],
	[1, 1, 5605, 1218, 7895057, 1436976, 341582],
	[1, 1, 7366, 1318, 7933791, 1856895, 350134],
	[1, 1, 9000, 740, 7959989, 2305454, 198847],
	[1, 1, 9008, 692, 7962035, 2298643, 174743],
	[1, 1, 9048, 684, 7964124, 2306296, 156491],
	# A556: baja por pared (ángulo 44) a piso plano (ángulo 0) y frena.
	[1, 1, 9199, 641, 7976871, 2337204, 135143],
	[2, 0, 2938, 1249, 15600665, 766147, 307000],
	[2, 0, 4355, 1411, 15651557, 1138335, 433927],
]

var _maps := {}


class Shot extends InputSource:
	var s := InputState.new()
	var r: RandomNumberGenerator
	var n := 0

	func poll() -> InputState:
		if n <= 0:
			n = r.randi_range(5, 40)
			var k := r.randi_range(0, 5)
			s = InputState.make(k in [1, 4], k in [2, 5], false, k == 3 and r.randf() < 0.5, false, r.randf() < 0.6)
		else:
			s = s.duplicate_state()
			s.jump_pressed = false
		if r.randf() < 0.03:
			s.jump_pressed = true
			s.jump_held = true
		n -= 1
		return s


func _act(act: int) -> LevelCollisionMap:
	if not _maps.has(act):
		_maps[act] = LevelCollisionMap.load_json("res://assets/final_fall/collision/act%d.json" % act)
	return _maps[act]


static func _sol(m: LevelCollisionMap, l: int, x: int, y: int) -> bool:
	var t := m.get_cell_at(l, x, y)
	if t == null or not t.is_solid_all_sides():
		return false
	var h := t.heights[x & 15]
	var ry := y & 15
	return ry >= 16 - h if h > 0 else (ry < -h if h < 0 else false)


static func _crosses(m: LevelCollisionMap, l: int, a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(maxi(absi(b.x - a.x), absi(b.y - a.y)), 1)
	for i in range(1, n + 1):
		if _sol(m, l, a.x + (b.x - a.x) * i / n, a.y + (b.y - a.y) * i / n):
			return true
	return false


static func _free_box(m: LevelCollisionMap, l: int, x: int, y: int, w: int, h: int) -> bool:
	for dx in [-w, -w / 2, 0, w / 2, w]:
		for dy in range(-h, h + 1, 3):
			if _sol(m, l, x + dx, y + dy):
				return false
	return true


## Un tiro contra la punta (px, py): [cruzó sólido, x_sub, y_sub], o [] si la
## semilla arranca dentro del terreno.
func shot(act: int, l: int, px: int, py: int, shot_seed: int) -> Array:
	var m := _act(act)
	var r := RandomNumberGenerator.new()
	r.seed = shot_seed
	var roll := r.randf() < 0.6
	var w := 7 if roll else 9
	var h := 14 if roll else 19
	var x := px + r.randi_range(-45, 45)
	var y := py + r.randi_range(-70, 60)
	if not _free_box(m, l, x, y, w + 2, h + 1):
		return []
	var p := Player.new()
	p.collision_map = m
	p.collision_layer_index = l
	p.use_map_switchers = false
	p.set_pixel_position(x, y)
	p.x_sub += r.randi_range(0, 255)
	p.y_sub += r.randi_range(0, 255)
	p.grounded = false
	p.rolling = roll
	p.width_radius = w
	p.height_radius = h
	p.jumping = roll
	p.xsp = r.randi_range(-1800, 1800) if r.randf() < 0.8 else r.randi_range(-4000, 4000)
	p.ysp = r.randi_range(-1700, 2600) if r.randf() < 0.8 else r.randi_range(-4000, 4000)
	p.facing_left = p.xsp < 0
	var input := Shot.new()
	input.r = r
	p.input_source = input
	var crossed := false
	for t in TICKS:
		var from := Vector2i(p.pixel_x(), p.pixel_y())
		p.step()
		var to := Vector2i(p.pixel_x(), p.pixel_y())
		if to.x < 20 or to.x > m.width_px - 20 or to.y < 20 or to.y > m.height_px - 20:
			break
		if _crosses(m, l, from, to):
			crossed = true
			break
	var out := [crossed, p.x_sub, p.y_sub]
	p.free()
	return out


# --- Tiros reales ----------------------------------------------------------------

func test_tiros_reales_contra_puntas() -> Variant:
	for c in SHOTS:
		var got := shot(c[0], c[1], c[2], c[3], c[4])
		var want := [false, c[5], c[6]]
		if got != want:
			return "tiro %s: %s, esperado %s" % [str(c.slice(0, 5)), str(got), str(want)]
	return true


func test_pasada_corta_por_las_puntas() -> Variant:
	var total := 0
	for act in [1, 2]:
		var m := _act(act)
		var n := 0
		for cx in range(4, m.width_px / 16 - 4):
			for cy in m.height_px / 16:
				for l in 2:
					var t := m.get_cell(l, cx, cy)
					if t == null or not t.is_solid_all_sides():
						continue
					var x := cx * 16 + 8
					var y := cy * 16
					if _sol(m, l, x, y - 1) or _sol(m, l, x - 20, y + 2):
						continue
					n += 1
					if n % 12 != 0:
						continue
					var got := shot(act, l, x, y, n * 31 + act)
					if got.is_empty():
						continue
					total += 1
					if got[0]:
						return "acto %d capa %d punta (%d, %d): el centro entra" % [act, l, x, y]
	if total < 100:
		return "solo %d tiros" % total
	return true


# --- Superficie al aterrizar -----------------------------------------------------

## Mapa de 32x32 celdas con sólido donde solid.call(x, y), por columnas.
static func _map_of(solid: Callable) -> LevelCollisionMap:
	var m := LevelCollisionMap.create(32, 32)
	for cx in 32:
		for cy in 32:
			var heights := []
			var any := false
			for i in 16:
				var x: int = cx * 16 + i
				var up := 0
				while up < 16 and solid.call(x, cy * 16 + 15 - up):
					up += 1
				var down := 0
				while down < 16 and solid.call(x, cy * 16 + down):
					down += 1
				heights.append(up if up > 0 else -down)
				any = any or up > 0 or down > 0
			if any:
				m.fill_rect(cx, cy, 1, 1, m.add_tile(H.make_tile(heights, 255)))
	return m


static func _probe(m: LevelCollisionMap, x: int, y: int) -> Player:
	var p := Player.new()
	p.collision_map = m
	p.use_map_switchers = false
	p.set_pixel_position(x, y)
	return p


static func _runnable(m: LevelCollisionMap, x: int, y: int, angle: int) -> bool:
	var p := _probe(m, x, y)
	var r := PlayerSurface.runnable(p, angle)
	p.free()
	return r


func test_costado_recto_es_pared() -> Variant:
	var wall := _map_of(func(x: int, _y: int) -> bool: return x >= 200)
	if _runnable(wall, 190, 240, 0xC0) or _runnable(wall, 190, 240, 0xB8):
		return "pared vertical tomada como superficie"
	# A unos 11 grados de la vertical, sin curva.
	var leaning := _map_of(func(x: int, y: int) -> bool: return x >= 200 + (240 - y) / 5)
	if _runnable(leaning, 188, 240, 0xB9):
		return "pared algo inclinada tomada como superficie"
	var slope := _map_of(func(x: int, y: int) -> bool: return x >= 200 + (240 - y))
	if not _runnable(slope, 190, 240, 0xE0):
		return "cuesta de 45 grados tomada como pared"
	var p := _probe(wall, 190, 240)
	PlayerAir.land(p, 0, 0xC0)
	var angle := p.ground_angle
	p.free()
	if angle != 0:
		return "aterrizar en una pared plana deja ángulo %d" % angle
	return true


func test_interior_de_loop_es_superficie() -> Variant:
	var loop := _map_of(func(x: int, y: int) -> bool: return (x - 256) * (x - 256) + (y - 256) * (y - 256) >= 96 * 96)
	if not _runnable(loop, 340, 256, 0xC0):
		return "costado del loop"
	if not _runnable(loop, 316, 316, 0xE0):
		return "a 45 grados del loop"
	# Un tubo ancho curva poco: con el ángulo de pared exacto sigue valiendo.
	var tube := _map_of(func(x: int, y: int) -> bool: return x >= 200 - (y - 240) * (y - 240) / 440)
	if not _runnable(tube, 188, 240, 0xC0):
		return "costado de tubo ancho tomado como pared"
	return true


func test_superficies_reales() -> Variant:
	# [acto, capa, x, y, ángulo, se puede correr]
	for c in [
		# A354: el escalón de una pared recta, no un sitio por el que correr.
		[1, 0, 2883, 2148, 192, false],
		[1, 0, 5006, 1437, 184, false],
		[2, 0, 9365, 1238, 185, false],
		[2, 1, 9358, 1209, 181, false],
	]:
		var p := _probe(_act(c[0]), c[2], c[3])
		p.collision_layer_index = c[1]
		var r := PlayerSurface.runnable(p, c[4])
		p.free()
		if r != c[5]:
			return "%s: %s" % [str(c), str(r)]
	return true


# --- Suelo, techo y ponerse de pie -----------------------------------------------

func test_bajando_por_una_pared_no_atraviesa_el_suelo() -> Variant:
	var m := _map_of(func(x: int, y: int) -> bool: return y >= 320 or x >= 300)
	var p := H.make_player(m, ReplayInput.new().add(InputState.new(), 1))
	p.set_pixel_position(280, 315)
	p.grounded = true
	p.ground_angle = 0xC0
	p.gsp = -512
	PlayerGround.floor_under_wall(p)
	var r := [p.pixel_y(), p.ground_angle]
	p.free()
	if r != [300, 0]:
		return "%s, esperado [300, 0]" % str(r)
	return true


func test_techo_muy_hundido_no_mete_en_el_suelo() -> Variant:
	var m := _map_of(func(_x: int, y: int) -> bool: return y >= 320)
	var p := _probe(m, 100, 316)
	var fits := PlayerTerrain.push_down(p, 18)
	var r := [fits, p.pixel_y()]
	p.free()
	if r != [false, 319]:
		return "%s, esperado [false, 319]" % str(r)
	return true


func test_techo_plano_con_angulo_empinado_no_engancha() -> Variant:
	var m := H.flat_floor_map()
	var heights := []
	heights.resize(16)
	heights.fill(-16)
	m.fill_rect(0, 5, 128, 1, m.add_tile(H.make_tile(heights, 0xB0)))
	var p := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 6), 200 * 256, 33280, 0, -1024)
	for i in 6:
		p.step()
	var r := [p.grounded, p.ysp]
	p.free()
	if r != [false, 0]:
		return "%s, esperado [false, 0]" % str(r)
	return true


func test_techo_sin_sitio_es_pared() -> Variant:
	var m := _map_of(func(_x: int, y: int) -> bool: return y >= 320)
	var p := _probe(m, 100, 316)
	p.xsp = 512
	PlayerAir._push_out_of_ceiling(p, 18, 98 * 256)
	var r := [p.pixel_x(), p.xsp]
	p.free()
	if r != [98, 0]:
		return "%s, esperado [98, 0]" % str(r)
	return true


func test_sin_sitio_sigue_rodando_y_puede_salir() -> Variant:
	# Saliente que baja hasta y 302 a la derecha; rodando cabe, de pie no.
	var m := _map_of(func(x: int, y: int) -> bool: return y >= 320 or (x >= 108 and x < 160 and y < 302))
	var p := H.make_player(m, ReplayInput.new().add(InputState.make(true, false), 1))
	p.set_pixel_position(100, 306)
	p.grounded = true
	p.rolling = true
	p.width_radius = 7
	p.height_radius = 14
	if PlayerTerrain.can_stand(p):
		p.free()
		return "can_stand bajo el saliente"
	PlayerAir.reset_on_floor(p)
	if not p.rolling:
		p.free()
		return "se puso de pie al aterrizar"
	p.step()
	var r := [p.rolling, p.gsp < 0]
	p.free()
	if r != [true, true]:
		return "con izquierda: %s, esperado [true, true]" % str(r)
	return true


func test_punta_a_la_altura_del_centro_para() -> Variant:
	# Saliente entre y 296 y 304; el centro va en 301 y el sensor de pared en 309.
	var m := _map_of(func(x: int, y: int) -> bool: return y >= 320 or (x >= 220 and y >= 296 and y < 304))
	var p := H.make_player(m, H.hold(true, false, 60))
	p.set_pixel_position(160, 300)
	p.grounded = true
	p.gsp = 1024
	for i in 30:
		p.step()
	var x := p.pixel_x()
	p.free()
	if x > 220 - C.PUSH_SENSOR_DISTANCE:
		return "centro en x %d" % x
	return true


func test_red_de_seguridad() -> Variant:
	var m := _map_of(func(x: int, _y: int) -> bool: return x >= 200)
	var p := _probe(m, 210, 100)
	p.xsp = 512
	p.ysp = 64
	var acted := PlayerTerrain.keep_center_out(p, 190 * 256, 100 * 256)
	var r := [acted, p.pixel_x(), p.xsp, p.ysp]
	p.free()
	if r != [true, 199, 0, 64]:
		return "%s, esperado [true, 199, 0, 64]" % str(r)
	return true
