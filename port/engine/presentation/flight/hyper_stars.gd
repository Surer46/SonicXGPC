class_name HyperStars
extends Node2D
## Destellos de Hyper al estilo S3K (A127): 3 estrellas blancas que nacen junto
## al cuerpo, se alejan en línea recta mientras crecen (pequeña, mediana,
## grande) y desaparecen al llegar al tamaño máximo. Cada nacimiento sale en
## una dirección distinta. Determinista por tick, sin azar.
##
## SOLO DIBUJO: quien lo monta le da el centro y si está activo en cada tick.

const STAR_HANDLE := 903
const STAR_ANIM_ID := 0
const STAR_DIRECTION := 0
const SMALL_FRAME := 2
const MEDIUM_FRAME := 0

## Objeto 811 (destello de la Master Emerald): la estrella grande se compone con
## su diagonal y, encima, su cruz.
const LARGE_DIAGONAL_IMAGE := 3198
const LARGE_CROSS_IMAGE := 3190
const LARGE_SIZE := Vector2i(29, 29)
const LARGE_HOTSPOT := Vector2i(14, 14)
const LARGE_DIAGONAL_POS := Vector2i(3, 4)
const LARGE_CROSS_POS := Vector2i.ZERO

const STAR_COUNT := 3
## 2 ticks por etapa, como en S3K, pedido por Zuy.
const STAGE_TICKS := 2
const STAGE_COUNT := 3
const LIFE_TICKS := STAGE_TICKS * STAGE_COUNT
const BIRTH_DISTANCE_PX := 14.0
const DEATH_DISTANCE_PX := 36.0
## Giro entre nacimientos, en 1/256 de vuelta, antihorario en pantalla.
const BIRTH_TURN_STEP := 56
const TURN_UNITS := 256

const Z_BEHIND := -1
const Z_FRONT := 1

var hyper_sprites: Array[Sprite2D] = []

## Una textura y un hotspot por etapa.
var _textures: Array[Texture2D] = []
var _hotspots: Array[Vector2i] = []
var _ticks: int = 0


## `scene_json_path` lo da quien monta la escena: este archivo no nombra zonas.
func setup(scene_json_path: String) -> bool:
	if not hyper_sprites.is_empty():
		return true
	if scene_json_path.is_empty():
		return false

	var anim_data := PlayerAnimationData.for_object(STAR_HANDLE)
	if anim_data == null:
		return false
	var dir := anim_data.get_direction(STAR_ANIM_ID, STAR_DIRECTION)
	if dir == null or dir.textures.size() <= maxi(SMALL_FRAME, MEDIUM_FRAME):
		return false
	var large := _compose_large_texture(scene_json_path)
	if large == null:
		return false

	_textures = [dir.textures[SMALL_FRAME], dir.textures[MEDIUM_FRAME], large]
	_hotspots = [dir.hotspots[SMALL_FRAME], dir.hotspots[MEDIUM_FRAME], LARGE_HOTSPOT]

	for i in STAR_COUNT:
		var sp := Sprite2D.new()
		sp.name = "HyperSparkle%d" % i
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.visible = false
		add_child(sp)
		hyper_sprites.append(sp)
	return true


func reset() -> void:
	_ticks = 0
	_hide()


## Dibuja el tick actual alrededor de `center` y avanza al siguiente. Inactivo
## solo oculta las estrellas.
func tick(center: Vector2, active: bool) -> void:
	if not active or hyper_sprites.is_empty():
		_hide()
		return

	for i in STAR_COUNT:
		# Las estrellas van desfasadas una etapa: siempre hay una de cada tamaño.
		var phase := _ticks + i * STAGE_TICKS
		var age := phase % LIFE_TICKS
		var stage := floori(float(age) / STAGE_TICKS)
		var birth := floori(float(phase) / LIFE_TICKS) * STAR_COUNT - i
		var turn := posmod(birth * BIRTH_TURN_STEP, TURN_UNITS)
		# Ángulo negativo: en pantalla (Y hacia abajo) es antihorario.
		var direction := Vector2.from_angle(-TAU * float(turn) / TURN_UNITS)
		var distance := lerpf(BIRTH_DISTANCE_PX, DEATH_DISTANCE_PX, float(age) / (LIFE_TICKS - 1))
		var going_up := turn > 0 and turn * 2 < TURN_UNITS

		var sp := hyper_sprites[i]
		sp.visible = true
		sp.texture = _textures[stage]
		sp.offset = Vector2(-_hotspots[stage])
		sp.position = (center + direction * distance).round()
		sp.z_index = Z_BEHIND if going_up else Z_FRONT
	_ticks += 1


func visible_count() -> int:
	var n := 0
	for sp in hyper_sprites:
		if sp.visible:
			n += 1
	return n


func _hide() -> void:
	for sp in hyper_sprites:
		sp.visible = false


static func _compose_large_texture(scene_json_path: String) -> Texture2D:
	var assets := FlightSceneAssets.load_from_json(scene_json_path)
	if not assets.is_valid():
		return null
	var diagonal := assets.load_image_texture(LARGE_DIAGONAL_IMAGE)
	var cross := assets.load_image_texture(LARGE_CROSS_IMAGE)
	if diagonal == null or cross == null:
		return null
	var out := Image.create(LARGE_SIZE.x, LARGE_SIZE.y, false, Image.FORMAT_RGBA8)
	out.fill(Color(1.0, 1.0, 1.0, 0.0))
	_stamp_white(out, diagonal.get_image(), LARGE_DIAGONAL_POS)
	_stamp_white(out, cross.get_image(), LARGE_CROSS_POS)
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
