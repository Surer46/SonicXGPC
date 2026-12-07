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
## Pendiente: ink effects. El parallax lo dibuja level_parallax.gd.

const IMAGES_DIR := "res://assets/final_fall/images/"
const MANIFEST := "res://assets/final_fall/images/manifest.json"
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

## Orden de dibujo entre follaje y césped (A25, DECISIONES.md).
## El layout viene ordenado por (capa, y, x) y no conserva el orden de instancia
## del .mfa, así que un arbusto con "y" mayor que la del césped quedaba delante.
## En el original el césped tapa la base del follaje.
## Follaje que nace del suelo: arbusto, laderas de hojas y flores.
const GROUND_FOLIAGE := [851, 861, 1076, 1078, 1079, 1081, 1919, 2372, 2573, 2574, 6352]
## Piezas con césped: se dibujan delante del follaje que se solapa con ellas.
## La tierra sin césped no está: el follaje va delante de los rellenos.
const GRASS_PIECES := [52, 63, 67, 128, 289, 656, 751, 831, 858, 911, 1724, 1746, 2121, 2122,
	2253, 2285, 2330, 2378, 2473, 2475, 2480, 2481, 2489, 2494, 2555, 2558, 2559, 2562, 2579,
	4369, 6353, 6361, 8662, 9624, 9822, 9854, 9855]
## Rellenos de tierra: un follaje dibujado delante de uno de ellos (y de un
## césped anterior) no se mueve, porque quedaría escondido detrás del relleno.
const DIRT_FILLS := [61, 120, 125, 1959]

var layer_nodes := {}
var sprite_count := 0
var sprites_by_layer := {}
var background_color := Color.BLACK
var background: ColorRect = null
## Cuántos .png se cargaron del disco (una vez por id).
var texture_loads := 0
## Cuántos avisos se emitieron por ids de imagen faltantes (una vez por id).
var missing_warnings := 0

var _textures := {}
var _missing := {}
var _warned_layers := {}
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
	var unknown_layers := {}
	for l in data.get("layers", []):
		if not bool(l.get("exported", false)):
			continue
		var idx := int(l["index"])
		var lname := str(l.get("name", ""))
		if not LAYER_SPEC.has(lname):
			unknown_layers[idx] = lname
			continue
		var spec: Dictionary = LAYER_SPEC[lname]
		var n := Node2D.new()
		n.name = spec["name"]
		n.z_index = int(spec["z"])
		add_child(n)
		layer_nodes[idx] = n
		sprites_by_layer[idx] = 0
	for e in data["decor"]:
		var idx := int(e["layer"])
		if not layer_nodes.has(idx):
			if unknown_layers.has(idx) and not _warned_layers.has(idx):
				_warned_layers[idx] = true
				push_warning("LevelDecor: capa desconocida '%s' (índice %d); no se dibuja" % [unknown_layers[idx], idx])
			continue
		var s := _make_sprite(e)
		if s == null:
			continue
		layer_nodes[idx].add_child(s)
		sprites_by_layer[idx] += 1
		sprite_count += 1
	for n: Node2D in layer_nodes.values():
		_put_foliage_behind_grass(n)
	return true


## Mueve cada pieza de follaje justo antes de la primera pieza con césped de su
## capa que se dibuja antes y se solapa con ella.
func _put_foliage_behind_grass(layer: Node2D) -> void:
	var grass: Array[Sprite2D] = []
	var foliage: Array[Sprite2D] = []
	for s: Sprite2D in layer.get_children():
		var id: int = s.get_meta("image")
		if GRASS_PIECES.has(id):
			grass.append(s)
		elif GROUND_FOLIAGE.has(id):
			foliage.append(s)
	for f in foliage:
		var rect := sprite_rect(f)
		for g in grass:
			# grass está en orden de dibujo: pasado f ya no hay nada que mover.
			if g.get_index() > f.get_index():
				break
			if sprite_rect(g).intersects(rect):
				if not _has_dirt_fill_between(layer, g.get_index(), f):
					layer.move_child(f, g.get_index())
				break


func _has_dirt_fill_between(layer: Node2D, from: int, f: Sprite2D) -> bool:
	var rect := sprite_rect(f)
	for i in range(from + 1, f.get_index()):
		var s: Sprite2D = layer.get_child(i)
		if DIRT_FILLS.has(s.get_meta("image")) and sprite_rect(s).intersects(rect):
			return true
	return false


## Rectángulo de mundo que cubre un sprite del decorado.
static func sprite_rect(s: Sprite2D) -> Rect2:
	var size := s.region_rect.size if s.region_enabled else s.texture.get_size()
	return Rect2(s.position, size)


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	layer_nodes.clear()
	sprites_by_layer.clear()
	_warned_layers.clear()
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
	s.set_meta("image", id)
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
		missing_warnings += 1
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
