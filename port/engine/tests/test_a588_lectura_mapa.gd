extends RefCounted
## A588: Leer más rápido el mapa de colisión.
## Comprueba:
## a) En los 6 actos, LevelCollisionMap.load_json() devuelve un mapa idéntico
##    al que construía el bucle anterior (paleta entera, capas A y B,
##    cambiadores y tamaños).
## b) Los datos inválidos (fila corta, índice fuera de rango, índice menor que
##    EMPTY, tile con 15 alturas o anchos, tile fuera de rango) siguen fallando
##    con exactamente el mismo mensaje y load_json() devuelve null.

const ACTS := [
	"res://assets/final_fall/collision/act1.json",
	"res://assets/final_fall/collision/act2.json",
	"res://assets/peak_panic/collision/act1.json",
	"res://assets/peak_panic/collision/act2.json",
	"res://assets/wood_works/collision/act1.json",
	"res://assets/wood_works/collision/act2.json",
]


func _load_old_reference(data: Dictionary) -> LevelCollisionMap:
	var m := LevelCollisionMap.new()
	m.width_cells = int(data["width_cells"])
	m.height_cells = int(data["height_cells"])
	m.width_px = int(data["width_px"])
	m.height_px = int(data["height_px"])

	var tile_list: Array = data["tiles"]
	for i in tile_list.size():
		var e: Dictionary = tile_list[i]
		var t := TileCollision.new()
		var hs: Array = e["heights"]
		var ws: Array = e["widths"]
		for k in TileCollision.SIZE:
			t.heights[k] = int(hs[k])
			t.widths[k] = int(ws[k])
		t.angle = int(e["angle"])
		var sol: String = e.get("solidity", "full")
		if sol == "full":
			t.solidity = TileCollision.Solidity.FULL
		else:
			t.solidity = TileCollision.Solidity.TOP_ONLY
		t.widths_exact = bool(e.get("widths_exact", true))
		m.tiles.append(t)

	var layers: Dictionary = data["layers"]
	m.cells_a.resize(m.width_cells * m.height_cells)
	m.cells_b.resize(m.width_cells * m.height_cells)
	for layer_name in ["A", "B"]:
		var rows: Array = layers[layer_name]
		var dst := m.cells_a if layer_name == "A" else m.cells_b
		for cy in m.height_cells:
			var row: Array = rows[cy]
			var base := cy * m.width_cells
			for cx in m.width_cells:
				dst[base + cx] = int(row[cx])
		if layer_name == "A":
			m.cells_a = dst
		else:
			m.cells_b = dst

	var sw_list: Array = data["layer_switchers"]
	for i in sw_list.size():
		var e: Dictionary = sw_list[i]
		var kind: String = e.get("kind", "")
		var r := Rect2i(int(e.get("x", 0)), int(e.get("y", 0)), int(e.get("width", 0)), int(e.get("height", 0)))
		m.add_switcher(LevelCollisionMap.SWITCHER_KIND_NAMES[kind], r)

	return m


func test_a_seis_actos_identicos_al_bucle_viejo() -> Variant:
	for path in ACTS:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			return "no se pudo abrir %s" % path
		var data: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(data) != TYPE_DICTIONARY:
			return "JSON inválido en %s" % path

		var ref := _load_old_reference(data)
		var got := LevelCollisionMap.load_json(path)
		if got == null:
			return "load_json devolvió null para %s" % path

		if got.width_cells != ref.width_cells or got.height_cells != ref.height_cells \
				or got.width_px != ref.width_px or got.height_px != ref.height_px:
			return "tamaño distinto en %s" % path

		if got.tiles.size() != ref.tiles.size():
			return "cantidad de tiles distinta en %s: %d vs %d" % [path, got.tiles.size(), ref.tiles.size()]
		for i in ref.tiles.size():
			var rt := ref.tiles[i]
			var gt := got.tiles[i]
			if gt.heights != rt.heights or gt.widths != rt.widths \
					or gt.angle != rt.angle or gt.solidity != rt.solidity \
					or gt.widths_exact != rt.widths_exact:
				return "tile %d distinto en %s" % [i, path]

		if got.cells_a != ref.cells_a:
			return "cells_a distinta en %s" % path
		if got.cells_b != ref.cells_b:
			return "cells_b distinta en %s" % path

		if got.switcher_rects != ref.switcher_rects or got.switcher_kinds != ref.switcher_kinds:
			return "cambiadores distintos en %s" % path
	return true


func _make_base_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.new()
	m.width_cells = 2
	m.height_cells = 2
	m.width_px = 32
	m.height_px = 32
	m.tiles.append(TileCollision.make_full())
	return m


func test_b_validacion_y_mensajes_exactos() -> Variant:
	# Fila corta.
	var m1 := _make_base_map()
	var err1 := m1._load_layers({"A": [[0], [-1, -1]], "B": [[-1, -1], [-1, -1]]})
	var exp1 := "capa A, fila 0: se esperan 2 columnas"
	if err1 != exp1:
		return "fila corta: '%s' (esperado '%s')" % [err1, exp1]

	# Índice fuera de rango (>= paleta).
	var m2 := _make_base_map()
	var err2 := m2._load_layers({"A": [[-1, 1], [-1, -1]], "B": [[-1, -1], [-1, -1]]})
	var exp2 := "capa A, celda (1, 0): índice 1 fuera de la paleta (1)"
	if err2 != exp2:
		return "índice alto: '%s' (esperado '%s')" % [err2, exp2]

	# Índice menor que EMPTY (< -1).
	var m3 := _make_base_map()
	var err3 := m3._load_layers({"A": [[-1, -1], [-1, -1]], "B": [[-1, -1], [-2, -1]]})
	var exp3 := "capa B, celda (0, 1): índice -2 fuera de la paleta (1)"
	if err3 != exp3:
		return "índice bajo: '%s' (esperado '%s')" % [err3, exp3]

	# Tile con 15 alturas.
	var hs15 := []
	hs15.resize(15)
	hs15.fill(16)
	var ws16 := []
	ws16.resize(16)
	ws16.fill(16)
	var m4 := LevelCollisionMap.new()
	var err4 := m4._load_tiles([{"heights": hs15, "widths": ws16, "angle": 0}])
	var exp4 := "tile 0: heights/widths no tienen 16 valores"
	if err4 != exp4:
		return "15 alturas: '%s' (esperado '%s')" % [err4, exp4]

	# Tile fuera de rango (altura 17).
	var hs_bad := ws16.duplicate()
	hs_bad[5] = 17
	var m5 := LevelCollisionMap.new()
	var err5 := m5._load_tiles([{"heights": hs_bad, "widths": ws16, "angle": 0}])
	var exp5 := "tile 0 fuera de rango"
	if err5 != exp5:
		return "altura 17: '%s' (esperado '%s')" % [err5, exp5]

	# Tile con índice fuera de rango vía load_json debe devolver null.
	var tmp_path := "user://test_a588_bad_map.json"
	var bad_data := {
		"schema_version": 1,
		"tile_size": 16,
		"width_px": 32,
		"height_px": 16,
		"width_cells": 2,
		"height_cells": 1,
		"tiles": [{"heights": ws16, "widths": ws16, "angle": 0}],
		"layers": {"A": [[0, 2]], "B": [[-1, -1]]},
		"layer_switchers": [],
	}
	var wf := FileAccess.open(tmp_path, FileAccess.WRITE)
	if wf == null:
		return "no se pudo crear archivo temporal en user://"
	wf.store_string(JSON.stringify(bad_data))
	wf.close()
	var loaded := LevelCollisionMap.load_json(tmp_path)
	DirAccess.remove_absolute(tmp_path)
	if loaded != null:
		return "load_json debía devolver null para índice fuera de rango"

	return true
