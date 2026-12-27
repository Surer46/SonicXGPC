class_name LevelParallax
extends Node2D
## Fondo con parallax de un acto (A18b): un Sprite2D por entrada de "parallax"
## del layout. Sin nodos de física.
##
## El motor pone la maquinaria (piezas, caja, mosaico, truncado a entero); la
## zona pone los datos y las animaciones con un perfil (A229):
##   profile.vertical_loop_period(object) -> int
##   profile.horizontal_edge(object) -> Dictionary (HEdge)
##   profile.y_sign() -> int
##   profile.step(px, level, background, aspect)
## Un perfil se registra con register_profile(frame, perfil) al cargarse su zona,
## así build() necesita solo el frame. Una zona nueva trae su perfil en
## levels/<zona>/ sin tocar este archivo.
##
## Preparación, una vez, en el primer step() (F9 #235-#237, F10 #161-#163):
##   A, B = ancho y alto de la imagen; C = "y" de la instancia;
##   H = ancho de la vista + 1; caja = ((H / A) + 2) * A (división entera) x B.
##   El tamaño de caja del .mfa no se usa. F y G null valen 0. (El original
##   también calcula I = alto de la vista + 1, que estos eventos no usan.)
## Cada tick (F9 #1854-#1856, F10 #1769-#1771):
##   F += G;  J = izq * D + F;  K = sup * E + C
##   X = izq + fmod(J - izq, A)        (el mod sigue el signo del dividendo)
##   Y = K + AltY * signo             (signo del perfil; acto 1 suma, acto 2 resta)
##   Fusion guarda la posición en enteros: X e Y se truncan hacia cero (int())
##   una sola vez, sobre la suma completa. J, F y AltY siguen en coma flotante.
##   Por ese truncado X puede valer exactamente izq - A; la caja, de al menos
##   H + A píxeles, sigue cubriendo la vista.
## "izq" es el borde izquierdo de la vista DEL ORIGINAL (A23). El original tiene
## dos: 427 px (16:9) y 320 px (Ini 'stats','aspect' == 1, 4:3). Desde A24 la
## vista del port es una de las dos (ScreenMode), así que izq es la cámara y H
## sale de ese mismo ancho. Si la vista fuera de un ancho intermedio, se trata
## como el recorte central de la del original que la contiene, sin salirse del
## mapa. Una vista más ancha que la de 16:9 (modo adaptativo, A167) no tiene
## original: izq es la cámara y H sale de su ancho.
##
## Orden de dibujo: todo el nodo va en PARALLAX_Z_INDEX, detrás del decorado.
## Entre piezas manda el orden del layout (el de instancias del frame): cada
## una tapa a las anteriores, así que la última queda delante.
## Cada imagen se repite en horizontal desde su esquina superior izquierda
## (region + texture_repeat, como los Quick Backdrop de LevelDecor), salvo las
## piezas HEdge.CENTERED.
##
## Tamaño de la caja y mosaico (A162):
##   El alto de la caja sale de "height" del layout (KcBoxB del original), con
##   mosaico horizontal y vertical; el ancho A sigue siendo el de la imagen.
##   Si una pieza sube en bucle y la caja del .mfa no cubre la vista del port,
##   se alarga solo lo necesario (defecto del original, regla 11b).
##   Una imagen con trama de ajedrez (p. ej. 1678, hp1.3) se convierte una sola
##   vez al cargar en una textura opaca rellenando los huecos con el vecino y se
##   dibuja con modulate.a = DEDITHER_ALPHA. Si su altura difiere en 1 px del
##   bucle vertical, se añade esa fila copiando la fila 0 para evitar saltos.
const C = preload("res://engine/physics_constants.gd")
const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")

## Opacidad aplicada a piezas convertidas desde trama de ajedrez.
const DEDITHER_ALPHA := 0.5
## Umbral de alternancia de alfa para detectar trama de ajedrez (1678 ≈ 99,9 %).
const DEDITHER_MIN_ALTERNATION_PCT := 85
## Número aproximado de muestras por eje al detectar la trama.
const DEDITHER_SAMPLE_GRID := 32

## Perfiles de fondo registrados por zona, por frame de Fusion.
static var _profiles := {}
## Caché compartida de texturas convertidas desde trama de ajedrez.
## Clave: [ruta de la imagen, loop_period].
static var _dedither_cache := {}
## Caché compartida de texturas anchas rellenadas por la derecha (A179).
## Clave: [ruta de la textura propia, target_width].
static var _edge_cache := {}


## Suelta las texturas derivadas cacheadas.
static func clear_dedither_cache() -> void:
	_dedither_cache.clear()
	_edge_cache.clear()


## Registra el perfil de un frame (lo llama la zona al cargarse). false si el
## perfil no acepta ese frame.
static func register_profile(frame: int, p_profile: RefCounted) -> bool:
	if p_profile == null or not p_profile.supports_frame(frame):
		return false
	_profiles[frame] = p_profile
	return true


## Perfil registrado para un frame, o null.
static func profile_for(frame: int) -> RefCounted:
	return _profiles.get(frame)


## Modo de continuación horizontal por pieza (A179/A186) para imágenes
## pensadas para la vista del original sin unión continua entre bordes.
## CENTERED dibuja la textura propia de la pieza una sola vez, centrada en la
## vista: el perfil da "texture" y "center_x" (columna que va al centro).
enum HEdge {
	TILE,
	WIDE,
	CENTERED,
}


## Una pieza: parámetros del layout, estado por tick y su sprite.
class Piece:
	var object := ""
	var sprite: Sprite2D = null
	## Textura base (ya sin trama de ajedrez), antes de la textura ancha.
	var base_texture: Texture2D = null
	## Modo de continuación horizontal (HEdge).
	var h_edge := HEdge.TILE
	## Ruta de la textura propia (HEdge.WIDE y CENTERED).
	var own_texture_path := ""
	## Columna de la textura que va al centro de la vista (solo CENTERED).
	var center_x := 0
	## Ancho de la textura derivada aplicada al sprite (0 = textura base).
	var _edge_width := 0
	## Tamaño de la imagen (AltVal A y B).
	var a := 0
	var b := 0
	## AltVal C, D, E, F y G.
	var c := 0
	var d := 0.0
	var e := 0.0
	var f := 0.0
	var g := 0.0
	## AltVal Y(24) y Z(25): la Y animada y su contador.
	var alt_y := 0.0
	var alt_z := 0
	## Ancho de la caja tras la preparación (0 = sin preparar).
	var box_width := 0
	## Alto de la caja (sale de "height" del layout; puede alargarse en _prepare).
	var box_height := 0
	## Desplazamiento superior del recorte para cubrir y=0 cuando C > 0 y la
	## pieza sube en bucle, sin alterar sprite.position.y.
	var top_pad := 0
	## Periodo del bucle vertical en píxeles (0 = sin bucle que igualar).
	var loop_period := 0
	## Y base calculada en el último _move (para desplazamientos en bloque).
	var _base_y := 0


## Perfil de la zona para este fondo (ver register_profile).
var profile: RefCounted = null
## En el orden del layout.
var pieces: Array[Piece] = []
var frame_index := -1
## Grupo de la pelea del jefe activo (lo pone el perfil; F10 #1878). Ningún
## evento lo desactiva; al reiniciarse la pelea el fondo vuelve a su sitio.
var ff2_group_209_active := false
var boss_group := false

var _by_name := {}
## Vista para la que están preparadas las cajas (ZERO = sin preparar).
var _prepared_view := Vector2i.ZERO
## "width_px" del layout (0 = sin tope derecho).
var _map_width := 0


## Carga las piezas del layout. Devuelve false (con push_error) si el archivo
## no existe, el schema no es el esperado, no trae "parallax" o no hay perfil
## para el frame; no deja nada a medias. p_profile manda sobre el registrado.
## Una imagen faltante avisa y se omite, como en LevelDecor.
func build(layout_path: String, p_frame_index: int, p_profile: RefCounted = null) -> bool:
	clear()
	var data: Variant = LevelDataCache.get_json(layout_path)
	if typeof(data) != TYPE_DICTIONARY \
			or int(data.get("schema_version", 0)) != DECOR_SCRIPT.SUPPORTED_SCHEMA \
			or typeof(data.get("parallax")) != TYPE_ARRAY:
		push_error("LevelParallax.build: layout inválido: %s" % layout_path)
		return false
	profile = p_profile if p_profile != null else profile_for(p_frame_index)
	if profile == null or not profile.supports_frame(p_frame_index):
		push_error("LevelParallax.build: frame sin parallax portado: %d" % p_frame_index)
		return false
	frame_index = p_frame_index
	_map_width = int(data.get("width_px", 0))
	z_index = C.PARALLAX_Z_INDEX
	var assets_dir := LevelDecor.images_source_of(layout_path)
	var missing := {}
	for entry: Dictionary in data["parallax"]:
		var img_id := int(entry["image"])
		var path := LevelDecor.image_path(img_id, assets_dir)
		var tex: Texture2D = LevelDecor.load_shared_texture(img_id, assets_dir)
		if tex != null:
			_add_piece(entry, tex, path)
		elif not missing.has(img_id):
			missing[img_id] = true
			push_warning("LevelParallax: falta la imagen %d (%s)" % [img_id, path])
	if profile.has_method("on_build"):
		profile.on_build(self)
	return true


## Añade una pieza desde una textura propia (p. ej. un fondo alternativo del
## perfil). Se dibuja delante de las anteriores y se prepara con las demás.
func add_layer(
	object: String,
	texture_path: String,
	y: int,
	d: float,
	e: float,
	f := 0.0,
	g := 0.0
) -> Piece:
	if texture_path == "" or not ResourceLoader.exists(texture_path):
		push_warning("LevelParallax: falta la textura %s (%s)" % [object, texture_path])
		return null
	var tex := ResourceLoader.load(texture_path) as Texture2D
	if tex == null:
		push_warning("LevelParallax: textura inválida %s (%s)" % [object, texture_path])
		return null
	var p := Piece.new()
	p.object = object
	p.base_texture = tex
	p.a = tex.get_width()
	p.b = tex.get_height()
	p.box_height = p.b
	p.c = y
	p.d = d
	p.e = e
	p.f = f
	p.g = g
	var s := Sprite2D.new()
	s.name = "Piece%d" % pieces.size()
	s.centered = false
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, p.a, p.box_height)
	s.position = Vector2(0, p.c)
	add_child(s)
	p.sprite = s
	pieces.append(p)
	_by_name[p.object] = p
	return p


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	pieces.clear()
	_by_name.clear()
	_prepared_view = Vector2i.ZERO
	_map_width = 0
	frame_index = -1
	profile = null
	ff2_group_209_active = false
	boss_group = false


## Pieza por nombre de objeto del layout; null si no está.
func piece(object: String) -> Piece:
	return _by_name.get(object)


## Un tick: coloca cada pieza según la cámara del nivel y luego deja que el
## perfil aplique su visibilidad y animaciones.
func step(level: Level) -> void:
	if level == null or level.camera == null or profile == null:
		return
	var view_size := level.camera.screen_size()
	if _prepared_view != view_size:
		_prepare(view_size.x, view_size.y)
	var left := original_left(level.camera.cam_x, view_size.x)
	var top := level.camera.view_y()
	for p in pieces:
		_move(p, left, top, level.camera.cam_x + view_size.x / 2)
	profile.step(self, level, level.triggers.background_state,
			ScreenMode.aspect_for_width(view_size.x))


## Ancho de la vista del original que corresponde a una vista de view_width.
## El original solo tiene dos anchos: 320 (4:3) y 427 (16:9, usada también como
## referencia para 16:10). Una vista mayor es su propia referencia.
static func original_width(view_width: int) -> int:
	if ScreenMode.aspect_for_width(view_width) == ScreenMode.Aspect.ASPECT_4_3:
		return ScreenMode.size_of(ScreenMode.Aspect.ASPECT_4_3).x
	return maxi(view_width, ScreenMode.size_of(ScreenMode.Aspect.ASPECT_16_9).x)


## Borde izquierdo que tendría la vista del original centrada donde la del port.
func original_left(cam_x: int, view_width: int) -> int:
	var width := original_width(view_width)
	var margin := (width - view_width) / 2
	if margin <= 0:
		return cam_x
	var left := maxi(cam_x - margin, 0)
	if _map_width > width:
		left = mini(left, _map_width - width)
	return left


## Suma a la AltY de una pieza (animaciones del perfil).
func add_y(object: String, amount: float) -> void:
	var p := piece(object)
	if p != null:
		p.alt_y += amount


## Desplaza en Y una pieza en el tick actual respecto a su Y base (para perfiles
## que mueven un grupo de capas en bloque sin tocar alt_y).
func set_layer_y_offset(object: String, offset: int) -> void:
	var p := piece(object)
	if p != null:
		p.sprite.position.y = p._base_y + offset


func _add_piece(entry: Dictionary, tex: Texture2D, image_path: String) -> void:
	var p := Piece.new()
	p.object = str(entry["object"])
	p.loop_period = profile.vertical_loop_period(p.object)
	var resolved := _resolve_dithered_texture(image_path, tex, p.loop_period)
	var final_tex: Texture2D = resolved["texture"]
	var was_dithered: bool = resolved["dithered"]
	p.base_texture = final_tex
	var edge_cfg: Dictionary = profile.horizontal_edge(p.object)
	p.h_edge = int(edge_cfg.get("mode", HEdge.TILE))
	p.own_texture_path = str(edge_cfg.get("texture", ""))
	p.center_x = int(edge_cfg.get("center_x", 0))
	p.a = final_tex.get_width()
	p.b = final_tex.get_height()
	p.box_height = int(entry.get("height", p.b))
	p.c = int(entry["y"])
	p.d = _number(entry.get("D"))
	p.e = _number(entry.get("E"))
	p.f = _number(entry.get("F"))
	p.g = _number(entry.get("G"))
	var s := Sprite2D.new()
	s.name = "Piece%d" % pieces.size()
	s.centered = false
	s.texture = final_tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, p.a, p.box_height)
	s.position = Vector2(int(entry["x"]), p.c)
	if was_dithered:
		s.modulate = Color(1.0, 1.0, 1.0, DEDITHER_ALPHA)
	if p.h_edge == HEdge.CENTERED:
		_use_centered_texture(p, s)
	add_child(s)
	p.sprite = s
	pieces.append(p)
	_by_name[p.object] = p


static func _rgba8_image(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _resolve_dithered_texture(image_path: String, tex: Texture2D, loop_period: int) -> Dictionary:
	var key := [image_path, loop_period]
	if _dedither_cache.has(key):
		var cached: Variant = _dedither_cache[key]
		if cached is Texture2D:
			return {"texture": cached, "dithered": true}
		return {"texture": tex, "dithered": false}
	var img := _rgba8_image(tex)
	if img == null:
		_dedither_cache[key] = false
		return {"texture": tex, "dithered": false}
	if not _is_checkerboard_dither(img):
		_dedither_cache[key] = false
		return {"texture": tex, "dithered": false}
	var out_tex := _build_dedithered_texture(img, loop_period)
	_dedither_cache[key] = out_tex
	return {"texture": out_tex, "dithered": true}


static func _build_padded_texture(tex: Texture2D, target_width: int) -> ImageTexture:
	var img := _rgba8_image(tex)
	if img == null:
		return null
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create_empty(target_width, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.0, 0.0, 0.0, 0.0))
	out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(0, 0))
	return ImageTexture.create_from_image(out)


static func _is_checkerboard_dither(img: Image) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	if w < 2 or h < 2:
		return false
	var data := img.get_data()
	var stride := w * 4
	var step_x := maxi(1, w / DEDITHER_SAMPLE_GRID)
	var step_y := maxi(1, h / DEDITHER_SAMPLE_GRID)
	# Pasos impares para muestrear ambas paridades de una trama de ajedrez.
	if step_x % 2 == 0:
		step_x += 1
	if step_y % 2 == 0:
		step_y += 1
	var alt := 0
	var total := 0
	var opaque := 0
	var transparent := 0
	var y := 0
	while y < h - 1:
		var row := y * stride
		var nrow := row + stride
		var x := 0
		while x < w - 1:
			var idx := row + x * 4 + 3
			var a := data[idx]
			if a > 0 and a < 255:
				return false
			if a == 0:
				transparent += 1
			else:
				opaque += 1
			if (a == 0) != (data[idx + 4] == 0):
				alt += 1
			if (a == 0) != (data[nrow + x * 4 + 3] == 0):
				alt += 1
			total += 2
			x += step_x
		y += step_y
	return opaque > 0 and transparent > 0 and total > 0 and alt * 100 >= total * DEDITHER_MIN_ALTERNATION_PCT


static func _build_dedithered_texture(img: Image, loop_period: int) -> ImageTexture:
	var w := img.get_width()
	var h := img.get_height()
	var out_h := loop_period if loop_period > h and loop_period - h == 1 else h
	var out := Image.create_empty(w, out_h, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(1, 0, w - 1, h), Vector2i(0, 0))
	out.blit_rect_mask(img, img, Rect2i(0, 0, w - 1, h), Vector2i(1, 0))
	out.blit_rect_mask(img, img, Rect2i(0, 0, w, h), Vector2i(0, 0))
	if out_h > h:
		out.blit_rect(out, Rect2i(0, 0, w, 1), Vector2i(0, h))
	return ImageTexture.create_from_image(out)


static func _number(v: Variant) -> float:
	return 0.0 if v == null else float(v)


func _apply_horizontal_edge(p: Piece, view_width: int, min_span: int) -> void:
	if p.h_edge != HEdge.WIDE or p.base_texture == null:
		return
	if view_width > p.base_texture.get_width():
		var wide_tex := _load_own_texture(p)
		if wide_tex != null:
			var wide_w := wide_tex.get_width()
			var target_w := maxi(wide_w, min_span)
			if p._edge_width != target_w:
				var final_tex: Texture2D = wide_tex
				if target_w > wide_w:
					final_tex = _cached_padded_texture(p, wide_tex, target_w)
				if final_tex != null:
					p.sprite.texture = final_tex
					p._edge_width = target_w
	elif p._edge_width != 0:
		p.sprite.texture = p.base_texture
		p._edge_width = 0
	p.a = p.sprite.texture.get_width()


## Textura de una pieza CENTERED, sin repetición. Si falta, la pieza no se dibuja.
static func _use_centered_texture(p: Piece, s: Sprite2D) -> void:
	var tex := _load_own_texture(p)
	s.texture = tex
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	if tex == null:
		push_error("LevelParallax: falta la textura de %s: %s" % [p.object, p.own_texture_path])
		return
	p.a = tex.get_width()
	p.b = tex.get_height()
	p.box_width = p.a
	p.box_height = p.b
	s.region_rect = Rect2(0, 0, p.a, p.b)


static func _load_own_texture(p: Piece) -> Texture2D:
	if p.own_texture_path == "" or not ResourceLoader.exists(p.own_texture_path):
		return null
	return ResourceLoader.load(p.own_texture_path) as Texture2D


static func _cached_padded_texture(p: Piece, source: Texture2D, target_w: int) -> ImageTexture:
	var key := [p.own_texture_path, target_w]
	if _edge_cache.has(key):
		return _edge_cache[key]
	var tex := _build_padded_texture(source, target_w)
	if tex != null:
		_edge_cache[key] = tex
	return tex


func _prepare(view_width: int, view_height: int) -> void:
	var h := original_width(view_width) + C.PARALLAX_VIEW_MARGIN
	for p in pieces:
		# Sin mosaico: su caja es la textura, fijada al cargar.
		if p.h_edge == HEdge.CENTERED:
			continue
		_apply_horizontal_edge(p, view_width, h)
		p.box_width = (h / p.a + C.PARALLAX_EXTRA_TILES) * p.a
		p.top_pad = 0
		if p.loop_period > 0:
			if p.c > 0:
				p.top_pad = p.c
			p.box_height = maxi(p.box_height, p.loop_period + view_height)
		# El alto solo crece: preparar otra vez (otra vista) no lo encoge.
		p.sprite.offset = Vector2(0, -p.top_pad)
		p.sprite.region_rect = Rect2(0, -p.top_pad, p.box_width, p.box_height)
	_prepared_view = Vector2i(view_width, view_height)


## view_center es el centro de la vista real (no de la del original).
func _move(p: Piece, left: int, top: int, view_center: int) -> void:
	p.f += p.g
	var j := left * p.d + p.f
	var k := top * p.e + p.c
	var x := left + fmod(j - left, float(p.a))
	if p.h_edge == HEdge.CENTERED:
		x = view_center - p.center_x
	var y: float = k + p.alt_y * profile.y_sign()
	p._base_y = int(y)
	p.sprite.position = Vector2(int(x), p._base_y)
