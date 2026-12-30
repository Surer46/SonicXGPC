extends SceneTree
## Calcula las celdas de colisión de los tubos curvos de Wood Works 2 (A568):
## la máscara de cada tubo unida al terreno fijo del acto. Se ejecuta a mano,
## tras `--import`, cuando cambian las imágenes, las piezas o el mapa:
##   godot --headless --path port --script <ruta absoluta de este archivo>
## El juego solo lee el resultado (act_2/objects/curved_tube.gd).

const C := preload("res://engine/physics_constants.gd")
const TUBE_PATH := "res://levels/wood_works/act_2/objects/curved_tube.gd"
const LAYOUT := "res://assets/wood_works/layout/act2.json"
const COLLISION := "res://assets/wood_works/collision/act2.json"
const IMAGE := "res://assets/wood_works/images/%d.png"
const OUTPUT := "res://assets/wood_works/collision/curved_tube_act2.json"


func _initialize() -> void:
	var data := build()
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		push_error("build_curved_tube: no se pudo escribir %s" % OUTPUT)
		quit(1)
		return
	file.store_string(encode(data))
	file.close()
	print("build_curved_tube: %d celdas en %s" % [data["cells"].size(), OUTPUT])
	quit()


## {schema_version, source_hash, tiles: [{heights, widths, angle}],
## cells: [[capa, cx, cy, tile]]}. Los tiles repetidos se escriben una vez.
static func build() -> Dictionary:
	var pieces := _pieces()
	var map := LevelCollisionMap.load_json(COLLISION)
	var source := _source_hash(pieces)
	for piece: Dictionary in pieces:
		var drawn := LevelDataCache.get_mask_image(IMAGE % piece["image"])
		# El doble (solo capa A) ya suelta al jugador con su máscara entera.
		piece["lip"] = Rect2i() if piece["only_a"] else _lip_of(drawn)
		piece["mask"] = _without_cap(drawn, piece["lip"])
	var cells: Array = []
	_add_cells(cells, map, pieces, false,
		[LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B])
	_add_cells(cells, map, pieces, true, [LevelCollisionMap.Layer.A])
	var tiles: Array = []
	var index := {}
	for cell: Array in cells:
		var key := JSON.stringify(cell[3])
		if not index.has(key):
			index[key] = tiles.size()
			tiles.append(cell[3])
		cell[3] = index[key]
	return {"schema_version": load(TUBE_PATH).CELLS_SCHEMA, "source_hash": source,
		"tiles": tiles, "cells": cells}


## Un tile o una celda por línea, para que los cambios se lean en git.
static func encode(data: Dictionary) -> String:
	return "{\"schema_version\":%d,\n\"source_hash\":\"%s\",\n\"tiles\":%s,\n\"cells\":%s}\n" % [
		data["schema_version"], data["source_hash"], _lines(data["tiles"]),
		_lines(data["cells"])]


static func _lines(values: Array) -> String:
	var lines := PackedStringArray()
	for value: Variant in values:
		lines.append(JSON.stringify(value, "", false))
	return "[\n%s\n]" % ",\n".join(lines)


## Las piezas tal como las toma el objeto del juego.
static func _pieces() -> Array[Dictionary]:
	var layout: Dictionary = LevelDataCache.get_json(LAYOUT)
	var entries: Array = (layout["objects"] as Array).duplicate()
	var out: Array = load(TUBE_PATH).claim(entries, {})
	return out[0].pieces


## Huella de imágenes, piezas y mapa.
static func _source_hash(pieces: Array[Dictionary]) -> String:
	var parts := PackedStringArray()
	for piece: Dictionary in pieces:
		var origin: Vector2i = piece["origin"]
		parts.append("%d %d %d %s %s" % [piece["image"], origin.x, origin.y, piece["only_a"],
			FileAccess.get_md5(IMAGE % piece["image"])])
	# El JSON ya leído: la huella no depende de los saltos de línea del archivo.
	parts.append(JSON.stringify(LevelDataCache.get_json(COLLISION)).md5_text())
	return "\n".join(parts).md5_text()


## Boca del tubo: lo que queda a la derecha del punto más alto de la cara, desde
## él y hasta dos tiles más abajo (más que el alcance del agarre al suelo).
static func _lip_of(mask: Image) -> Rect2i:
	var used := mask.get_used_rect()
	var crest := used.end.x - 1
	while crest > used.position.x and mask.get_pixel(crest, used.position.y).a == 0.0:
		crest -= 1
	return Rect2i(crest + 1, used.position.y, used.end.x - crest - 1, 2 * C.TILE_SIZE)


## La tapa de la boca no es superficie: con ella los sensores doblan el borde y
## bajan por el corte recto. Sin ella el jugador sale al aire como en el original.
static func _without_cap(mask: Image, lip: Rect2i) -> Image:
	var trimmed := mask.duplicate() as Image
	if lip.has_area():
		trimmed.fill_rect(lip, Color(0, 0, 0, 0))
	return trimmed


## El recorte de la boca tampoco es una arista.
static func _in_lips(group: Array, at: Vector2i) -> bool:
	return group.any(func(piece: Dictionary) -> bool:
		return (piece["lip"] as Rect2i).has_point(at - (piece["origin"] as Vector2i)))


## Las piezas que se solapan forman una sola silueta.
static func _add_cells(out: Array, map: LevelCollisionMap, pieces: Array[Dictionary],
		only_a: bool, layers: Array) -> void:
	var group := pieces.filter(func(piece: Dictionary) -> bool: return piece["only_a"] == only_a)
	var done := {}
	for piece: Dictionary in group:
		var area := Rect2i(piece["origin"], (piece["mask"] as Image).get_size())
		for cx in range(area.position.x >> C.TILE_SHIFT, ((area.end.x - 1) >> C.TILE_SHIFT) + 1):
			for cy in range(area.position.y >> C.TILE_SHIFT, ((area.end.y - 1) >> C.TILE_SHIFT) + 1):
				var cell := Vector2i(cx, cy)
				if done.has(cell):
					continue
				done[cell] = true
				_add_cell(out, map, cell, group, layers)


## Las celdas llenas y las de una sola cara se dejan como están.
static func _add_cell(out: Array, map: LevelCollisionMap, cell: Vector2i, group: Array,
		layers: Array) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= map.width_cells or cell.y >= map.height_cells:
		return
	for layer: int in layers:
		var fixed := map.get_cell(layer, cell.x, cell.y)
		if fixed != null and (fixed.solidity == TileCollision.Solidity.TOP_ONLY \
				or fixed.heights.count(C.TILE_SIZE) == C.TILE_SIZE):
			continue
		var tile := _tile_at(map, cell * C.TILE_SIZE, group, layer)
		if tile == null:
			continue
		out.append([layer, cell.x, cell.y, {"heights": Array(tile.heights),
			"widths": Array(tile.widths), "angle": tile.angle}])


static func _tube_at(group: Array, x: int, y: int) -> bool:
	for piece: Dictionary in group:
		var local: Vector2i = Vector2i(x, y) - (piece["origin"] as Vector2i)
		var mask: Image = piece["mask"]
		if local.x >= 0 and local.y >= 0 and local.x < mask.get_width() \
				and local.y < mask.get_height() and mask.get_pixelv(local).a > 0.0:
			return true
	return false


## Tubo o terreno fijo de la capa.
static func _solid_at(map: LevelCollisionMap, group: Array, layer: int, x: int, y: int) -> bool:
	if _tube_at(group, x, y):
		return true
	var fixed := map.get_cell_at(layer, x, y)
	if fixed == null:
		return false
	var height := fixed.height_at(x & C.TILE_MASK)
	var row := y & C.TILE_MASK
	return row >= C.TILE_SIZE - height if height > 0 else row < -height


## Fuera de todas las imágenes: el corte recto de una imagen no es superficie.
static func _outside_images(group: Array, x: int, y: int) -> bool:
	for piece: Dictionary in group:
		if Rect2i(piece["origin"], (piece["mask"] as Image).get_size()).has_point(Vector2i(x, y)):
			return false
	return true


## Celda con la esquina en corner, o null si el tubo no la toca. Mismo formato y
## convenio de ángulo que tools/fusion/build_collision.py.
static func _tile_at(map: LevelCollisionMap, corner: Vector2i, group: Array,
		layer: int) -> TileCollision:
	var bits: Array[PackedByteArray] = []
	var used := false
	var tangent := Vector2i.ZERO
	for row in C.TILE_SIZE:
		var line := PackedByteArray()
		line.resize(C.TILE_SIZE)
		for col in C.TILE_SIZE:
			var at := corner + Vector2i(col, row)
			if _solid_at(map, group, layer, at.x, at.y):
				line[col] = 1
				used = used or _tube_at(group, at.x, at.y)
				tangent += _edge_tangent(map, group, layer, at)
		bits.append(line)
	if not used:
		return null
	var tile := TileCollision.new()
	var full := true
	for i in C.TILE_SIZE:
		var column := PackedByteArray()
		for row in C.TILE_SIZE:
			column.append(bits[row][i])
		tile.heights[i] = _signed_run(column)
		tile.widths[i] = _signed_run(bits[i])
		full = full and tile.heights[i] == C.TILE_SIZE
	tile.angle = TileCollision.FLAGGED_ANGLE
	if not full and tangent != Vector2i.ZERO:
		var turns := atan2(float(tangent.y), float(tangent.x)) / TAU
		var angle := posmod(roundi(turns * C.ANGLE_FULL_TURN), C.ANGLE_FULL_TURN)
		tile.angle = 0 if angle == TileCollision.FLAGGED_ANGLE else angle
	return tile


## Suma de las aristas expuestas de un píxel, con el sólido a la derecha del
## avance: sumadas en una celda dan la cuerda de su superficie.
static func _edge_tangent(map: LevelCollisionMap, group: Array, layer: int,
		at: Vector2i) -> Vector2i:
	var sum := Vector2i.ZERO
	for normal: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var next := at + normal
		if not _solid_at(map, group, layer, next.x, next.y) \
				and not _outside_images(group, next.x, next.y) and not _in_lips(group, next):
			sum += Vector2i(-normal.y, normal.x)
	return sum


## Tramo pegado a un borde de la línea: positivo desde el final (abajo o
## derecha), negativo desde el principio. Gana el más largo.
static func _signed_run(line: PackedByteArray) -> int:
	var head := 0
	while head < line.size() and line[head] == 1:
		head += 1
	var tail := 0
	while tail < line.size() and line[line.size() - 1 - tail] == 1:
		tail += 1
	return tail if tail >= head else -head
