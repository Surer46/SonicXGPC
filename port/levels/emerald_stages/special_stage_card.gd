class_name SpecialStageCard
extends Node2D
## Presentación de la fase especial, la de la demo de 2007 (su frame 8): la
## franja roja entra rápido desde la izquierda, deriva y sale por la derecha;
## «SPECIAL STAGE» baja a la vez con las mismas velocidades. Solo dibujo.
##
## Medidas en la pantalla de 320 x 240 de la demo; se centran en la vista.

const DIR := "res://assets/special_stages/demo_card/"
const VIEW := Vector2(320.0, 240.0)
const RIBBON_FRAMES := 8

## Recorrido de «sstitle»: 204 px a 12,5 px/tick, 53 px a 0,625 y sale a 12,5.
const FAST_STEP := 12.5
const DRIFT_STEP := 0.625
## Posiciones al acabar la entrada (la del título es su esquina).
const RIBBON_REST := Vector2(17.0, 0.0)
const TITLE_REST := Vector2(96.0, 61.0)
## El título cae en la dirección 25 de Fusion (281,25 grados).
const TITLE_DIRECTION := Vector2(0.19509, 0.98079)

var view_size := Vector2i(VIEW)

var _ribbon: Sprite2D = null
var _title: Sprite2D = null
var _ribbon_frames: Array[Texture2D] = []


func _init() -> void:
	name = "EntryCard"
	for i in RIBBON_FRAMES:
		_ribbon_frames.append(load(DIR + "franja_%d.png" % i))
	_ribbon = _add_sprite("Ribbon", _ribbon_frames[0])
	_title = _add_sprite("Title", load(DIR + "titulo.png"))


func apply_tick(tick: int) -> void:
	visible = (tick >= SpecialStageConstants.CARD_ENTER_START_TICK
			and tick < SpecialStageConstants.CARD_EXIT_END_TICK)
	if not visible:
		return
	var offset := (Vector2(view_size) - VIEW) * 0.5
	var travel := travel_at(tick)
	_ribbon.texture = _ribbon_frames[tick % RIBBON_FRAMES]
	_ribbon.position = (offset + RIBBON_REST + Vector2(travel, 0.0)).round()
	_title.position = (offset + TITLE_REST + TITLE_DIRECTION * travel).round()


func rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if visible:
		for sprite: Sprite2D in [_ribbon, _title]:
			out.append(Rect2(sprite.position, sprite.texture.get_size()))
	return out


## Píxeles recorridos desde el final de la entrada (negativos mientras entra).
static func travel_at(tick: int) -> float:
	var enter_end := SpecialStageConstants.CARD_ENTER_END_TICK
	var exit_start := SpecialStageConstants.CARD_EXIT_START_TICK
	if tick < enter_end:
		return float(tick - enter_end) * FAST_STEP
	var drift := float(mini(tick, exit_start) - enter_end) * DRIFT_STEP
	return drift + float(maxi(tick - exit_start, 0)) * FAST_STEP


func _add_sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = texture
	add_child(sprite)
	return sprite
