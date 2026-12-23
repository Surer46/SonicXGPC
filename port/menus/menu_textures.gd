class_name MenuTextures
extends RefCounted
## Imágenes y sprites comunes a las vistas de los menús.


## Imagen con caché. Si falta devuelve null y, cuando se pasa missing (Array), la
## anota y avisa con error.
static func load_cached(
	path: String, cache: Dictionary, missing: Variant = null, error := ""
) -> Texture2D:
	if path == "":
		return null
	if cache.has(path):
		return cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		if missing != null:
			(missing as Array).append(path)
			push_error("%s %s" % [error, path])
		return null
	var tex := load(path) as Texture2D
	cache[path] = tex
	return tex


static func make_sprite(parent: Node, node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = tex
	parent.add_child(sprite)
	return sprite
