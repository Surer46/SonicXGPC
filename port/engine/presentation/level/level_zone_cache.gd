class_name LevelZoneCache
extends RefCounted
## Cuándo se suelta la caché de la zona (A154).
##
## La zona la identifican las dos primeras carpetas de sus escenas (res://a/b). Entrar en otra carpeta (otra
## zona o un menú) vacía los datos y texturas cacheados de la anterior; entre
## actos de la misma zona y al reiniciar se conservan. No nombra zonas.

static var _zone := ""


## Declara la zona en la que se entra; si es otra, suelta la anterior.
static func enter(zone: String) -> void:
	if zone == _zone:
		return
	_zone = zone
	LevelDataCache.clear()
	LevelDecor.clear_shared_cache()
	PlayerAnimationData.clear_level_cache()
	LevelParallax.clear_dedither_cache()
	AudioCatalog.set_zone("")


static func zone_of(scene: Node) -> String:
	if scene == null:
		return ""
	var parts := scene.scene_file_path.trim_prefix("res://").split("/")
	if parts.size() < 3:
		return scene.scene_file_path.get_base_dir()
	return "res://%s/%s" % [parts[0], parts[1]]


## Vigila los cambios de escena, para soltar la zona también al salir a un menú.
static func watch(tree: SceneTree) -> void:
	var callback := _on_scene_changed.bind(tree)
	if not tree.scene_changed.is_connected(callback):
		tree.scene_changed.connect(callback)


static func _on_scene_changed(tree: SceneTree) -> void:
	enter(zone_of(tree.current_scene))
