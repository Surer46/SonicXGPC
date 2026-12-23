class_name IntroSega
extends Node2D
## Pantalla SEGA de la introducción (A139): fondo claro, logo y los tres
## corredores de la escena 0 (docs/eventos/introduccion.md). Todo sale del tick
## de la fase, así que es determinista.

const DIR := "res://assets/ui/presentacion/"
const JSON_PATH := DIR + "presentacion.json"

const WIDE_SIZE := Vector2i(427, 240)
## Altura de la escena original; en 224 líneas todo sube 8 px.
const SOURCE_HEIGHT := 240

const RUN_START_TICK := 45
const RIGHT := "0"
const LEFT := "16"
const HEROES := "0"
const VILLAINS := "1"
## La velocidad de Fusion (0..100) avanza velocidad / 8 px por tick.
const SPEED_DIVISOR := 8.0
## Ticks por cuadro = 100 / velocidad de animación.
const ANIM_BASE := 100
## Escala y semitransparencia por tick al salir el fondo (#26).
const BG_OUT_SCALE_PER_TICK := 1.07
const BG_OUT_SEMITRANS_PER_TICK := 5.0
const BG_SEMITRANS_MAX := 128.0

## Corredores: posición inicial, velocidad y tick de vuelta, héroes y villanos.
const RUNNERS := [
	{"anim": "active", "start": Vector2(-42, 125), HEROES: [90, 90], VILLAINS: [75, 90]},
	{"anim": "active_2", "start": Vector2(-88, 124), HEROES: [70, 108], VILLAINS: [50, 132]},
	{"anim": "active_3", "start": Vector2(-58, 119), HEROES: [80, 98], VILLAINS: [60, 108]},
]

var villains := false
var missing_assets: Array[String] = []

var _view := WIDE_SIZE
var _data: Dictionary = {}
var _textures: Dictionary = {}
var _background: Sprite2D = null
var _base_bg_scale := Vector2.ONE
var _base_bg_position := Vector2.ZERO
var _logo: Sprite2D = null
var _runner_sprites: Array[Sprite2D] = []


## Se puede volver a llamar para redisponer la escena en otra vista.
func setup(view: Vector2i, p_villains: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_view = view
	villains = p_villains
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	_data = parsed if typeof(parsed) == TYPE_DICTIONARY else {}

	var classic := ScreenMode.aspect_for_width(view.x) == ScreenMode.Aspect.ASPECT_4_3
	_background = _make_sprite("Fondo", _texture("fondo_sega_4x3" if classic else "fondo_sega_16x9"))
	_fit_background()

	# Orden de dibujo (decisión de Zuy, A193): fondo, logo, corredores.
	_logo = _make_sprite("LogoSega", _texture("logo_sega"))
	@warning_ignore("integer_division")
	_logo.position = Vector2(view / 2)
	_logo.offset = -_hotspot("logo_sega")

	_runner_sprites.clear()
	for i in RUNNERS.size():
		_runner_sprites.append(_make_sprite("Corredor%d" % i, null))
		# Se cargan ya todos sus cuadros para que no haya tirones al correr.
		for direction in [RIGHT, LEFT]:
			for key in _frames(i, direction)["orden_cuadros"]:
				_texture(key)

	show_tick(0, -1, 0.0)


## out_ticks < 0: el fondo aún no sale.
func show_tick(tick: int, out_ticks: int = -1, logo_alpha: float = 1.0) -> void:
	for i in _runner_sprites.size():
		var sprite := _runner_sprites[i]
		var direction := RIGHT if tick < turn_tick(i) else LEFT
		var animation := _frames(i, direction)
		var order: Array = animation["orden_cuadros"]
		@warning_ignore("integer_division")
		var frame := (tick * int(animation["velocidad_min"]) / ANIM_BASE) % order.size()
		var key: String = order[frame]
		sprite.texture = _texture(key)
		sprite.position = runner_position(i, tick)
		sprite.offset = -_hotspot(key)
	_logo.scale = Vector2.ONE
	_logo.modulate.a = clampf(logo_alpha, 0.0, 1.0)
	_logo.visible = _logo.modulate.a > 0.0
	var bg_out := maxi(out_ticks, 0)
	_background.scale = _base_bg_scale * pow(BG_OUT_SCALE_PER_TICK, bg_out)
	_background.position = _base_bg_position
	var bg_alpha := clampf(
		(BG_SEMITRANS_MAX - bg_out * BG_OUT_SEMITRANS_PER_TICK) / BG_SEMITRANS_MAX,
		0.0,
		1.0
	)
	_background.modulate.a = bg_alpha
	_background.visible = bg_alpha > 0.0


func turn_tick(index: int) -> int:
	return int(RUNNERS[index][VILLAINS if villains else HEROES][1])


func runner_position(index: int, tick: int) -> Vector2:
	var start: Vector2 = RUNNERS[index]["start"]
	var speed: float = RUNNERS[index][VILLAINS if villains else HEROES][0] / SPEED_DIVISOR
	var turn := turn_tick(index)
	var forward := clampi(tick, RUN_START_TICK, turn) - RUN_START_TICK
	var back := maxi(tick - turn, 0)
	# En vistas más anchas que la original la vuelta se aleja lo mismo que el
	# borde derecho, para que no se den la vuelta a la vista.
	var extra := float(maxi(_view.x - WIDE_SIZE.x, 0)) * forward / (turn - RUN_START_TICK)
	@warning_ignore("integer_division")
	return Vector2(
		roundf(start.x + speed * (forward - back) + extra),
		start.y + (_view.y - SOURCE_HEIGHT) / 2
	)


func runner_sprite(index: int) -> Sprite2D:
	return _runner_sprites[index]


func logo_sprite() -> Sprite2D:
	return _logo


func background_sprite() -> Sprite2D:
	return _background


## Centra el fondo. En vistas más anchas que la imagen, la misma imagen (un
## degradado radial, sin figuras) se estira en horizontal desde su centro hasta
## cubrir la vista; el filtro lineal evita que su trama de puntos forme bandas.
func _fit_background() -> void:
	var texture := _background.texture
	if texture == null:
		return
	var size := texture.get_size()
	var scale_x := maxf(float(_view.x) / size.x, 1.0)
	if scale_x > 1.0:
		_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_background.scale = Vector2(scale_x, 1.0)
	_background.position = (Vector2(_view) - size * _background.scale) / 2
	_base_bg_scale = _background.scale
	_base_bg_position = _background.position


func _frames(index: int, direction: String) -> Dictionary:
	var animations: Dictionary = _data["animaciones"][RUNNERS[index]["anim"]]["animaciones"]
	return animations[VILLAINS if villains else HEROES]["direcciones"][direction]


func _hotspot(key: String) -> Vector2:
	var hotspot: Array = _data["piezas"][key]["hotspot"]
	return Vector2(int(hotspot[0]), int(hotspot[1]))


func _texture(key: String) -> Texture2D:
	if not _textures.has(key):
		var path := DIR + str(_data["piezas"][key]["archivo"])
		if not ResourceLoader.exists(path):
			missing_assets.append(path)
			push_error("IntroSega: falta la imagen %s" % path)
			return null
		_textures[key] = load(path)
	return _textures[key]


func _make_sprite(node_name: String, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = texture
	add_child(sprite)
	return sprite
