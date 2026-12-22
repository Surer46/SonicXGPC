class_name LevelParallax
extends Node2D
## Parallax de Final Fall (A18b): un Sprite2D por entrada de "parallax" del
## layout (frame 9 = acto 1, frame 10 = acto 2). Sin nodos de física.
##
## Preparación, una vez, en el primer step() (F9 #235-#237, F10 #161-#163):
##   A, B = ancho y alto de la imagen; C = "y" de la instancia;
##   H = ancho de la vista + 1; caja = ((H / A) + 2) * A (división entera) x B.
##   El tamaño de caja del .mfa no se usa. F y G null valen 0. (El original
##   también calcula I = alto de la vista + 1, que estos eventos no usan.)
## Cada tick (F9 #1854-#1856, F10 #1769-#1771):
##   F += G;  J = izq * D + F;  K = sup * E + C
##   X = izq + fmod(J - izq, A)        (el mod sigue el signo del dividendo)
##   Y = K + AltY (frame 9)  o  K - AltY (frame 10)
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
## Después, y en ese orden porque en el original van más abajo en la lista de
## eventos, la visibilidad y la Y animada (F9 G225 #2207-#2210, F10 G222
## #2174-#2185). Por eso la Y dibujada usa la AltY del tick anterior.
## En el acto 2, entre el movimiento y el G222 va "ff2. 6" (G209 #1899), solo
## con el grupo 209 activo (ver ff2_group_209_active).
##
## Orden de dibujo: todo el nodo va en PARALLAX_Z_INDEX, detrás del decorado.
## Entre piezas manda el orden del layout (el de instancias del frame): cada
## una tapa a las anteriores, así que la última queda delante
## ("Level_Parallax_Piece 16" en el acto 1, "Level_Parallax_Piece 5" en el 2).
## Cada imagen se repite en horizontal desde su esquina superior izquierda
## (region + texture_repeat, como los Quick Backdrop de LevelDecor).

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
const FF := preload("res://levels/final_fall/final_fall_rules.gd")
const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")

## Opacidad aplicada a piezas convertidas desde trama de ajedrez.
const DEDITHER_ALPHA := 0.5
## Umbral de alternancia de alfa para detectar trama de ajedrez (1678 ≈ 99,9 %).
const DEDITHER_MIN_ALTERNATION_PCT := 85
## Número aproximado de muestras por eje al detectar la trama.
const DEDITHER_SAMPLE_GRID := 32

## Caché compartida de texturas convertidas desde trama de ajedrez.
## Clave: Vector2i(img_id, loop_period).
static var _dedither_cache := {}
## Caché compartida de texturas derivadas por continuación horizontal (A179).
## Clave: Vector3i(img_id, h_edge, target_width).
static var _edge_cache := {}


## Suelta las texturas derivadas cacheadas.
static func clear_dedither_cache() -> void:
	_dedither_cache.clear()
	_edge_cache.clear()

## Acciones code 142 / 143 sobre las piezas. HIPÓTESIS (el volcado no da el
## nombre): 142 = mostrar, 143 = ocultar. Ver docs/DECISIONES.md, A18b.
const SHOW := true
const HIDE := false

## Frame 9: background -> {pieza: visible} (G225 #2207 y #2208).
const FF1_VISIBILITY := {
	FF.BG_STATE_FF1_OUTSIDE: {
		"hp1.1": HIDE, "hp1.2": HIDE, "hp1.3": HIDE, "hp1.4": HIDE,
		"Level_Parallax_Piece0": SHOW, "Level_Parallax_Piece 1": SHOW,
		"Level_Parallax_Piece 2": SHOW, "Level_Parallax_Piece 3": SHOW,
		"Level_Parallax_Piece 4": SHOW, "Level_Parallax_Piece 5": SHOW,
		"Level_Parallax_Piece 15": SHOW, "Level_Parallax_Piece 16": SHOW,
	},
	FF.BG_STATE_FF1_INSIDE: {
		"hp1.1": SHOW, "hp1.2": SHOW, "hp1.3": SHOW, "hp1.4": SHOW,
		"Level_Parallax_Piece0": HIDE, "Level_Parallax_Piece 1": HIDE,
		"Level_Parallax_Piece 2": HIDE, "Level_Parallax_Piece 3": HIDE,
		"Level_Parallax_Piece 4": HIDE, "Level_Parallax_Piece 5": HIDE,
		"Level_Parallax_Piece 15": HIDE, "Level_Parallax_Piece 16": HIDE,
	},
}

## Frame 10: G222 #2174/#2175 (background 0, iguales en los dos modos), #2176 /
## #2177 (1) y #2178 (2). Esta tabla es la de aspect == 1 (4:3, #2176); en 16:9
## (#2177) se aplica encima FF2_VISIBILITY_16_9.
## Lo que un evento no nombra conserva su visibilidad ("hp1. 2" no sale en
## ninguno y "hp1. 7" no sale en #2178).
const FF2_VISIBILITY := {
	FF.BG_STATE_FF2_OUTSIDE_2: {
		"hp1.1": HIDE, "hp1.2": HIDE, "hp1.3": HIDE, "hp1.4": HIDE,
		"hp1. 3": HIDE, "hp1. 4": HIDE, "hp1. 5": HIDE, "hp1. 6": HIDE,
		"hp1. 7": HIDE, "ff2. 6": HIDE,
		"Level_Parallax_Piece0": SHOW, "Level_Parallax_Piece 1": SHOW,
		"Level_Parallax_Piece 2": SHOW, "Level_Parallax_Piece 3": SHOW,
		"Level_Parallax_Piece 4": SHOW, "Level_Parallax_Piece 5": SHOW,
		"Level_Parallax_Piece 15": SHOW, "Level_Parallax_Piece 16": SHOW,
	},
	FF.BG_STATE_FF2_OUTSIDE: {
		"hp1.1": SHOW, "hp1.2": SHOW, "hp1.3": SHOW, "hp1.4": SHOW,
		"hp1. 3": HIDE, "hp1. 4": HIDE, "hp1. 5": HIDE, "hp1. 6": HIDE,
		"hp1. 7": HIDE, "ff2. 6": SHOW,
		"Level_Parallax_Piece0": HIDE, "Level_Parallax_Piece 1": HIDE,
		"Level_Parallax_Piece 2": HIDE, "Level_Parallax_Piece 3": HIDE,
		"Level_Parallax_Piece 4": HIDE, "Level_Parallax_Piece 5": HIDE,
		"Level_Parallax_Piece 15": HIDE, "Level_Parallax_Piece 16": HIDE,
	},
	FF.BG_STATE_FF2_INSIDE: {
		"hp1.1": HIDE, "hp1.2": HIDE, "hp1.3": HIDE, "hp1.4": HIDE,
		"hp1. 3": SHOW, "hp1. 4": SHOW, "hp1. 5": SHOW, "hp1. 6": SHOW,
		"ff2. 6": HIDE,
		"Level_Parallax_Piece0": HIDE, "Level_Parallax_Piece 1": HIDE,
		"Level_Parallax_Piece 2": HIDE, "Level_Parallax_Piece 3": HIDE,
		"Level_Parallax_Piece 4": HIDE, "Level_Parallax_Piece 5": HIDE,
		"Level_Parallax_Piece 15": HIDE, "Level_Parallax_Piece 16": HIDE,
	},
}


## F10 #2177 (aspect == 0): lo que cambia respecto a #2176.
const FF2_VISIBILITY_16_9 := {
	FF.BG_STATE_FF2_OUTSIDE: {"hp1.2": HIDE, "hp1. 7": SHOW},
}


## Modo de continuación horizontal por pieza (A179/A186) para imágenes
## pensadas para la vista del original sin unión continua entre bordes.
enum HEdge {
	TILE,
	WIDE,
	ONCE,
}

## Continuación horizontal por frame y nombre de objeto (A179/A186).
## Lo que no figura usa HEdge.TILE (mosaico horizontal).
const HORIZONTAL_EDGE := {
	C.FRAME_FINAL_FALL_2: {
		"hp1. 7": {
			"mode": HEdge.WIDE,
			"texture": "res://assets/final_fall/parallax/ff2_islands_wide.png",
		},
		"ff2. 6": {
			"mode": HEdge.ONCE,
		},
	},
}


## Una pieza: parámetros del layout, estado por tick y su sprite.
class Piece:
	var object := ""
	var sprite: Sprite2D = null
	## Textura base (ya sin trama de ajedrez), antes de textura ancha o relleno.
	var base_texture: Texture2D = null
	## ID de imagen del layout (clave de caché para texturas derivadas).
	var img_id := -1
	## Modo de continuación horizontal (HEdge).
	var h_edge := HEdge.TILE
	## Ruta de la textura ancha propia (solo HEdge.WIDE).
	var wide_texture_path := ""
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


## En el orden del layout.
var pieces: Array[Piece] = []
var frame_index := -1
## Grupo 209 del frame 10 (pelea del jefe). Lo activa F10 #1878 al empezar la
## pelea y ningún evento lo desactiva. step() sigue los cambios del jefe de zona
## (level.zone_boss); al reiniciarse la pelea el fondo vuelve a su sitio.
var ff2_group_209_active := false
var _boss_group := false

var _by_name := {}
## Vista para la que están preparadas las cajas (ZERO = sin preparar).
var _prepared_view := Vector2i.ZERO
## "width_px" del layout (0 = sin tope derecho).
var _map_width := 0


## Carga las piezas del layout. Devuelve false (con push_error) si el archivo
## no existe, el schema no es el esperado, no trae "parallax" o el frame no es
## de Final Fall; no deja nada a medias. Una imagen faltante avisa y se omite,
## como en LevelDecor.
func build(layout_path: String, p_frame_index: int) -> bool:
	clear()
	var data: Variant = LevelDataCache.get_json(layout_path)
	if typeof(data) != TYPE_DICTIONARY \
			or int(data.get("schema_version", 0)) != DECOR_SCRIPT.SUPPORTED_SCHEMA \
			or typeof(data.get("parallax")) != TYPE_ARRAY:
		push_error("LevelParallax.build: layout inválido: %s" % layout_path)
		return false
	if p_frame_index != C.FRAME_FINAL_FALL_1 and p_frame_index != C.FRAME_FINAL_FALL_2:
		push_error("LevelParallax.build: frame sin parallax portado: %d" % p_frame_index)
		return false
	frame_index = p_frame_index
	_map_width = int(data.get("width_px", 0))
	z_index = C.PARALLAX_Z_INDEX
	var missing := {}
	for entry: Dictionary in data["parallax"]:
		var img_id := int(entry["image"])
		var tex: Texture2D = LevelDecor.load_shared_texture(img_id)
		if tex != null:
			_add_piece(entry, tex, img_id)
		elif not missing.has(img_id):
			missing[img_id] = true
			push_warning("LevelDecor: falta la imagen %d (%s%d.png)" % [img_id, LevelDecor.IMAGES_DIR, img_id])
	return true


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	pieces.clear()
	_by_name.clear()
	_prepared_view = Vector2i.ZERO
	_map_width = 0
	frame_index = -1
	ff2_group_209_active = false
	_boss_group = false


## Pieza por nombre de objeto del layout; null si no está.
func piece(object: String) -> Piece:
	return _by_name.get(object)


## Un tick: coloca cada pieza según la cámara del nivel y luego aplica la
## visibilidad y la Y animada del valor actual de `background`.
func step(level: Level) -> void:
	if level == null or level.camera == null:
		return
	var view_size := level.camera.screen_size()
	if _prepared_view != view_size:
		_prepare(view_size.x, view_size.y)
	var left := original_left(level.camera.cam_x, view_size.x)
	var top := level.camera.view_y()
	for p in pieces:
		_move(p, left, top)
	_follow_boss(level)
	# G209 va antes que G222 en la lista de eventos (#1899 < #2174).
	if frame_index == C.FRAME_FINAL_FALL_2 and ff2_group_209_active:
		_animate_ff2_boss()
	var background := level.triggers.background_state
	_apply_visibility(background, ScreenMode.aspect_for_width(view_size.x))
	if frame_index == C.FRAME_FINAL_FALL_1:
		_animate_ff1(background)
	else:
		_animate_ff2(background)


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


func _add_piece(entry: Dictionary, tex: Texture2D, img_id: int) -> void:
	var p := Piece.new()
	p.object = str(entry["object"])
	p.loop_period = _vertical_loop_period(p.object)
	var resolved := _resolve_dithered_texture(img_id, tex, p.loop_period)
	var final_tex: Texture2D = resolved["texture"]
	var was_dithered: bool = resolved["dithered"]
	p.base_texture = final_tex
	p.img_id = img_id
	var edge_cfg := _horizontal_edge_config(p.object)
	p.h_edge = int(edge_cfg.get("mode", HEdge.TILE))
	p.wide_texture_path = str(edge_cfg.get("texture", ""))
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
	add_child(s)
	p.sprite = s
	pieces.append(p)
	_by_name[p.object] = p


func _vertical_loop_period(object_name: String) -> int:
	if frame_index == C.FRAME_FINAL_FALL_2 and object_name == "hp1.3":
		return int(C.PARALLAX_FF2_HP1_3_LIMIT)
	return 0


func _horizontal_edge_config(object_name: String) -> Dictionary:
	var frame_edges: Dictionary = HORIZONTAL_EDGE.get(frame_index, {})
	var entry: Variant = frame_edges.get(object_name)
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {"mode": HEdge.TILE}


static func _rgba8_image(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _resolve_dithered_texture(img_id: int, tex: Texture2D, loop_period: int) -> Dictionary:
	var key := Vector2i(img_id, loop_period)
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
	if p.h_edge == HEdge.TILE or p.base_texture == null:
		return
	var base_w := p.base_texture.get_width()
	if p.h_edge == HEdge.WIDE:
		if view_width > base_w:
			var wide_tex := _load_wide_texture(p)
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
	elif p.h_edge == HEdge.ONCE:
		var target_w := maxi(base_w, min_span)
		if target_w > base_w:
			if p._edge_width != target_w:
				var padded := _cached_padded_texture(p, p.base_texture, target_w)
				if padded != null:
					p.sprite.texture = padded
					p._edge_width = target_w
		elif p._edge_width != 0:
			p.sprite.texture = p.base_texture
			p._edge_width = 0
	p.a = p.sprite.texture.get_width()


static func _load_wide_texture(p: Piece) -> Texture2D:
	if p.wide_texture_path == "" or not ResourceLoader.exists(p.wide_texture_path):
		return null
	return ResourceLoader.load(p.wide_texture_path) as Texture2D


static func _cached_padded_texture(p: Piece, source: Texture2D, target_w: int) -> ImageTexture:
	var key := Vector3i(p.img_id, p.h_edge, target_w)
	if _edge_cache.has(key):
		return _edge_cache[key]
	var tex := _build_padded_texture(source, target_w)
	if tex != null:
		_edge_cache[key] = tex
	return tex


func _prepare(view_width: int, view_height: int) -> void:
	var h := original_width(view_width) + C.PARALLAX_VIEW_MARGIN
	for p in pieces:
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


func _move(p: Piece, left: int, top: int) -> void:
	p.f += p.g
	var j := left * p.d + p.f
	var k := top * p.e + p.c
	var x := left + fmod(j - left, float(p.a))
	var y := k + p.alt_y if frame_index == C.FRAME_FINAL_FALL_1 else k - p.alt_y
	p.sprite.position = Vector2(int(x), int(y))


func _apply_visibility(background: int, aspect: ScreenMode.Aspect) -> void:
	var table: Dictionary = FF1_VISIBILITY if frame_index == C.FRAME_FINAL_FALL_1 else FF2_VISIBILITY
	var wanted: Dictionary = table.get(background, {})
	if frame_index == C.FRAME_FINAL_FALL_2 and aspect != ScreenMode.Aspect.ASPECT_4_3:
		wanted = wanted.merged(FF2_VISIBILITY_16_9.get(background, {}), true)
	for object: String in wanted:
		var p := piece(object)
		if p != null:
			p.sprite.visible = wanted[object]


## F9 G225 #2209 y #2210.
func _animate_ff1(background: int) -> void:
	var p := piece("hp1.3")
	if p == null:
		return
	if background == FF.BG_STATE_FF1_INSIDE:
		p.alt_z += C.PARALLAX_FF1_HP1_3_Z_STEP
		p.alt_y += C.PARALLAX_FF1_HP1_3_STEP
	if p.alt_z > C.PARALLAX_FF1_HP1_3_Z_LIMIT:
		p.alt_y = 0.0
		p.alt_z = 0


## Grupo 209 según el jefe (#1878); solo actúa cuando cambia.
func _follow_boss(level: Level) -> void:
	var active: bool = level.zone_boss != null and level.zone_boss.get("group_209_active") == true
	if active == _boss_group:
		return
	_boss_group = active
	ff2_group_209_active = active
	var p := piece("ff2. 6")
	if not active and p != null:
		p.alt_y = 0.0


## F10 G209 #1899.
func _animate_ff2_boss() -> void:
	var p := piece("ff2. 6")
	if p != null and p.alt_y > C.PARALLAX_FF2_FF2__6_LIMIT:
		p.alt_y += C.PARALLAX_FF2_FF2__6_STEP


## F10 G222 #2179-#2185, en el orden de los eventos.
func _animate_ff2(background: int) -> void:
	if background == FF.BG_STATE_FF2_OUTSIDE:
		_add_y("hp1.3", C.PARALLAX_FF2_HP1_3_STEP)
		_add_y("hp1.2", C.PARALLAX_FF2_HP1_2_STEP)
		_add_y("hp1.1", C.PARALLAX_FF2_HP1_1_STEP)
		_add_y("hp1. 2", C.PARALLAX_FF2_HP1__2_STEP)
		_add_y("hp1. 7", C.PARALLAX_FF2_HP1__7_STEP)
	var p := piece("hp1.3")
	if p != null and p.alt_y >= C.PARALLAX_FF2_HP1_3_LIMIT:
		p.alt_y = 0.0
	p = piece("hp1.2")
	if p != null and p.alt_y <= C.PARALLAX_FF2_HP1_2_LIMIT:
		p.alt_y = 0.0
		var twin := piece("hp1. 7")
		if twin != null:
			twin.alt_y = 0.0
	p = piece("hp1.1")
	if p != null and p.alt_y <= C.PARALLAX_FF2_HP1_1_LIMIT:
		p.alt_y = 0.0
	p = piece("hp1. 2")
	if p != null and p.alt_y <= C.PARALLAX_FF2_HP1__2_LIMIT:
		p.alt_y = 0.0
	p = piece("hp1. 4")
	if p == null:
		return
	if background == FF.BG_STATE_FF2_INSIDE:
		p.alt_z += C.PARALLAX_FF2_HP1__4_Z_STEP
		p.alt_y += C.PARALLAX_FF2_HP1__4_STEP
	if p.alt_z > C.PARALLAX_FF2_HP1__4_Z_LIMIT:
		p.alt_y = 0.0
		p.alt_z = 0


func _add_y(object: String, amount: float) -> void:
	var p := piece(object)
	if p != null:
		p.alt_y += amount
