extends RefCounted
## Bloque A3: celdas con signo, plataformas top_only, ángulos (solo 255 es
## marca), carga del JSON real de Final Fall y cambiadores de capa.
## Valores esperados calculados a mano (entrega A3).

const H := preload("res://engine/tests/helpers.gd")
const ACT1 := "res://assets/final_fall/collision/act1.json"
const ACT2 := "res://assets/final_fall/collision/act2.json"

static var _act1: LevelCollisionMap = null
static var _act2: LevelCollisionMap = null


func _fail(p: Player, msg: String) -> String:
	p.free()
	return msg


static func act1() -> LevelCollisionMap:
	if _act1 == null:
		_act1 = LevelCollisionMap.load_json(ACT1)
	return _act1


static func act2() -> LevelCollisionMap:
	if _act2 == null:
		_act2 = LevelCollisionMap.load_json(ACT2)
	return _act2


# --- Celdas con signo -----------------------------------------------------------

func test_altura_negativa_la_lee_el_sensor_de_techo() -> Variant:
	# Celda (10, 5): alturas -8 (sólido colgante en y 80..87).
	# Sensor de techo en (168, 100): along = 100 ^ 15 = 107 -> fila 6 vacía ->
	# FindFloor2 en 107 - 16 = 91 (fila 5, c = 11): h = -(-8) = 8 ->
	# 15 - (8 + 11) = -4; + 16 = 12 = 100 - 88 (píxeles libres entre ambos).
	var m := LevelCollisionMap.create(32, 16)
	var t := TileCollision.new()
	for i in 16:
		t.heights[i] = -8
		t.widths[i] = 16 if i < 8 else 0
	t.angle = 0x80
	m.set_cell(LevelCollisionMap.Layer.A, 10, 5, m.add_tile(t))
	var p := H.make_player(m, ReplayInput.new())
	var d := PlayerTerrain.sense_ceiling(p, 168,100, 0, false)
	var a := p._angle_slots[0]
	p.free()
	if [d, a] != [12, 0x80]:
		return "techo: %s, esperado [12, 128]" % str([d, a])
	return true


func test_ancho_negativo_lo_lee_el_sensor_de_pared_izquierda() -> Variant:
	# Celda (10, 5): anchos -6 (sólido pegado a la izquierda, x 160..165).
	# Sensor de pared izquierda en (180, 88): along = 180 ^ 15 = 187 -> celda
	# cx 11 vacía -> FindWall2 en 187 - 16 = 171 (cx 10, c = 11): w = 6 ->
	# 15 - (6 + 11) = -2; + 16 = 14 = 180 - 166.
	var m := LevelCollisionMap.create(32, 16)
	var t := TileCollision.new()
	for i in 16:
		t.heights[i] = 16 if i < 6 else 0
		t.widths[i] = -6
	t.angle = 0x40
	m.set_cell(LevelCollisionMap.Layer.A, 10, 5, m.add_tile(t))
	var p := H.make_player(m, ReplayInput.new())
	var d := PlayerTerrain.sense_left_wall(p, 180,88, 0, false)
	p.free()
	if d != 14:
		return "pared izquierda: %d, esperado 14" % d
	return true


# --- top_only -------------------------------------------------------------------

## flat_floor_map + plataforma top_only (make_flat(16)) en la fila 6
## (y 96..111), cx 10..13 (x 160..223).
static func _platform_map() -> LevelCollisionMap:
	var m := H.flat_floor_map()
	var t := TileCollision.make_flat(16)
	t.solidity = TileCollision.Solidity.TOP_ONLY
	m.fill_rect(10, 6, 4, 1, m.add_tile(t))
	return m


func test_top_only_se_para_encima() -> Variant:
	# Pies en y + 19 = 95 = último píxel libre sobre la plataforma: d = 0.
	var p := H.make_player(_platform_map(), ReplayInput.new().add(InputState.new(), 10))
	p.set_pixel_position(192, 76)
	for f in 10:
		p.step()
		if not p.grounded or p.pixel_y() != 76:
			return _fail(p, "frame %d: %s" % [f + 1, str([p.grounded, p.pixel_y()])])
	p.free()
	return true


func test_top_only_se_atraviesa_desde_abajo() -> Variant:
	# Salto sostenido desde el suelo en x = 192: y_n = 37120 + 28n(n-1) - 1720(n-1)
	# (test_salto_en_plano_completo). Al subir, el techo (lrb) no ve la
	# plataforma. Bajando, el sensor de suelo (y + 14) la ve: d = 95 - (py + 14).
	#   n = 49: y = 37120 + 65856 - 82560 = 20416 (py 79, d = 2): en el aire.
	#   n = 50: y = 37120 + 68600 - 84280 = 21440 (py 83, d = -2; ysp 1080,
	#     límite -(4 + 8) = -12): aterriza: y = 21440 - 512 - 1280 = 19648 (py 76).
	var p := H.make_player(_platform_map(), H.jump_input(70, 70))
	p.set_pixel_position(192, 140)
	var top := 99999
	for f in range(1, 50):
		p.step()
		top = mini(top, p.y_sub)
		if p.grounded:
			return _fail(p, "frame %d: aterrizó antes" % f)
	if p.y_sub != 20416 or top != 11560:
		return _fail(p, "frame 49: y %d (cima %d), esperado 20416 (cima 11560)" % [p.y_sub, top])
	p.step()
	var r := [p.grounded, p.y_sub, p.pixel_y(), p.ground_angle, p.height_radius]
	p.free()
	if r != [true, 19648, 76, 0, 19]:
		return "frame 50: %s, esperado [true, 19648, 76, 0, 19]" % str(r)
	return true


func test_top_only_se_atraviesa_de_lado() -> Variant:
	# Bloque top_only de 2 filas (8..9, y 128..159), cx 20..23 (x 320..383).
	# Los sensores de empuje (lrb) no lo ven y los de suelo quedan a -32
	# (< -14: se ignoran). Caminando a 1536 (vmax): x = 290 + 6 * 20 = 410.
	var m := H.flat_floor_map()
	var t := TileCollision.make_full()
	t.solidity = TileCollision.Solidity.TOP_ONLY
	m.fill_rect(20, 8, 4, 2, m.add_tile(t))
	var p := H.make_player(m, H.hold(true, false, 20))
	p.set_pixel_position(290, 140)
	p.gsp = 1536
	for f in 20:
		p.step()
		if p.pixel_y() != 140 or not p.grounded or p.ground_angle != 0:
			return _fail(p, "frame %d: %s" % [f + 1, str([p.pixel_x(), p.pixel_y(), p.grounded, p.ground_angle])])
	var r := [p.pixel_x(), p.gsp, p.pushing]
	p.free()
	if r != [410, 1536, false]:
		return "final: %s, esperado [410, 1536, false]" % str(r)
	return true


# --- Ángulos: solo 255 es marca ----------------------------------------------------

func test_angulo_impar_es_normal() -> Variant:
	# Suelo plano con ángulo 3: |3 - 0| < 0x20 y no es 255 -> ground_angle = 3.
	var m := LevelCollisionMap.create(32, 16)
	var t := TileCollision.make_flat(16)
	t.angle = 3
	m.fill_rect(0, 10, 32, 6, m.add_tile(t))
	var p := H.make_player(m, ReplayInput.new().add(InputState.new(), 1))
	p.step()
	var r := [p.ground_angle, PlayerTerrain.check_floor(p).z]
	p.free()
	if r != [3, 3]:
		return "ángulo 3: %s, esperado [3, 3]" % str(r)
	return true


func test_angulo_255_es_marca() -> Variant:
	# make_full (255): el ángulo actual 3 se redondea al cuadrante:
	# (3 + 0x20) & 0xC0 = 0. _check_floor devuelve 0 (cuadrante de suelo).
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new().add(InputState.new(), 1))
	p.ground_angle = 3
	p.step()
	var r := [p.ground_angle, PlayerTerrain.check_floor(p).z]
	p.free()
	if r != [0, 0]:
		return "ángulo 255: %s, esperado [0, 0]" % str(r)
	return true


# --- JSON real ------------------------------------------------------------------

static func _kinds(m: LevelCollisionMap) -> Array:
	var k := [0, 0, 0]
	for v in m.switcher_kinds:
		k[v] += 1
	return k


static func _tile_data(t: TileCollision) -> Array:
	if t == null:
		return []
	return [Array(t.heights), Array(t.widths), t.angle, t.solidity]


func test_json_acto1() -> Variant:
	var m := act1()
	if m == null:
		return "act1.json no cargó"
	var r := [m.width_px, m.height_px, m.width_cells, m.height_cells, m.tiles.size(), _kinds(m)]
	if r != [12000, 4000, 750, 250, 1745, [14, 16, 3]]:
		return "act1: %s" % str(r)
	var A := LevelCollisionMap.Layer.A
	var B := LevelCollisionMap.Layer.B
	# (567, 39) capa A: ángulo impar 3 (normal desde A3), ancho negativo -13.
	var c1 := _tile_data(m.get_cell(A, 567, 39))
	var e1 := [[7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 6, 6, 6],
		[0, 0, 0, 0, 0, 0, 0, 0, 0, -13, 16, 16, 16, 16, 16, 16], 3, TileCollision.Solidity.FULL]
	if c1 != e1:
		return "act1 A (567, 39): %s" % str(c1)
	# (568, 39): distinta en cada capa.
	var c2a := _tile_data(m.get_cell(A, 568, 39))
	var c2b := _tile_data(m.get_cell(B, 568, 39))
	if c2a.is_empty() or c2b.is_empty():
		return "act1 (568, 39) vacía"
	if [c2a[0], c2a[2]] != [[5, 4, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 7, 7, 7], 251]:
		return "act1 A (568, 39): %s" % str([c2a[0], c2a[2]])
	if [c2b[0], c2b[2]] != [[5, 4, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 10, 12, 13], 202]:
		return "act1 B (568, 39): %s" % str([c2b[0], c2b[2]])
	# (250, 150): llena (marca 255) en las dos capas; (0, 0): vacía.
	var full := [[16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16],
		[16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16], 255, TileCollision.Solidity.FULL]
	if _tile_data(m.get_cell(A, 250, 150)) != full or _tile_data(m.get_cell(B, 250, 150)) != full:
		return "act1 (250, 150) no es llena"
	if m.get_cell(A, 0, 0) != null or m.get_cell(B, 0, 0) != null:
		return "act1 (0, 0) no está vacía"
	return true


func test_json_acto2() -> Variant:
	var m := act2()
	if m == null:
		return "act2.json no cargó"
	# 15000 px = 937.5 celdas -> 938.
	var r := [m.width_px, m.height_px, m.width_cells, m.height_cells, m.tiles.size(), _kinds(m)]
	if r != [15000, 2000, 938, 125, 1656, [6, 10, 2]]:
		return "act2: %s" % str(r)
	return true


## JSON mínimo válido (2x1 celdas, una celda llena); mutate lo rompe.
static func _write_json(path: String, mutate: Callable) -> void:
	var row16 := []
	row16.resize(16)
	row16.fill(16)
	var d := {
		"schema_version": 1, "tile_size": 16, "width_px": 32, "height_px": 16,
		"width_cells": 2, "height_cells": 1, "empty_index": -1, "flagged_angle": 255,
		"tiles": [{"heights": row16, "widths": row16, "angle": 255, "solidity": "full"}],
		"layers": {"A": [[0, -1]], "B": [[-1, 0]]},
		"layer_switchers": [{"kind": "toggle", "x": 0, "y": 0, "width": 16, "height": 16}],
	}
	mutate.call(d)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func test_json_roto_devuelve_null() -> Variant:
	var path := "user://a3_json_prueba.json"
	var out := []
	# Válido: carga.
	_write_json(path, func(_d): pass)
	var ok := LevelCollisionMap.load_json(path)
	out.append(ok != null and ok.switcher_count() == 1 and ok.get_cell(LevelCollisionMap.Layer.B, 1, 0) != null)
	# schema_version 2.
	_write_json(path, func(d): d["schema_version"] = 2)
	out.append(LevelCollisionMap.load_json(path) == null)
	# Índice 1 con paleta de 1 celda.
	_write_json(path, func(d): d["layers"]["A"] = [[0, 1]])
	out.append(LevelCollisionMap.load_json(path) == null)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if out != [true, true, true]:
		return "válido/schema 2/índice fuera: %s, esperado [true, true, true]" % str(out)
	return true


# --- Cambiadores de capa ------------------------------------------------------------

static func _switch_map(kind: LevelCollisionMap.SwitcherKind) -> LevelCollisionMap:
	# Suelo en las dos capas; cambiador en x 100..115, y 100..179.
	var m := H.flat_floor_map()
	m.add_switcher(kind, Rect2i(100, 100, 16, 80))
	return m


func test_cambiador_to_a_y_to_b() -> Variant:
	var A := LevelCollisionMap.Layer.A
	var B := LevelCollisionMap.Layer.B
	var out := []
	# to_b: fuera no cambia; dentro fija B (y la mantiene mientras esté dentro).
	var p := H.make_player(_switch_map(LevelCollisionMap.SwitcherKind.TO_B), ReplayInput.new().add(InputState.new(), 4))
	p.set_pixel_position(99, 140)
	p.step()
	out.append(p.collision_layer_index)
	p.set_pixel_position(100, 140)
	p.step()
	out.append(p.collision_layer_index)
	p.collision_layer_index = A
	p.step()
	out.append(p.collision_layer_index)
	p.free()
	# to_a: desde B, el borde derecho (115) está dentro y 116 fuera.
	p = H.make_player(_switch_map(LevelCollisionMap.SwitcherKind.TO_A), ReplayInput.new().add(InputState.new(), 2))
	p.collision_layer_index = B
	p.set_pixel_position(116, 140)
	p.step()
	out.append(p.collision_layer_index)
	p.set_pixel_position(115, 140)
	p.step()
	out.append(p.collision_layer_index)
	p.free()
	if out != [A, B, B, B, A]:
		return "to_b/to_a: %s, esperado [0, 1, 1, 1, 0]" % str(out)
	return true


func test_cambiador_toggle_solo_al_entrar() -> Variant:
	var p := H.make_player(_switch_map(LevelCollisionMap.SwitcherKind.TOGGLE), ReplayInput.new().add(InputState.new(), 6))
	var out := []
	# Entra: A -> B. Sigue dentro 2 frames: no vuelve a cambiar.
	p.set_pixel_position(108, 140)
	for i in 3:
		p.step()
		out.append(p.collision_layer_index)
	# Sale: sigue en B. Vuelve a entrar: B -> A.
	p.set_pixel_position(130, 140)
	p.step()
	out.append(p.collision_layer_index)
	p.set_pixel_position(108, 140)
	p.step()
	out.append(p.collision_layer_index)
	p.step()
	out.append(p.collision_layer_index)
	p.free()
	if out != [1, 1, 1, 1, 0, 0]:
		return "toggle: %s, esperado [1, 1, 1, 1, 0, 0]" % str(out)
	return true
