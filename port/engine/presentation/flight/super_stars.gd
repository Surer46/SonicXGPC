class_name SuperStars
extends Node2D
## Estrella de Super al estilo de Sonic 3 (A263): nace donde está Sonic, se
## queda atrás en el mundo y pasa por chica, mediana, grande, mediana y chica
## antes de desaparecer. Una sola viva y un solo nodo. Determinista por tick.
##
## SOLO DIBUJO: quien lo monta le da el centro y si está activo en cada tick.

const LARGE_TEXTURE_PATH := "res://assets/efectos/super_star_large.png"
const LARGE_HOTSPOT := Vector2i(23, 23)
const SMALL_FRAME := 0

## Medido en el vídeo de Sonic 3 A.I.R.: cada paso dura 2 ticks, el primero del
## ciclo no dibuja nada y la estrella se aleja 12 px por tick desde que nace.
const STAGE_TICKS := 2
const HIDDEN_TICKS := STAGE_TICKS
## Tamaño de cada paso: 0 chica, 1 mediana, 2 grande.
const STAGE_SIZES: Array[int] = [0, 1, 2, 1, 0]
const CYCLE_TICKS := HIDDEN_TICKS + STAGE_TICKS * 5
const DRIFT_PX_PER_TICK := 12.0

const Z_BEHIND := -1

var sprite: Sprite2D = null

## Una textura y un hotspot por tamaño.
var _textures: Array[Texture2D] = []
var _hotspots: Array[Vector2i] = []
var _ticks: int = 0
var _birth: Vector2 = Vector2.ZERO


## `scene_json_path` lo da quien monta la escena: este archivo no nombra zonas.
func setup(scene_json_path: String) -> bool:
	if sprite != null:
		return true
	var dir := SparkleTextures.star_direction()
	if dir == null or dir.textures.size() <= SMALL_FRAME:
		return false
	var medium := SparkleTextures.compose_star(scene_json_path)
	var large := load(LARGE_TEXTURE_PATH) as Texture2D
	if medium == null or large == null:
		return false

	_textures = [dir.textures[SMALL_FRAME], medium, large]
	_hotspots = [dir.hotspots[SMALL_FRAME], SparkleTextures.COMPOSED_HOTSPOT, LARGE_HOTSPOT]

	sprite = Sprite2D.new()
	sprite.name = "SuperSparkle"
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = Z_BEHIND
	sprite.visible = false
	add_child(sprite)
	return true


## Oculta la estrella; el siguiente tick activo empieza un ciclo nuevo.
func reset() -> void:
	_ticks = 0
	if sprite != null:
		sprite.visible = false


## Dibuja el tick actual y avanza al siguiente. `center` solo se usa al nacer.
func tick(center: Vector2, active: bool) -> void:
	if not active or sprite == null:
		reset()
		return

	var age := _ticks % CYCLE_TICKS
	_ticks += 1
	if age == 0:
		_birth = center
	if age < HIDDEN_TICKS:
		sprite.visible = false
		return

	var star_size := STAGE_SIZES[floori(float(age - HIDDEN_TICKS) / STAGE_TICKS)]
	sprite.visible = true
	sprite.texture = _textures[star_size]
	sprite.offset = Vector2(-_hotspots[star_size])
	sprite.position = (_birth - Vector2(DRIFT_PX_PER_TICK * age, 0.0)).round()


func visible_count() -> int:
	return 1 if sprite != null and sprite.visible else 0
