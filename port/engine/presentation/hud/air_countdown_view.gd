class_name AirCountdownView
extends Sprite2D
## Contador de ahogo en pantalla (A491; F12 #2184-#2191, "Drown Timer").
##
## SOLO DIBUJO: escucha Player.air_countdown(n) y lee el estado de agua/vida/escudo
## del jugador seguido. Muestra los dígitos 5..0 con las imágenes del original
## centrados en X a la altura Y = 84 de la vista. Se oculta al tomar aire, salir
## del agua, conseguir el escudo de burbuja o morir.

const C = preload("res://engine/physics_constants.gd")

## Imágenes del Counter "Drown Timer" (handle 1583) para los dígitos 0..5.
const DIGIT_IMAGES: Array[int] = [7505, 7503, 7526, 7527, 7529, 7530]
## Altura fija en píxeles de la vista (221, 84 en el original; X se centra).
const DISPLAY_Y := 84

var current_digit := -1
var _textures: Array[Texture2D] = []
var _bound: Player = null


func setup() -> bool:
	name = "AirCountdown"
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	current_digit = -1
	_textures.clear()
	for id: int in DIGIT_IMAGES:
		var tex: Texture2D = load(PlayerAnimationData.IMAGES_DIR.path_join("%d.png" % id))
		if tex == null:
			push_error("AirCountdownView: no se pudo cargar %d.png" % id)
			return false
		_textures.append(tex)
	return true


func bind_target(p_target: Node) -> void:
	var next: Player = p_target as Player
	if next == _bound:
		return
	if _bound != null and is_instance_valid(_bound):
		if _bound.air_countdown.is_connected(_on_air_countdown):
			_bound.air_countdown.disconnect(_on_air_countdown)
	_bound = next
	current_digit = -1
	visible = false
	if _bound != null and is_instance_valid(_bound):
		if not _bound.air_countdown.is_connected(_on_air_countdown):
			_bound.air_countdown.connect(_on_air_countdown)


func update(p_target: Node, view: Vector2i) -> void:
	bind_target(p_target)
	if _bound == null or not is_instance_valid(_bound) or view == Vector2i.ZERO:
		_hide()
		return
	if not _bound.underwater or _bound.dead or _bound.drowning \
			or _bound.shield == PlayerHealth.SHIELD_AQUA \
			or _bound.air_left >= C.AIR_COUNTDOWN_START:
		_hide()
		return
	if current_digit < 0 or current_digit >= _textures.size():
		visible = false
		return
	var tex := _textures[current_digit]
	texture = tex
	position = Vector2(int((view.x - int(tex.get_size().x)) / 2), DISPLAY_Y)
	visible = true


func _on_air_countdown(n: int) -> void:
	if n < 0 or n >= _textures.size():
		_hide()
		return
	current_digit = n
	texture = _textures[n]
	visible = true


func _hide() -> void:
	current_digit = -1
	visible = false
