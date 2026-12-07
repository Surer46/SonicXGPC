extends RefCounted
## A25: el césped que se ve coincide con la colisión. Se compone por CPU el
## decorado de LevelDecor en su orden de dibujo y, en cada columna, la primera
## fila donde la pieza visible es de césped o tierra debe estar a ±2 px de la
## primera fila sólida de la colisión.

const SESSION := preload("res://engine/replay/replay_session.tscn")
const ASSETS := "res://assets/final_fall/"
const TOLERANCE := 2
## Píxeles por encima de la colisión desde donde se empieza a mirar el dibujo:
## un césped dibujado más alto que la colisión también falla.
const ABOVE := 8
## Piezas de césped o tierra que hay en los tramos probados. Los arbustos y las
## flores no están.
const TERRAIN := [131, 289, 2374, 2473, 2475, 2480, 2489, 9854]


## Primera fila sólida de la capa A en la columna x, a partir de from_y (-1 si no
## hay en 128 px).
static func _floor(map: LevelCollisionMap, x: int, from_y: int) -> int:
	for y in range(from_y, from_y + 128):
		var tile := map.get_cell(LevelCollisionMap.Layer.A, x >> 4, y >> 4)
		if tile == null:
			continue
		var h := tile.height_at(x & 15)
		if (h > 0 and (y & 15) >= 16 - h) or (h < 0 and (y & 15) < -h):
			return y
	return -1


## Sprites del decorado en orden de dibujo (de atrás hacia delante), con su
## imagen para leer píxeles.
static func _pieces(decor: LevelDecor) -> Array:
	var layers := decor.layer_nodes.values()
	layers.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.z_index < b.z_index)
	var out := []
	for layer: Node2D in layers:
		for s: Sprite2D in layer.get_children():
			out.append({"rect": Rect2i(LevelDecor.sprite_rect(s)), "id": int(s.get_meta("image")), "sprite": s})
	return out


## Imagen de la pieza que se ve en (x, y), o -1 si no hay ninguna.
static func _visible(pieces: Array, images: Dictionary, x: int, y: int) -> int:
	for i in range(pieces.size() - 1, -1, -1):
		var rect: Rect2i = pieces[i].rect
		if not rect.has_point(Vector2i(x, y)):
			continue
		var id: int = pieces[i].id
		if not images.has(id):
			images[id] = (pieces[i].sprite as Sprite2D).texture.get_image()
		var image: Image = images[id]
		if image.get_pixel((x - rect.position.x) % image.get_width(), (y - rect.position.y) % image.get_height()).a > 0.5:
			return id
	return -1


## "" si en todas las columnas x0..x1 el suelo visible coincide con la colisión
## que empieza a partir de from_y.
static func _check(act: int, x0: int, x1: int, from_y: int) -> String:
	var map := LevelCollisionMap.load_json(ASSETS + "collision/act%d.json" % act)
	var decor := LevelDecor.new()
	if map == null or not decor.build(ASSETS + "layout/act%d.json" % act):
		decor.free()
		return "no cargó el Acto %d" % act
	var pieces := _pieces(decor)
	var images := {}
	var bad := 0
	var worst := ""
	var worst_diff := 0
	for x in range(x0, x1 + 1):
		var floor_y := _floor(map, x, from_y)
		var seen := -1
		if floor_y >= 0:
			for y in range(floor_y - ABOVE, floor_y + 64):
				if TERRAIN.has(_visible(pieces, images, x, y)):
					seen = y
					break
		var diff := 999 if floor_y < 0 or seen < 0 else absi(seen - floor_y)
		if diff > TOLERANCE:
			bad += 1
			if diff > worst_diff:
				worst_diff = diff
				worst = "x %d: colisión %d, césped visible %d (imagen encima %d)" % [
					x, floor_y, seen, _visible(pieces, images, x, floor_y)]
	decor.free()
	return "" if bad == 0 else "Acto %d, %d columnas fuera de ±%d px; peor %s" % [act, bad, TOLERANCE, worst]


# a) Valle de los arbustos del Acto 1.
func test_a_valle_de_los_arbustos() -> Variant:
	var error := _check(1, 900, 1000, 2000)
	return true if error == "" else error


# b) Borde junto a la columna, que ya coincidía.
func test_b_borde_junto_a_la_columna() -> Variant:
	var error := _check(1, 1180, 1198, 2000)
	return true if error == "" else error


# c) Suelo plano del Acto 2, con una flor delante del césped en el layout.
func test_c_suelo_plano_del_acto_2() -> Variant:
	var error := _check(2, 6079, 6150, 470)
	return true if error == "" else error


# d) El replay de ejemplo, con el decorado montado, acaba en su hash de siempre.
func test_d_el_hash_del_replay_no_cambia() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		return why
	var hash := 0
	for i in s.file.frames.size():
		s.level.tick()
		hash = ReplayFile.hash_step(hash, s.player)
	var got := [s.result, hash, s.file.final_hash]
	s.free()
	if got != ["REPLAY OK", 134400618, 134400618]:
		return "resultado, hash y hash del archivo: %s" % str(got)
	return true
