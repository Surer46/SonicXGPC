class_name MaterialWarmup
extends CanvasLayer
## Dibuja una vez un sprite mínimo con cada material compartido de BlendTable
## detrás de la tarjeta de acto para que Godot compile sus shaders durante la
## carga y no en la primera explosión de un jefe (A523).
##
## Los materiales siguen guardados en BlendTable: el shader compilado no se
## libera al quitar este nodo.

## Capa por detrás de ActCard (CARD_LAYER = 20).
const WARMUP_LAYER := 0
## Posición dentro del viewport, cubierta por el telón opaco de ActCard.
const SPRITE_POS := Vector2(4, 4)
## Fotogramas que permanece visible antes de liberarse para asegurar el render.
const WAIT_FRAMES := 2

static var _white_tex: ImageTexture = null

## Sprites creados para compilar los materiales compartidos (pruebas).
var sprites: Array[Sprite2D] = []
## true cuando ya completó su dibujo y pidió liberarse.
var done := false
var _frames_left := WAIT_FRAMES


func _init() -> void:
	name = "MaterialWarmup"
	layer = WARMUP_LAYER
	var tex := _pixel_texture()
	for mat: CanvasItemMaterial in [
		BlendTable.shared_add_material(),
		BlendTable.shared_sub_material(),
	]:
		var sp := Sprite2D.new()
		sp.centered = false
		sp.position = SPRITE_POS
		sp.texture = tex
		sp.modulate = Color.WHITE
		sp.visible = true
		sp.material = mat
		add_child(sp)
		sprites.append(sp)


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left <= 0:
		done = true
		queue_free()


static func _pixel_texture() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex
