class_name LevelDecor
extends Node2D
## Decorado de un acto (A13): un Sprite2D por entrada de "decor" del layout
## (port/assets/final_fall/layout/actN.json), armado en tiempo de carga.
##
## Posición (entrega B2, Tarea 4, "Semántica de coordenadas"):
## - Backdrop y Quick Backdrop: (x, y) es la ESQUINA SUPERIOR IZQUIERDA; Fusion
##   ignora el hotspot en los Backdrops.
## - Active (geometría estática del decorado): (x, y) es el HOTSPOT; la esquina
##   de dibujo es (x - hotspot_x, y - hotspot_y), con el hotspot del manifiesto.
## Quick Backdrop: la imagen se repite ("motif") dentro de width x height.
##
## Capas del layout dibujadas: 0 Low, 1 Middle, 2 MiddleFront, 3 High. Cada
## capa es un nodo hijo con su z_index; el jugador (z 0) queda entre
## MiddleFront (-1) y High (+1). Las capas con exported=false no se dibujan.
## Sin nodos de física. La cámara del nivel ya se mueve en píxeles enteros.
## Pendiente: parallax (layout "skipped", reason "parallax"), ink effects.

const IMAGES_DIR := "res://assets/final_fall/images/"
const MANIFEST := "res://assets/final_fall/images/manifest.json"
const SUPPORTED_SCHEMA := 1

## z_index de cada capa del layout. El jugador y sus objetos usan 0.
# ESTIMADO: el orden jugador/capas no consta en la entrega; en Fusion una
# capa posterior se dibuja encima, y "Level (High) Layer" tapa al jugador.
const LAYER_Z := {0: -3, 1: -2, 2: -1, 3: 1}
const LAYER_NAMES := {0: "Low", 1: "Middle", 2: "MiddleFront", 3: "High"}

var layer_nodes := {}
var sprite_count := 0
var sprites_by_layer := {}
var background_color := Color.BLACK
var background: ColorRect = null
## Cuántos .png se cargaron del disco (una vez por id).
var texture_loads := 0

var _textures := {}
var _missing := {}
var _hotspots: Variant = null


## Arma el decorado desde el layout. Devuelve false (con push_error) si el
## archivo no existe o el schema no es el esperado; no deja nada a medias.
func build(layout_path: String) -> bool:
	clear()
	var text := FileAccess.get_file_as_string(layout_path)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("schema_version", 0)) != SUPPORTED_SCHEMA \
			or not data.has("decor"):
		push_error("LevelDecor.build: layout inválido: %s" % layout_path)
		return false
	var bg: Array = data.get("background_color", [0, 0, 0])
	background_color = Color8(int(bg[0]), int(bg[1]), int(bg[2]))
	_make_background()
	var exported := {}
	for l in data.get("layers", []):
		exported[int(l["index"])] = bool(l.get("exported", true))
	for idx in LAYER_Z:
		if not exported.get(idx, true):
			continue
		var n := Node2D.new()
		n.name = LAYER_NAMES[idx]
		n.z_index = LAYER_Z[idx]
		add_child(n)
		layer_nodes[idx] = n
		sprites_by_layer[idx] = 0
	for e in data["decor"]:
		var idx := int(e["layer"])
		if not layer_nodes.has(idx):
			continue
		var s := _make_sprite(e)
		if s == null:
			continue
		layer_nodes[idx].add_child(s)
		sprites_by_layer[idx] += 1
		sprite_count += 1
	return true


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	layer_nodes.clear()
	sprites_by_layer.clear()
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


func _make_sprite(e: Dictionary) -> Sprite2D:
	var id := int(e["image"])
	var tex := _texture(id)
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.centered = false
	s.texture = tex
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


func _texture(id: int) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	if _missing.has(id):
		return null
	var path := IMAGES_DIR + "%d.png" % id
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		_missing[id] = true
		push_warning("LevelDecor: falta la imagen %d (%s)" % [id, path])
		return null
	texture_loads += 1
	_textures[id] = tex
	return tex


func _hotspot(id: int) -> Vector2i:
	if _hotspots == null:
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		_hotspots = m["images"] if typeof(m) == TYPE_DICTIONARY else {}
	var img: Variant = _hotspots.get(str(id))
	if typeof(img) != TYPE_DICTIONARY:
		return Vector2i.ZERO
	var h: Array = img["hotspot"]
	return Vector2i(int(h[0]), int(h[1]))
