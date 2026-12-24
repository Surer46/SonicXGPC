class_name SparkleTextures
extends RefCounted
## Texturas de estrella que comparten HyperStars y SuperStars: la animación
## «starl 4» y la estrella de 29x29 compuesta con el destello de la Master
## Emerald.

const STAR_HANDLE := 903
const STAR_ANIM_ID := 0
const STAR_DIRECTION := 0

## Objeto 811 (destello de la Master Emerald): la estrella compuesta lleva su
## diagonal y, encima, su cruz.
const DIAGONAL_IMAGE := 3198
const CROSS_IMAGE := 3190
const COMPOSED_SIZE := Vector2i(29, 29)
const COMPOSED_HOTSPOT := Vector2i(14, 14)
const DIAGONAL_POS := Vector2i(3, 4)
const CROSS_POS := Vector2i.ZERO


## Imágenes y hotspots de «starl 4»; null si no se pueden cargar.
static func star_direction() -> PlayerAnimationData.Direction:
	var anim_data := PlayerAnimationData.for_object(STAR_HANDLE)
	if anim_data == null:
		return null
	return anim_data.get_direction(STAR_ANIM_ID, STAR_DIRECTION)


## `scene_json_path` lo da quien monta la escena: este archivo no nombra zonas.
static func compose_star(scene_json_path: String) -> Texture2D:
	if scene_json_path.is_empty():
		return null
	var assets := FlightSceneAssets.load_from_json(scene_json_path)
	if not assets.is_valid():
		return null
	var diagonal := assets.load_image_texture(DIAGONAL_IMAGE)
	var cross := assets.load_image_texture(CROSS_IMAGE)
	if diagonal == null or cross == null:
		return null
	var out := Image.create(COMPOSED_SIZE.x, COMPOSED_SIZE.y, false, Image.FORMAT_RGBA8)
	out.fill(Color(1.0, 1.0, 1.0, 0.0))
	_stamp_white(out, diagonal.get_image(), DIAGONAL_POS)
	_stamp_white(out, cross.get_image(), CROSS_POS)
	return ImageTexture.create_from_image(out)


## Superpone `source` en blanco, con su canal más brillante como alfa: así los
## bordes azul oscuro (pensados para otra tinta) se difuminan sin contorno.
static func _stamp_white(target: Image, source: Image, at: Vector2i) -> void:
	for y in source.get_height():
		for x in source.get_width():
			var c := source.get_pixel(x, y)
			var alpha := c.a * maxf(c.r, maxf(c.g, c.b))
			var p := at + Vector2i(x, y)
			var below := target.get_pixelv(p).a
			target.set_pixelv(p, Color(1.0, 1.0, 1.0, alpha + below * (1.0 - alpha)))
