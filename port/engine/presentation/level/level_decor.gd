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
## Estado de un sprite Active animado del decorado (A554).
class AnimItem:
	extends RefCounted
	var sprite: Sprite2D = null
	var dir: PlayerAnimationData.Direction = null
	var px := 0
	var py := 0
	var reach := 0
	var frame := 0
	var drawn_frame := 0
	var accumulator := 0
	var loops := 0
	var finished := false
	var advanced_at := 0
	var vis := true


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
var _has_animations := false
var _anim_data := {}
var _anim_reach := {}
var _anim_items: Array[AnimItem] = []
var _anim_pass := 0
## Cambios de decorado pedidos por la zona (A613).
var _edit_source: ZoneObject = null
var _edit_searched := false
var _edit_version := 0
var _added_sprites: Array[Sprite2D] = []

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
	_has_animations = FileAccess.file_exists(_animations_path())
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
	return Rect2(s.position + s.offset, size)


## Nodo hueco de la capa, colocado justo antes (detrás en pantalla) de la primera
## pieza maciza que toca root: lo que se cuelgue de él queda delante del decorado
## anterior y detrás de esa pieza. null si ninguna la toca. Si se indica clear,
## se prefiere una pieza que no lo tape (la primera que toca root queda de
## respaldo si todas tocan clear). Con el decorado a medio montar solo mira las
## piezas ya creadas. Varios objetos de una misma pieza comparten hueco.
func slot_before_cover(layer: int, root: Rect2i, clear: Rect2i = Rect2i()) -> Node2D:
	var node: Node2D = layer_nodes.get(layer)
	if node == null:
		return null
	var root_f := Rect2(root)
	var has_clear := clear.size.x > 0 and clear.size.y > 0
	var clear_f := Rect2(clear)
	var chosen: Sprite2D = null
	var fallback: Sprite2D = null
	for piece: Node in node.get_children():
		if not (piece is Sprite2D and piece.has_meta("solid")):
			continue
		var rect := sprite_rect(piece)
		if not rect.intersects(root_f):
			continue
		if not has_clear or not rect.intersects(clear_f):
			chosen = piece
			break
		if fallback == null:
			fallback = piece
	var target: Sprite2D = chosen if chosen != null else fallback
	if target == null:
		return null
	if not target.has_meta("slot"):
		var slot := Node2D.new()
		node.add_child(slot)
		node.move_child(slot, target.get_index())
		target.set_meta("slot", slot)
	return target.get_meta("slot")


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
	_anim_data.clear()
	_anim_reach.clear()
	_anim_items.clear()
	_anim_pass = 0
	_edit_source = null
	_edit_searched = false
	_edit_version = 0
	_added_sprites.clear()
	sprite_count = 0
	background = null


## Cantidad de sprites Active del decorado con animación (>1 cuadro y velocidad >0).
func animated_count() -> int:
	return _anim_items.size()


## Avanza los sprites animados del decorado dentro de near_rect (A554).
## Fuera de la vista no se avanza ni se cambia textura; al volver recupera fase.
func tick(near_rect: Rect2i, do_culling: bool = true) -> void:
	_sync_edits()
	if _anim_items.is_empty():
		return
	_anim_pass += 1
	var nx0 := near_rect.position.x
	var nx1 := near_rect.end.x
	var ny0 := near_rect.position.y
	var ny1 := near_rect.end.y
	for a: AnimItem in _anim_items:
		if do_culling and (a.px < nx0 - a.reach or a.px >= nx1 + a.reach \
				or a.py < ny0 - a.reach or a.py >= ny1 + a.reach):
			if a.vis:
				a.vis = false
				a.sprite.visible = false
			continue
		if not a.vis:
			a.vis = true
			a.sprite.visible = true
		if not a.finished:
			var dt := _anim_pass - a.advanced_at
			if dt > 0:
				_advance_anim(a, dt)
		a.advanced_at = _anim_pass
		if a.frame != a.drawn_frame:
			a.drawn_frame = a.frame
			a.sprite.texture = a.dir.textures[a.frame]
			a.sprite.offset = Vector2(-a.dir.hotspots[a.frame])


## A613: un objeto de la zona puede pedir cambios en el decorado con
## decor_version, hidden_decor() (por "draw_order") y added_decor() (entradas como
## las de "decor"). Solo se toca algo cuando cambia su versión.
func _sync_edits() -> void:
	if not _edit_searched:
		var level: Level = get_parent().get("level") if get_parent() != null else null
		if level == null or not _pending_decor.is_empty():
			return
		_edit_searched = true
		for o: ZoneObject in level.zone_objects:
			if o.has_method("added_decor"):
				_edit_source = o
	if _edit_source == null:
		return
	var version: int = _edit_source.get("decor_version")
	if version == _edit_version:
		return
	_edit_version = version
	_apply_edits(_edit_source.call("hidden_decor"), _edit_source.call("added_decor"))


func _apply_edits(hidden: Array, added: Array) -> void:
	for s: Sprite2D in _added_sprites:
		s.free()
	_added_sprites.clear()
	for node: Node2D in layer_nodes.values():
		for piece: Node in node.get_children():
			if piece is Sprite2D:
				piece.visible = not hidden.has(piece.get_meta("draw_order"))
	for e: Dictionary in added:
		var s := _make_sprite(e)
		if s != null and layer_nodes.has(int(e["layer"])):
			layer_nodes[int(e["layer"])].add_child(s)
			_added_sprites.append(s)


func _advance_anim(a: AnimItem, ticks: int) -> void:
	var d := a.dir
	var count := d.frame_count()
	if count <= 1 or d.speed <= 0:
		return
	a.accumulator += clampi(d.speed, 0, PlayerAnimator.SPEED_MAX) * ticks
	var steps := a.accumulator / PlayerAnimator.FRAME_STEP
	a.accumulator %= PlayerAnimator.FRAME_STEP
	if steps == 0:
		return
	var back := clampi(d.repeat_frame, 0, count - 1)
	var target := a.frame + steps
	if target < count:
		a.frame = target
		return
	var over := target - count
	var cycle := count - back
	if d.repeat > 0:
		a.loops += 1 + over / cycle
		if a.loops >= d.repeat:
			a.finished = true
			a.accumulator = 0
			a.frame = count - 1
			return
	a.frame = back + over % cycle


func _animations_path() -> String:
	return _assets_dir.path_join("animations.json")


func _anim_for_handle(handle: int) -> PlayerAnimationData.Direction:
	if handle < 0 or not _has_animations:
		return null
	if _anim_data.has(handle):
		return _anim_data[handle]
	var data := PlayerAnimationData.for_object(handle, _animations_path(),
			ZoneRules.manifest_of(_assets_dir))
	var chosen: PlayerAnimationData.Direction = null
	var reach := 0
	if data != null:
		var indices := data.animation_indices()
		if not indices.is_empty():
			var anim_idx := 0 if data.has_animation(0) else int(indices[0])
			var d := data.get_direction(anim_idx, 0)
			if d == null:
				var dirs := data.directions(anim_idx)
				if not dirs.is_empty():
					d = data.get_direction(anim_idx, int(dirs[0]))
			if d != null and d.frame_count() > 1 and d.speed > 0:
				chosen = d
				for i in d.frame_count():
					var h := d.hotspots[i]
					var sz := Vector2i(d.textures[i].get_size())
					reach = maxi(reach, maxi(maxi(absi(h.x), absi(sz.x - h.x)),
							maxi(absi(h.y), absi(sz.y - h.y))))
	_anim_data[handle] = chosen
	_anim_reach[handle] = reach
	return chosen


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
		var d := _anim_for_handle(int(e.get("object_handle", -1)))
		if d != null:
			s.texture = d.textures[0]
			s.offset = Vector2(-d.hotspots[0])
			s.position = Vector2(pos)
			var item := AnimItem.new()
			item.sprite = s
			item.dir = d
			item.px = pos.x
			item.py = pos.y
			item.reach = int(_anim_reach.get(int(e.get("object_handle", -1)), 0))
			_anim_items.append(item)
		else:
			pos -= _hotspot(id)
			s.position = Vector2(pos)
	else:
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
