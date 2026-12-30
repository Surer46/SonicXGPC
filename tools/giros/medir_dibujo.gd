extends RefCounted
## A534: cuánto se aparta la colisión del dibujo en los 16 sitios anchos (★) de
## docs/giros-360.md, con una ventana de 128 px centrada en cada uno.
## - falta: píxeles de piezas con colisión que no son sólidos en ninguna capa.
## - borde: píxeles de la superficie de colisión.
## - suelto: los que no tienen un borde del dibujo (de las piezas con colisión o
##   de las que se ven delante) a 2 px o menos.
## - angulo: celdas de superficie cuyo ángulo se aparta más de 34° del contorno
##   de su propia colisión, sobre las celdas con ángulo (no las marcadas 255).

const Drawing = preload("dibujo.gd")

const SITES := {
	"final_fall/act1": [[9136, 624], [9296, 656]],
	"final_fall/act2": [[4080, 1392], [4336, 1392], [7536, 336], [8880, 1008]],
	"peak_panic/act1": [[4464, 1520], [4432, 1040], [7664, 1264], [12016, 720]],
	"peak_panic/act2": [[16272, 5904], [17712, 4560], [17776, 5200]],
	"wood_works/act1": [[5232, 784]],
	"wood_works/act2": [[6960, 1744], [9040, 432]],
}
const HALF := 64
const NEAR := 2
const ANGLE_LIMIT := 24
## Radio de la vecindad con la que se estima el contorno de una celda.
const CONTOUR_RADIUS := 12


static func run() -> void:
	for act: String in SITES:
		var parts := act.split("/")
		var drawing = Drawing.new("res://assets/%s/layout/%s.json" % [parts[0], parts[1]])
		var map := LevelCollisionMap.load_json("res://assets/%s/collision/%s.json" % [parts[0], parts[1]])
		for site: Array in SITES[act]:
			var rect := Rect2i(int(site[0]) - HALF, int(site[1]) - HALF, HALF * 2, HALF * 2)
			var images: Array[Image] = [drawing.compose(rect, true), drawing.compose(rect)]
			print("DIBUJO %s (%d,%d) falta %d" % [act, site[0], site[1],
					_missing(map, rect, images[0])])
			for layer in 2:
				var m := _measure(map, layer, rect, images)
				print("DIBUJO %s (%d,%d) capa %s borde %d suelto %d angulo %d/%d" % [
						act, site[0], site[1], "AB"[layer], m.edge, m.loose, m.bad, m.cells])


## Píxeles dibujados por piezas con colisión que no son sólidos en ninguna capa.
static func _missing(map: LevelCollisionMap, rect: Rect2i, drawn: Image) -> int:
	var count := 0
	for y in rect.size.y:
		for x in rect.size.x:
			var at := rect.position + Vector2i(x, y)
			if drawn.get_pixel(x, y).a > 0 and not solid(map, 0, at.x, at.y) \
					and not solid(map, 1, at.x, at.y):
				count += 1
	return count


static func _measure(map: LevelCollisionMap, layer: int, rect: Rect2i, images: Array[Image]) -> Dictionary:
	var out := {"edge": 0, "loose": 0, "bad": 0, "cells": 0}
	var cells := {}
	for y in range(rect.position.y + NEAR + 1, rect.end.y - NEAR - 1):
		for x in range(rect.position.x + NEAR + 1, rect.end.x - NEAR - 1):
			if not _is_surface(map, layer, x, y):
				continue
			out.edge += 1
			cells[Vector2i(x >> 4, y >> 4)] = true
			if not _drawn_edge(images, x - rect.position.x, y - rect.position.y):
				out.loose += 1
	for cell: Vector2i in cells:
		var tile := map.get_cell(layer, cell.x, cell.y)
		if tile.angle == TileCollision.FLAGGED_ANGLE:
			continue
		var normal := _normal(map, layer, cell * TileCollision.SIZE + Vector2i(8, 8))
		if normal == Vector2.ZERO:
			continue
		var contour := posmod(roundi(atan2(normal.x, -normal.y) / TAU * 256.0), 256)
		out.cells += 1
		if absi(((tile.angle - contour + 128) & 255) - 128) > ANGLE_LIMIT:
			out.bad += 1
	return out


static func solid(map: LevelCollisionMap, layer: int, x: int, y: int) -> bool:
	var t := map.get_cell_at(layer, x, y)
	if t == null:
		return false
	var h := t.heights[x & 15]
	return (h > 0 and (y & 15) >= 16 - h) or (h < 0 and (y & 15) < -h)


static func _is_surface(map: LevelCollisionMap, layer: int, x: int, y: int) -> bool:
	return solid(map, layer, x, y) and not (solid(map, layer, x + 1, y) and solid(map, layer, x - 1, y)
			and solid(map, layer, x, y + 1) and solid(map, layer, x, y - 1))


static func _drawn_edge(images: Array[Image], x: int, y: int) -> bool:
	for image: Image in images:
		var first := image.get_pixel(x, y).a > 0
		for dy in range(-NEAR, NEAR + 1):
			for dx in range(-NEAR, NEAR + 1):
				if (image.get_pixel(x + dx, y + dy).a > 0) != first:
					return true
	return false


## Suma de las direcciones de sólido a vacío alrededor del punto.
static func _normal(map: LevelCollisionMap, layer: int, middle: Vector2i) -> Vector2:
	var sum := Vector2.ZERO
	for y in range(middle.y - CONTOUR_RADIUS, middle.y + CONTOUR_RADIUS):
		for x in range(middle.x - CONTOUR_RADIUS, middle.x + CONTOUR_RADIUS):
			if not solid(map, layer, x, y):
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not solid(map, layer, x + d.x, y + d.y):
					sum += Vector2(d)
	# Dos caras opuestas (pared fina) se anulan: no hay contorno que comparar.
	return Vector2.ZERO if sum.length() < 4.0 else sum.normalized()
