extends RefCounted
## A524 (defecto del original que no se migra): en la esquina de arriba a la
## derecha del giro de (17738, 4534), la colisión es una escalera de bloques con
## ángulo de pared. Sonic no gira, sube en vertical hasta tocar el techo y se
## queda clavado. Se sustituye por el arco que se ve en el dibujo.

const MARK := "loop_interior"
## Centro del giro y radios del borde interior del dibujo y de la banda sólida.
const CENTER := Vector2(17737.5, 4533.5)
const INNER_RADIUS := 66.0
const OUTER_RADIUS := 74.0
## Celdas que cubren la esquina.
const CELLS := Rect2i(1108, 279, 6, 5)
const LAYER := LevelCollisionMap.Layer.B


## Corrige el mapa del acto, una sola vez: la caché lo comparte entre cargas y
## solo lo usa este acto.
static func apply(map: LevelCollisionMap) -> void:
	if map.has_meta(MARK):
		return
	map.set_meta(MARK, true)
	# Las máscaras se leen antes de cambiar ninguna celda.
	var changed := {}
	for cy in range(CELLS.position.y, CELLS.end.y):
		for cx in range(CELLS.position.x, CELLS.end.x):
			var mask := _rounded_mask(map, cx, cy)
			if not mask.is_empty():
				changed[Vector2i(cx, cy)] = mask
	for cell: Vector2i in changed:
		map.set_cell(LAYER, cell.x, cell.y, map.add_tile(_tile(cell, changed[cell])))


## Píxeles sólidos de la celda con la esquina redondeada, por filas. Vacía si
## la celda no cambia.
static func _rounded_mask(map: LevelCollisionMap, cx: int, cy: int) -> Array[bool]:
	var mask: Array[bool] = []
	var changed := false
	for y in TileCollision.SIZE:
		for x in TileCollision.SIZE:
			var px := cx * TileCollision.SIZE + x
			var py := cy * TileCollision.SIZE + y
			var before := _solid(map, px, py)
			var after := before
			if px >= CENTER.x and py < CENTER.y:
				var d := Vector2(px + 0.5, py + 0.5).distance_to(CENTER)
				if d < OUTER_RADIUS:
					after = d >= INNER_RADIUS
			changed = changed or after != before
			mask.append(after)
	if not changed:
		mask.clear()
	return mask


static func _solid(map: LevelCollisionMap, px: int, py: int) -> bool:
	var tile := map.get_cell_at(LAYER, px, py)
	if tile == null:
		return false
	var h := tile.heights[px % TileCollision.SIZE]
	var row := py % TileCollision.SIZE
	return (h > 0 and row >= TileCollision.SIZE - h) or (h < 0 and row < -h)


## Celda de la máscara, con el ángulo del arco en su centro: de pared (192)
## abajo a techo (128) arriba.
static func _tile(cell: Vector2i, mask: Array[bool]) -> TileCollision:
	var size := TileCollision.SIZE
	var tile := TileCollision.new()
	for i in size:
		# Columnas: positivo desde abajo. Filas: positivo desde la derecha.
		tile.heights[i] = _run(mask.slice(i, size * size, size))
		tile.widths[i] = _run(mask.slice(i * size, (i + 1) * size))
	var middle := Vector2(cell * size) + Vector2.ONE * (size / 2)
	var turn := clampf(atan2(maxf(CENTER.y - middle.y, 0.0), maxf(middle.x - CENTER.x, 0.0)) / (PI / 2.0), 0.0, 1.0)
	tile.angle = 192 - roundi(turn * 64.0)
	return tile


## Tramo sólido pegado a un borde de la línea: positivo si es el del final,
## negativo si es el del principio.
static func _run(line: Array[bool]) -> int:
	var head := line.find(false)
	if head < 0:
		return line.size()
	var tail := line.size() - 1 - line.rfind(false)
	return tail if tail >= head else -head
