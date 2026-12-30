extends RefCounted
## A534: el dibujo de un acto como imagen, para compararlo con su colisión.
## Compone las piezas del decorado de la layout (capas Low a High) en el
## rectángulo pedido, con la misma colocación que LevelDecor.

var _decor: Array = []
var _hotspots := {}
var _dir := ""
var _images := {}


func _init(layout_path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
	_dir = layout_path.get_base_dir().get_base_dir()
	var manifest: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(ZoneRules.manifest_of(_dir)))
	for id: String in manifest.images:
		var h: Array = manifest.images[id].hotspot
		_hotspots[int(id)] = Vector2i(int(h[0]), int(h[1]))
	var keys := []
	for i in data.decor.size():
		var e: Dictionary = data.decor[i]
		if e.get("visible_at_start", true) and int(e.layer) <= 3:
			keys.append([int(e.layer), int(e.get("draw_order", i)), i])
	keys.sort()
	for k: Array in keys:
		_decor.append(data.decor[k[2]])


## Imagen RGBA del rectángulo (píxeles del nivel). Con only_solid, solo las
## piezas que aportaron colisión; si no, todo menos los rellenos repetidos sin
## colisión (fondos, que taparían cualquier borde).
func compose(rect: Rect2i, only_solid := false) -> Image:
	var out := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
	for e: Dictionary in _decor:
		var solid: bool = e.get("in_collision", false)
		if not solid and (only_solid or typeof(e.get("quick")) == TYPE_DICTIONARY):
			continue
		var img := _image(int(e.image))
		var at := Vector2i(int(e.x), int(e.y))
		if e.type == "Active":
			at -= _hotspots.get(int(e.image), Vector2i.ZERO)
		var q: Variant = e.get("quick")
		var size := img.get_size()
		if typeof(q) == TYPE_DICTIONARY:
			size = Vector2i(int(q.width), int(q.height))
		var area := Rect2i(at, size).intersection(rect)
		if not area.has_area():
			continue
		var tw := img.get_width()
		var th := img.get_height()
		var ty := at.y + floori(float(area.position.y - at.y) / th) * th
		while ty < area.end.y:
			var tx := at.x + floori(float(area.position.x - at.x) / tw) * tw
			while tx < area.end.x:
				var part := Rect2i(tx, ty, tw, th).intersection(area)
				if part.has_area():
					out.blend_rect(img, Rect2i(part.position - Vector2i(tx, ty), part.size),
							part.position - rect.position)
				tx += tw
			ty += th
	return out


func _image(id: int) -> Image:
	if not _images.has(id):
		var texture: Texture2D = load(LevelDecor.image_path(id, _dir))
		var img := texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_images[id] = img
	return _images[id]
