class_name LevelDecor
extends Node2D
## Decorado de un acto (A13): un Sprite2D por entrada de "decor" del layout
## armado en tiempo de carga. Las imágenes salen de la carpeta de datos del
## layout (images_source_of).
##
## Posición (entrega B2, Tarea 4, "Semántica de coordenadas"):
## - Backdrop y Quick Backdrop: (x, y) es la ESQUINA SUPERIOR IZQUIERDA; Fusion
##   ignora el hotspot en los Backdrops.
## - Active (geometría estática del decorado): (x, y) es el HOTSPOT; la esquina
##   de dibujo es (x - hotspot_x, y - hotspot_y), con el hotspot del manifiesto.
## Quick Backdrop: la imagen se repite ("motif") dentro de width x height.
## Dentro de cada capa se dibuja por "draw_order" (A29), no por el orden del
## array del layout, que va por (capa, y, x).
##
## Capas del layout dibujadas: 0 Low, 1 Middle, 2 MiddleFront, 3 High. Cada
## capa es un nodo hijo con su z_index; el jugador (z 0) queda entre
## MiddleFront (-1) y High (+1). Las capas con exported=false no se dibujan.
## 4 Composition solo lleva decorado (z 2) y su nodo se crea si tiene alguno.
## Sin nodos de física. La cámara del nivel ya se mueve en píxeles enteros.
## Pendiente: ink effects. El parallax lo dibuja level_parallax.gd.

const SUPPORTED_SCHEMA := 1

## Capas del layout resueltas por nombre (docs/DECISIONES.md:158). El jugador
## y sus objetos usan z_index 0.
# ESTIMADO: el orden jugador/capas no consta en la entrega; en Fusion una
# capa posterior se dibuja encima, y "Level (High) Layer" tapa al jugador.
const LAYER_SPEC := {
	"Level (Low) Layer": {"name": "Low", "z": -3},
	"Level (Middle) Layer": {"name": "Middle", "z": -2},
	"Level (MiddleFront) Layer": {"name": "MiddleFront", "z": -1},
	"Level (High) Layer": {"name": "High", "z": 1},
}
## Capas que solo cuentan para el decorado: va encima de High, como en el orden
## de capas de Fusion. Sus objetos siguen en la z del jugador (no entran en
## LAYER_SPEC, que también ordena los objetos).
const DECOR_ONLY_LAYER_SPEC := {
	"Object Composition Layer": {"name": "Composition", "z": 2},
}

var layer_nodes := {}
var sprite_count := 0
var sprites_by_layer := {}
var background_color := Color.BLACK
var background: ColorRect = null
## Cuántos .png se cargaron del disco (una vez por id).
var texture_loads := 0
## Cuántos avisos se emitieron por ids de imagen faltantes (una vez por id).
var missing_warnings := 0

## Carpeta de datos del layout armado.
var _assets_dir := ""
var _textures := {}
var _missing := {}
var _warned_layers := {}
var _hotspots: Variant = null
var _pending_decor: Array = []
var _pending_index := 0
var _pending_unknown_layers := {}
var _preload: TexturePreload = null
var _waiting_texture := false

## Caché compartida entre reinicios y cambios de acto (A137).
static var _shared_textures: Dictionary = {}
static var _shared_missing: Dictionary = {}
static var _shared_sorted_decor: Dictionary = {}


## Vacía la caché compartida de texturas y listas ordenadas (pruebas y medidas).
static func clear_shared_cache() -> void:
	_shared_textures.clear()
	_shared_missing.clear()
	_shared_sorted_decor.clear()


## Carpeta de la que salen las imágenes y animaciones de un layout: la de sus
## datos o, si no trae manifiesto propio (layouts inventados), la del arte común.
static func images_source_of(layout_path: String) -> String:
	var dir := ZoneRules.assets_dir_of(layout_path)
	if FileAccess.file_exists(ZoneRules.manifest_of(dir)):
		return dir
	return PlayerAnimationData.SHARED_DIR


## Carga (y retiene en caché) la textura de una imagen de decorado/parallax de
## la carpeta de datos assets_dir. La caché va por ruta: dos zonas no se mezclan.
static func load_shared_texture(id: int, assets_dir: String) -> Texture2D:
	var path := image_path(id, assets_dir)
	if _shared_textures.has(path):
		return _shared_textures[path]
	if _shared_missing.has(path):
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		_shared_missing[path] = true
		return null
	_shared_textures[path] = tex
	return tex


static func image_path(id: int, assets_dir: String) -> String:
	return ZoneRules.images_dir_of(assets_dir).path_join("%d.png" % id)


## Rutas de las texturas visibles que usará el decorado de un layout y aún no
## están en la caché compartida.
static func texture_paths_for(layout_path: String) -> Array[String]:
	var out: Array[String] = []
	var data: Variant = LevelDataCache.get_json(layout_path)
	if typeof(data) != TYPE_DICTIONARY or not data.has("decor"):
		return out
	var dir := images_source_of(layout_path)
	var exported_layers := {}
	for l in data.get("layers", []):
		if not bool(l.get("exported", false)):
			continue
		var lname := str(l.get("name", ""))
		if LAYER_SPEC.has(lname) or DECOR_ONLY_LAYER_SPEC.has(lname):
			exported_layers[int(l["index"])] = true
	var seen := {}
	for e: Dictionary in data["decor"]:
		if not bool(e.get("visible_at_start", true)):
			continue
		if not exported_layers.has(int(e["layer"])):
			continue
		var path := image_path(int(e["image"]), dir)
		if seen.has(path) or _shared_textures.has(path) or _shared_missing.has(path):
			continue
		seen[path] = true
		out.append(path)
	return out


## Conecta la cola de precarga en hilo para step_build() / finish_build().
func set_texture_preload(queue: TexturePreload) -> void:
	_preload = queue


## Encola en queue las imágenes del decorado que falten por cargar.
func enqueue_textures(layout_path: String, queue: TexturePreload) -> void:
	if queue == null:
		return
	var paths := texture_paths_for(layout_path)
	if not paths.is_empty():
		queue.enqueue(paths)


## Arma el decorado desde el layout de una vez. Devuelve false (con push_error)
## si el archivo no existe o el schema no es el esperado; no deja nada a medias.
func build(layout_path: String) -> bool:
	if not begin_build(layout_path):
		return false
	finish_build()
	return true


## Prepara el decorado (fondo, capas y cola ordenada en draw_order) sin crear
## todavía los sprites, para poder repartirlos en varios fotogramas con
## step_build() detrás de la tarjeta de acto (A137).
func begin_build(layout_path: String) -> bool:
	clear()
	var dir := images_source_of(layout_path)
	if dir != _assets_dir:
		_assets_dir = dir
		_textures.clear()
		_missing.clear()
		_hotspots = null
	var data: Variant = LevelDataCache.get_json(layout_path)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("schema_version", 0)) != SUPPORTED_SCHEMA \
			or not data.has("decor"):
		push_error("LevelDecor.build: layout inválido: %s" % layout_path)
		return false
	var bg: Array = data.get("background_color", [0, 0, 0])
	background_color = Color8(int(bg[0]), int(bg[1]), int(bg[2]))
	_make_background()
	_pending_unknown_layers = {}
	for l in data.get("layers", []):
		if not bool(l.get("exported", false)):
			continue
		var idx := int(l["index"])
		var lname := str(l.get("name", ""))
		var spec: Variant = LAYER_SPEC.get(lname)
		if DECOR_ONLY_LAYER_SPEC.has(lname):
			if not data["decor"].any(func(e: Dictionary) -> bool: return int(e["layer"]) == idx):
				continue
			spec = DECOR_ONLY_LAYER_SPEC[lname]
		if spec == null:
			_pending_unknown_layers[idx] = lname
			continue
		var n := Node2D.new()
		n.name = spec["name"]
		n.z_index = int(spec["z"])
		add_child(n)
		layer_nodes[idx] = n
		sprites_by_layer[idx] = 0
	if LevelDataCache.is_cacheable(layout_path) and _shared_sorted_decor.has(layout_path):
		_pending_decor = _shared_sorted_decor[layout_path]
	else:
		_pending_decor = _in_draw_order(data["decor"])
		if LevelDataCache.is_cacheable(layout_path):
			_shared_sorted_decor[layout_path] = _pending_decor
	_pending_index = 0
	if _preload != null:
		enqueue_textures(layout_path, _preload)
	return true


## Crea un lote de sprites pendientes hasta agotar budget_usec o max_items.
## Devuelve true cuando ya no quedan sprites por montar.
func step_build(budget_usec: int = 4000, max_items: int = 128) -> bool:
	var total := _pending_decor.size()
	if _pending_index >= total:
		_pending_decor = []
		_pending_unknown_layers = {}
		return true
	if _preload != null:
		_preload.poll()
	var t0 := Time.get_ticks_usec()
	var done := 0
	while _pending_index < total:
		var prev_index := _pending_index
		var e: Dictionary = _pending_decor[_pending_index]
		_pending_index += 1
		var idx := int(e["layer"])
		if not layer_nodes.has(idx):
			if _pending_unknown_layers.has(idx) and not _warned_layers.has(idx):
				_warned_layers[idx] = true
				push_warning("LevelDecor: capa desconocida '%s' (índice %d); no se dibuja" % [_pending_unknown_layers[idx], idx])
		else:
			var s := _make_sprite(e, budget_usec > 0)
			if _waiting_texture:
				_waiting_texture = false
				_pending_index = prev_index
				return false
			if s != null:
				layer_nodes[idx].add_child(s)
				sprites_by_layer[idx] += 1
				sprite_count += 1
		done += 1
		if max_items > 0 and done >= max_items:
			break
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			break
	if _pending_index >= total:
		_pending_decor = []
		_pending_unknown_layers = {}
		return true
	return false


## Termina de crear todos los sprites pendientes de una vez.
func finish_build() -> void:
	while _pending_index < _pending_decor.size():
		step_build(0, _pending_decor.size())
	_pending_decor = []
	_pending_unknown_layers = {}


## Entradas de "decor" de atrás hacia delante: por "draw_order" (el orden de
## instancia del .mfa, B8). A igual valor, o sin él, manda el orden del array.
static func _in_draw_order(decor: Array) -> Array:
	var keys := []
	for i in decor.size():
		keys.append([int(decor[i].get("draw_order", i)), i])
	keys.sort()
	return keys.map(func(k: Array) -> Dictionary: return decor[k[1]])


## Rectángulo de mundo que cubre un sprite del decorado.
static func sprite_rect(s: Sprite2D) -> Rect2:
	var size := s.region_rect.size if s.region_enabled else s.texture.get_size()
	return Rect2(s.position, size)


## Nodo hueco de la capa, colocado justo antes (detrás en pantalla) de la primera
## pieza maciza que toca root: lo que se cuelgue de él queda delante del decorado
## anterior y detrás de esa pieza. null si ninguna la toca. Con el decorado a
## medio montar solo mira las piezas ya creadas. Varios objetos de una misma
## pieza comparten hueco.
func slot_before_cover(layer: int, root: Rect2i) -> Node2D:
	var node: Node2D = layer_nodes.get(layer)
	if node == null:
		return null
	for piece: Node in node.get_children():
		if not (piece is Sprite2D and piece.has_meta("solid") and sprite_rect(piece).intersects(Rect2(root))):
			continue
		if not piece.has_meta("slot"):
			var slot := Node2D.new()
			node.add_child(slot)
			node.move_child(slot, piece.get_index())
			piece.set_meta("slot", slot)
		return piece.get_meta("slot")
	return null


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	layer_nodes.clear()
	sprites_by_layer.clear()
	_warned_layers.clear()
	_pending_decor = []
	_pending_index = 0
	_pending_unknown_layers = {}
	_waiting_texture = false
	sprite_count = 0
	background = null


func _make_background() -> void:
	var cl := CanvasLayer.new()
	cl.name = "Background"
	cl.layer = -100
	background = ColorRect.new()
	background.color = background_color
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(background)
	add_child(cl)


func _make_sprite(e: Dictionary, non_blocking: bool = false) -> Sprite2D:
	if not bool(e.get("visible_at_start", true)):
		return null
	var id := int(e["image"])
	var tex := _texture(id, non_blocking)
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.centered = false
	s.texture = tex
	s.set_meta("image", id)
	s.set_meta("draw_order", int(e.get("draw_order", -1)))
	if bool(e.get("in_collision", false)):
		s.set_meta("solid", true)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pos := Vector2i(int(e["x"]), int(e["y"]))
	if e["type"] == "Active":
		pos -= _hotspot(id)
	s.position = Vector2(pos)
	var q: Variant = e.get("quick")
	if typeof(q) == TYPE_DICTIONARY:
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, int(q["width"]), int(q["height"]))
	return s


func _texture(id: int, non_blocking: bool = false) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	if _missing.has(id):
		return null
	var path := image_path(id, _assets_dir)
	var tex: Texture2D = null
	if _shared_textures.has(path):
		tex = _shared_textures[path]
	elif _shared_missing.has(path):
		_missing[id] = true
		missing_warnings += 1
		push_warning("LevelDecor: falta la imagen %d (%s)" % [id, path])
		return null
	elif _preload != null:
		if _preload.is_loaded(path):
			tex = _preload.get_texture(path)
			_shared_textures[path] = tex
		elif _preload.is_failed(path):
			_shared_missing[path] = true
		elif non_blocking:
			_waiting_texture = true
			return null
		else:
			tex = _preload.wait_for(path)
			if tex != null:
				_shared_textures[path] = tex
			else:
				_shared_missing[path] = true
	else:
		tex = load_shared_texture(id, _assets_dir)
	if tex == null:
		_missing[id] = true
		missing_warnings += 1
		push_warning("LevelDecor: falta la imagen %d (%s)" % [id, path])
		return null
	texture_loads += 1
	_textures[id] = tex
	return tex


func _hotspot(id: int) -> Vector2i:
	if _hotspots == null:
		var m: Variant = LevelDataCache.get_json(ZoneRules.manifest_of(_assets_dir))
		_hotspots = m["images"] if typeof(m) == TYPE_DICTIONARY else {}
	var img: Variant = _hotspots.get(str(id))
	if typeof(img) != TYPE_DICTIONARY:
		return Vector2i.ZERO
	var h: Array = img["hotspot"]
	return Vector2i(int(h[0]), int(h[1]))
