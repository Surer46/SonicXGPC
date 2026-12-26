class_name TitleBackdrop
extends Node2D
## Fondo animado de la pantalla de título (A76).
##
## Dibuja cielo, nubes en paralaje, mar con frenado y parada, emblema, caras
## animadas (Sonic, Tails, Knuckles) y logo. Determinista por ticks mediante
## step(), sin Tween.

const TITLE_DIR := "res://assets/ui/titulo/"
const TITLE_JSON_PATH := TITLE_DIR + "imagenes.json"
const LOGO_DIR := "res://assets/ui/logo/"
const LOGO_JSON_PATH := LOGO_DIR + "logo.json"
const LOGO_FULL_PATH := LOGO_DIR + "logo_full.png"

const VIEW_WIDE := Vector2i(427, 240)
const VIEW_CLASSIC := Vector2i(320, 224)
const CLASSIC_CENTER_SHIFT := Vector2i(-53, -8)

## Coordenadas de objeto en 427x240 (antes de restar el hotspot).
const CIELO_POSITIONS := [Vector2i(0, 0), Vector2i(320, 0), Vector2i(640, 0)]
const NUBES_GRANDES_OBJ_POS := Vector2i(-3, -4)
const NUBES_MEDIANAS_OBJ_POS := Vector2i(320, 54)
const NUBES_CHICAS_OBJ_POS := Vector2i(0, 83)

const MAR_5_OBJ_POS := Vector2i(0, 110)
const MAR_4_OBJ_POS := Vector2i(0, 115)
const MAR_3_OBJ_POS := Vector2i(0, 132)
const MAR_2_OBJ_POS := Vector2i(0, 136)
const MAR_1_OBJ_POS := Vector2i(0, 165)

const EMBLEMA_OBJ_POS := Vector2i(69, -7)
const SONIC_OBJ_POS := Vector2i(134, 0)
const TAILS_OBJ_POS := Vector2i(153, 59)
const KNUCKLES_OBJ_POS := Vector2i(189, -4)
const LOGO_OBJ_POS := Vector2i(213, 149)

## Velocidades de nubes (1 px cada N ticks).
const NUBES_GRANDES_DIV := 1
const NUBES_MEDIANAS_DIV := 2
const NUBES_CHICAS_DIV := 6

## Velocidades del mar en subpíxeles de 1/256 px por tick (4/8, 3/8, 2/8, 1/8).
const SEA_SUBPIXEL_SCALE := 256
const SEA_INITIAL_SPEEDS := [128, 96, 64, 32]
## Frenado proporcional de las cuatro capas (32 ticks hasta parar).
const SEA_BRAKE_DECELS := [4, 3, 2, 1]
const SEA_STOP_TRIGGER_X := -760

## Animaciones de las caras (ticks por cuadro = 100 / velocidad).
const ANIM_BASE := 100
const SONIC_FRAMES := [0, 1, 2, 1]
const SONIC_SPEED := 15
const KNUCKLES_FRAMES := [0, 1, 2, 3, 4, 5, 6, 7]
const KNUCKLES_SPEED := 25
const TAILS_SPEED := 25
const TAILS_IDLE_HOLD := 26

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		view_size = value
		if _setup_done:
			apply_layout()

var tick: int = 0
var sea_braking: bool = false
var sea_stopped: bool = false
var missing_assets: Array[String] = []

var _setup_done := false
var _hotspots: Dictionary = {}
var _piece_sizes: Dictionary = {}
var _logo_hotspot := Vector2i.ZERO
var _tails_sequence: Array[int] = []

var _cielo_sprites: Array[Sprite2D] = []
var _nubes_grandes: Array[Sprite2D] = []
var _nubes_medianas: Array[Sprite2D] = []
var _nubes_chicas: Array[Sprite2D] = []
var _mar_5: Sprite2D = null
var _mar_layers: Array[Sprite2D] = [] # [mar_1, mar_2, mar_3, mar_4]
## Continuación en espejo de cada capa: al correr, su borde derecho no llega a
## cubrir las vistas anchas.
var _mar_tails: Array[Sprite2D] = []
var _sea_sub_x: Array[int] = [0, 0, 0, 0]
var _sea_speeds: Array[int] = [128, 96, 64, 32]

var _emblema: Sprite2D = null
var _sonic: Sprite2D = null
var _knuckles: Sprite2D = null
var _tails: Sprite2D = null
var _logo: Sprite2D = null

var _sonic_textures: Array[Texture2D] = []
var _knuckles_textures: Array[Texture2D] = []
var _tails_textures: Array[Texture2D] = []


func setup(p_size: Vector2i = VIEW_WIDE) -> void:
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	tick = 0
	sea_braking = false
	sea_stopped = false
	missing_assets.clear()
	_sea_sub_x = [0, 0, 0, 0]
	_sea_speeds.assign(SEA_INITIAL_SPEEDS)

	_clear_children()
	_build_tails_sequence()
	_load_metadata()
	_build_nodes()

	_setup_done = true
	apply_layout()
	_apply_animation()


func step() -> void:
	if not _setup_done:
		return
	tick += 1
	_step_sea()
	apply_layout()
	_apply_animation()


func apply_layout() -> void:
	if not _setup_done:
		return
	var center_shift := center_shift_for(view_size)

	# Cielo
	var cielo_hs := _hotspot("cielo")
	for i in _cielo_sprites.size():
		_cielo_sprites[i].position = Vector2(CIELO_POSITIONS[i] - cielo_hs)

	# Nubes con repetición sin salto
	var w_grandes := _piece_width("nubes_grandes", 640)
	var base_grandes := NUBES_GRANDES_OBJ_POS - _hotspot("nubes_grandes")
	var off_grandes := int(tick / NUBES_GRANDES_DIV) % w_grandes
	for i in _nubes_grandes.size():
		_nubes_grandes[i].position = Vector2(base_grandes.x - off_grandes + i * w_grandes, base_grandes.y)

	var w_medianas := _piece_width("nubes_medianas", 640)
	var base_medianas := NUBES_MEDIANAS_OBJ_POS - _hotspot("nubes_medianas")
	var off_medianas := int(tick / NUBES_MEDIANAS_DIV) % w_medianas
	for i in _nubes_medianas.size():
		_nubes_medianas[i].position = Vector2(base_medianas.x - off_medianas + i * w_medianas, base_medianas.y)

	var w_chicas := _piece_width("nubes_chicas", 320)
	var base_chicas := NUBES_CHICAS_OBJ_POS - _hotspot("nubes_chicas")
	var off_chicas := int(tick / NUBES_CHICAS_DIV) % w_chicas
	for i in _nubes_chicas.size():
		_nubes_chicas[i].position = Vector2(base_chicas.x - off_chicas + i * w_chicas, base_chicas.y)

	# Mar
	_mar_5.position = Vector2(MAR_5_OBJ_POS - _hotspot("mar_5"))
	var mar_obj_pos := [MAR_1_OBJ_POS, MAR_2_OBJ_POS, MAR_3_OBJ_POS, MAR_4_OBJ_POS]
	var mar_names := ["mar_1", "mar_2", "mar_3", "mar_4"]
	for i in _mar_layers.size():
		var base_pos: Vector2i = mar_obj_pos[i] - _hotspot(mar_names[i])
		_mar_layers[i].position = Vector2(base_pos.x + _sea_pixel_x(i), base_pos.y)
		_mar_tails[i].position = _mar_layers[i].position + Vector2(_piece_width(mar_names[i], 960), 0)

	# Emblema, personajes y logo (-53 px en x, -8 px en y en 4:3)
	_emblema.position = Vector2(EMBLEMA_OBJ_POS - _hotspot("emblema") + center_shift)
	_sonic.position = Vector2(SONIC_OBJ_POS - _hotspot("sonic_0") + center_shift)
	_tails.position = Vector2(TAILS_OBJ_POS - _hotspot("tails_0") + center_shift)
	_knuckles.position = Vector2(KNUCKLES_OBJ_POS - _hotspot("knuckles_0") + center_shift)
	_logo.position = Vector2(LOGO_OBJ_POS - _logo_hotspot + center_shift)


static func center_shift_for(p_size: Vector2i) -> Vector2i:
	if ScreenMode.aspect_for_width(p_size.x) == ScreenMode.Aspect.ASPECT_4_3:
		return CLASSIC_CENTER_SHIFT
	@warning_ignore("integer_division")
	return Vector2i((p_size.x - VIEW_WIDE.x) / 2, 0)


func piece_sprite(piece_name: String) -> Sprite2D:
	match piece_name:
		"emblema":
			return _emblema
		"sonic":
			return _sonic
		"knuckles":
			return _knuckles
		"tails":
			return _tails
		"logo":
			return _logo
		"mar_5":
			return _mar_5
		"mar_4":
			return _mar_layers[3] if _mar_layers.size() > 3 else null
		"mar_3":
			return _mar_layers[2] if _mar_layers.size() > 2 else null
		"mar_2":
			return _mar_layers[1] if _mar_layers.size() > 1 else null
		"mar_1":
			return _mar_layers[0] if _mar_layers.size() > 0 else null
		_:
			return null


func cloud_sprites(layer_name: String) -> Array[Sprite2D]:
	match layer_name:
		"nubes_grandes":
			return _nubes_grandes
		"nubes_medianas":
			return _nubes_medianas
		"nubes_chicas":
			return _nubes_chicas
		"cielo":
			return _cielo_sprites
		_:
			return []


## Solo el emblema y las caras, sin cielo, mar ni logo (presentación).
## Oscurece sobre negro sin transparencia: usar modulate.a dejaría ver el borde
## del marco cruzando las caras superpuestas.
func show_emblem_only(alpha: float) -> void:
	for child in get_children():
		(child as Sprite2D).visible = false
	for sprite: Sprite2D in [_emblema, _sonic, _knuckles, _tails]:
		sprite.visible = alpha > 0.0
		sprite.modulate = Color(alpha, alpha, alpha, 1.0)


func show_all() -> void:
	for child in get_children():
		var sprite := child as Sprite2D
		sprite.visible = true
		sprite.modulate = Color.WHITE


func sonic_frame_index() -> int:
	return SONIC_FRAMES[int(tick * SONIC_SPEED / ANIM_BASE) % SONIC_FRAMES.size()]


func knuckles_frame_index() -> int:
	return KNUCKLES_FRAMES[int(tick * KNUCKLES_SPEED / ANIM_BASE) % KNUCKLES_FRAMES.size()]


func tails_frame_index() -> int:
	return _tails_sequence[int(tick * TAILS_SPEED / ANIM_BASE) % _tails_sequence.size()]


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_cielo_sprites.clear()
	_nubes_grandes.clear()
	_nubes_medianas.clear()
	_nubes_chicas.clear()
	_mar_layers.clear()
	_mar_tails.clear()
	_sonic_textures.clear()
	_knuckles_textures.clear()
	_tails_textures.clear()
	_mar_5 = null
	_emblema = null
	_sonic = null
	_knuckles = null
	_tails = null
	_logo = null


func _build_tails_sequence() -> void:
	_tails_sequence = [0, 1, 2, 3, 2, 1]
	for _i in TAILS_IDLE_HOLD:
		_tails_sequence.append(0)


func _load_metadata() -> void:
	_hotspots.clear()
	_piece_sizes.clear()
	if FileAccess.file_exists(TITLE_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TITLE_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var piezas: Variant = (parsed as Dictionary).get("piezas", {})
			if typeof(piezas) == TYPE_DICTIONARY:
				for key in (piezas as Dictionary).keys():
					var info: Variant = (piezas as Dictionary)[key]
					if typeof(info) == TYPE_DICTIONARY:
						var d: Dictionary = info
						var hs: Array = d.get("hotspot", [0, 0])
						_hotspots[str(key)] = Vector2i(int(hs[0]), int(hs[1]))
						_piece_sizes[str(key)] = Vector2i(int(d.get("ancho", 0)), int(d.get("alto", 0)))

	_logo_hotspot = Vector2i(85, 35)
	if FileAccess.file_exists(LOGO_JSON_PATH):
		var parsed_logo: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOGO_JSON_PATH))
		if typeof(parsed_logo) == TYPE_DICTIONARY:
			var imgs: Variant = (parsed_logo as Dictionary).get("images", {})
			if typeof(imgs) == TYPE_DICTIONARY and (imgs as Dictionary).has("logo_full"):
				var lf: Dictionary = (imgs as Dictionary)["logo_full"]
				var hs: Array = lf.get("hotspot", [85, 35])
				_logo_hotspot = Vector2i(int(hs[0]), int(hs[1]))


func _hotspot(piece_name: String) -> Vector2i:
	return _hotspots.get(piece_name, Vector2i.ZERO)


func _piece_width(piece_name: String, fallback: int) -> int:
	var sz: Vector2i = _piece_sizes.get(piece_name, Vector2i(fallback, 0))
	return sz.x if sz.x > 0 else fallback


func _build_nodes() -> void:
	# Cielo
	var cielo_tex := _load_texture(TITLE_DIR + "cielo.png")
	for i in CIELO_POSITIONS.size():
		_cielo_sprites.append(_make_sprite("Cielo%d" % i, cielo_tex))

	# Nubes (fondo a frente: chicas, medianas, grandes)
	var nubes_chicas_tex := _load_texture(TITLE_DIR + "nubes_chicas.png")
	for i in 3:
		_nubes_chicas.append(_make_sprite("NubesChicas%d" % i, nubes_chicas_tex))

	var nubes_medianas_tex := _load_texture(TITLE_DIR + "nubes_medianas.png")
	for i in 2:
		_nubes_medianas.append(_make_sprite("NubesMedianas%d" % i, nubes_medianas_tex))

	var nubes_grandes_tex := _load_texture(TITLE_DIR + "nubes_grandes.png")
	for i in 2:
		_nubes_grandes.append(_make_sprite("NubesGrandes%d" % i, nubes_grandes_tex))

	# Mar (de lejos a cerca: mar_5, mar_4, mar_3, mar_2, mar_1)
	_mar_5 = _make_sprite("Mar5", _load_texture(TITLE_DIR + "mar_5.png"))
	_mar_layers.resize(4)
	_mar_tails.resize(4)
	for i in range(3, -1, -1):
		var tex := _load_texture(TITLE_DIR + "mar_%d.png" % (i + 1))
		_mar_layers[i] = _make_sprite("Mar%d" % (i + 1), tex)
		_mar_tails[i] = _make_sprite("Mar%dCola" % (i + 1), tex)
		_mar_tails[i].flip_h = true

	# Emblema, personajes y logo
	_emblema = _make_sprite("Emblema", _load_texture(TITLE_DIR + "emblema.png"))
	for i in 3:
		_sonic_textures.append(_load_texture(TITLE_DIR + "sonic_%d.png" % i))
	for i in 8:
		_knuckles_textures.append(_load_texture(TITLE_DIR + "knuckles_%d.png" % i))
	for i in 4:
		_tails_textures.append(_load_texture(TITLE_DIR + "tails_%d.png" % i))

	_sonic = _make_sprite("Sonic", _sonic_textures[0])
	_knuckles = _make_sprite("Knuckles", _knuckles_textures[0])
	_tails = _make_sprite("Tails", _tails_textures[0])
	_logo = _make_sprite("Logo", _load_texture(LOGO_FULL_PATH))


func _step_sea() -> void:
	if sea_stopped:
		return
	for i in _sea_sub_x.size():
		_sea_sub_x[i] -= _sea_speeds[i]

	if not sea_braking and _sea_pixel_x(0) <= SEA_STOP_TRIGGER_X:
		sea_braking = true

	if sea_braking:
		var all_zero := true
		for i in _sea_speeds.size():
			_sea_speeds[i] = maxi(0, _sea_speeds[i] - SEA_BRAKE_DECELS[i])
			if _sea_speeds[i] > 0:
				all_zero = false
		if all_zero:
			sea_stopped = true


func _sea_pixel_x(layer_index: int) -> int:
	return int(floorf(float(_sea_sub_x[layer_index]) / float(SEA_SUBPIXEL_SCALE)))


func _apply_animation() -> void:
	if not _sonic_textures.is_empty():
		_sonic.texture = _sonic_textures[sonic_frame_index()]
	if not _knuckles_textures.is_empty():
		_knuckles.texture = _knuckles_textures[knuckles_frame_index()]
	if not _tails_textures.is_empty():
		_tails.texture = _tails_textures[tails_frame_index()]


func _make_sprite(node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = tex
	add_child(sprite)
	return sprite


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("TitleBackdrop: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
