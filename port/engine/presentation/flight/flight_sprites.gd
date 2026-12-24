class_name FlightSprites
extends RefCounted
## Sprites y animaciones que comparten las vistas de vuelo (jefe y peligros).

## Acumulador que hace avanzar una imagen.
const FRAME_STEP := 100


## {textures, hotspots, speed, loop} de una animación; vacío si falta una imagen.
static func load_anim(assets: FlightSceneAssets, raw: Dictionary, default_speed: int) -> Dictionary:
	if raw.is_empty():
		return {}
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2i] = []
	for img_id in raw.get("frames", []):
		var tex := assets.load_image_texture(int(img_id))
		if tex == null:
			return {}
		textures.append(tex)
		hotspots.append(assets.image_hotspot(int(img_id)))
	if textures.is_empty():
		return {}
	return {
		"textures": textures,
		"hotspots": hotspots,
		"speed": maxi(1, int(raw.get("speed", default_speed))),
		"loop": bool(raw.get("loop", true)),
	}


## Primera animación del objeto `handle`; vacío si no hay.
static func load_first_anim(assets: FlightSceneAssets, handle: int, default_speed: int) -> Dictionary:
	if handle < 0:
		return {}
	return load_anim(assets, assets.object_first_animation(handle), default_speed)


static func make_sprite(parent: Node, node_name: String, tex: Texture2D, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	sp.z_index = z
	parent.add_child(sp)
	return sp


static func free_sprite(sp: Variant) -> void:
	if is_instance_valid(sp):
		(sp as Node).get_parent().remove_child(sp)
		sp.free()


## Libera los sprites de una lista de entradas {sprite, ...} y la vacía.
static func free_entries(entries: Array[Dictionary]) -> void:
	for e in entries:
		free_sprite(e["sprite"])
	entries.clear()


## Avanza entradas {sprite, x, y, frame, accum} de una sola pasada y quita las
## que terminan su animación.
static func step_oneshot(entries: Array[Dictionary], anim: Dictionary) -> void:
	if entries.is_empty():
		return
	var textures: Array = anim["textures"]
	var hotspots: Array = anim["hotspots"]
	var speed := int(anim["speed"])
	var keep: Array[Dictionary] = []
	for e in entries:
		var frame := int(e["frame"])
		var accum := int(e["accum"]) + speed
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame += 1
		if frame >= textures.size():
			free_sprite(e["sprite"])
			continue
		e["frame"] = frame
		e["accum"] = accum
		var sp: Sprite2D = e["sprite"]
		sp.texture = textures[frame] as Texture2D
		var hs: Vector2i = hotspots[frame]
		sp.position = Vector2(roundi(float(e["x"])) - hs.x, roundi(float(e["y"])) - hs.y)
		keep.append(e)
	entries.assign(keep)
