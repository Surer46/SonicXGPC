class_name IntroEmblem
extends Node2D
## Movimiento del emblema en la introducción (A139): destellos, aparición del
## emblema y caída con rebote de XG y SONIC. Dibuja sobre las piezas del título.

const TITLE_DIR := "res://assets/ui/titulo/"
const PRESENTATION_DIR := "res://assets/ui/presentacion/"

const SPARKLE_ONLY_TICKS := 78
const EMBLEM_FADE_TICKS := 60

## Destellos: posición en 427x240 y tick en que aparecen.
const SPARKLES := [
	[Vector2i(150, 40), 0], [Vector2i(292, 64), 10], [Vector2i(118, 112), 22],
	[Vector2i(246, 24), 34], [Vector2i(320, 130), 46], [Vector2i(196, 90), 58],
]
const SPARKLE_HOTSPOT := Vector2i(5, 5)
const SPARKLE_SPEED := 36
const SPARKLE_PERIOD := 36
const SPARKLE_LIT_TICKS := 18
const ANIM_BASE := 100

## Fila superior de cada letra en la demo (pantalla de 240 líneas), una muestra
## cada TICKS_PER_SAMPLE desde 10,87 s. La última es su sitio de reposo. Donde
## la demo la tapa o no se lee, el valor sigue la parábola del rebote.
const TICKS_PER_SAMPLE := 2
const XG_TOPS := [
	-1, 13, 33, 56, 83, 114, 149, 189, 157, 130, 107, 88, 73, 62, 55, 52, 53, 59,
	67, 80, 97, 118, 143, 173, 177, 155, 138, 126, 116, 111, 110, 113, 120, 131,
	146, 165, 189, 174, 162, 155, 153, 155, 159, 167, 181, 177, 174, 177, 179,
	179, 179, 179, 179,
]
const SONIC_TOPS := [
	-60, -60, -60, -60, -52, -41, -26, -7, 16, 43, 74, 109, 149, 117, 90, 67, 48,
	33, 22, 15, 12, 13, 18, 27, 40, 57, 78, 103, 133, 137, 115, 98, 85, 76, 71,
	70, 73, 80, 91, 106, 125, 149, 134, 122, 115, 113, 113, 118, 127, 141, 136,
	135, 138,
]

var _sparkle_textures: Array[Texture2D] = []
var _sparkles: Array[Sprite2D] = []
var _xg: Sprite2D = null
var _sonic: Sprite2D = null
var _xg_rest := Vector2.ZERO
var _sonic_rest := Vector2.ZERO


static func letters_ticks() -> int:
	return (XG_TOPS.size() - 1) * TICKS_PER_SAMPLE


## Desplazamiento vertical respecto al reposo en el tick dado de la caída.
static func letter_offset(tops: Array, tick: int) -> int:
	var at := clampf(float(tick) / TICKS_PER_SAMPLE, 0.0, float(tops.size() - 1))
	var index := int(at)
	var next := mini(index + 1, tops.size() - 1)
	return roundi(lerpf(tops[index], tops[next], at - index)) - int(tops.back())


## title_logo_position: esquina del logo del título, donde acaban las letras.
## Se puede volver a llamar para redisponer en otra vista.
func setup(view: Vector2i, title_logo_position: Vector2) -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(PRESENTATION_DIR + "presentacion.json"))
	var logo: Dictionary = data["logo_titulo"]
	_xg_rest = title_logo_position + Vector2(logo["xg_origen"][0], logo["xg_origen"][1])
	_sonic_rest = title_logo_position + Vector2(logo["sonic_origen"][0], logo["sonic_origen"][1])

	_sparkle_textures.clear()
	for i in 2:
		_sparkle_textures.append(load(TITLE_DIR + "destello_%d.png" % i) as Texture2D)
	_sparkles.clear()
	var shift := TitleBackdrop.center_shift_for(view)
	for i in SPARKLES.size():
		var sparkle := _make_sprite("Destello%d" % i, _sparkle_textures[0])
		sparkle.position = Vector2(SPARKLES[i][0] + shift - SPARKLE_HOTSPOT)
		_sparkles.append(sparkle)
	# SONIC se dibuja después: tapa a XG cuando se cruzan.
	_xg = _make_sprite("LetrasXG", load(PRESENTATION_DIR + "titulo_xg.png") as Texture2D)
	_sonic = _make_sprite("LetrasSonic", load(PRESENTATION_DIR + "titulo_sonic.png") as Texture2D)
	hide_all()


## true si en este tick de la fase del emblema se enciende alguna estrella.
static func star_lights(tick: int) -> bool:
	return SPARKLES.any(func(star: Array) -> bool:
		var local := tick - int(star[1])
		return local >= 0 and local % SPARKLE_PERIOD == 0)


func hide_all() -> void:
	for sparkle in _sparkles:
		sparkle.visible = false
	_xg.visible = false
	_sonic.visible = false


## Fase del emblema: devuelve la opacidad que toca al emblema.
func show_emblem_tick(tick: int) -> float:
	hide_all()
	for i in _sparkles.size():
		var local := tick - int(SPARKLES[i][1])
		var sparkle := _sparkles[i]
		sparkle.visible = local >= 0 and local % SPARKLE_PERIOD < SPARKLE_LIT_TICKS
		@warning_ignore("integer_division")
		sparkle.texture = _sparkle_textures[(maxi(local, 0) * SPARKLE_SPEED / ANIM_BASE) % 2]
	return clampf(float(tick - SPARKLE_ONLY_TICKS) / EMBLEM_FADE_TICKS, 0.0, 1.0)


func show_letters_tick(tick: int) -> void:
	hide_all()
	_xg.visible = true
	_xg.position = _xg_rest + Vector2(0, letter_offset(XG_TOPS, tick))
	_sonic.visible = true
	_sonic.position = _sonic_rest + Vector2(0, letter_offset(SONIC_TOPS, tick))


func letter_sprite(letter: String) -> Sprite2D:
	return _xg if letter == "xg" else _sonic


func sparkle_sprites() -> Array[Sprite2D]:
	return _sparkles


func _make_sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = texture
	add_child(sprite)
	return sprite
