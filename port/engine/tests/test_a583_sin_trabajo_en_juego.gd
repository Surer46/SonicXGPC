extends RefCounted
## A583: lo que solo pasaba la primera vez en pleno juego va en la carga. La
## tabla de partes opacas da lo mismo que leer la imagen, y coger el primer
## anillo no carga ninguna imagen nueva.

const VIEW := Vector2i(428, 240)
const ACTS := [
	["Peak Panic 1", "res://levels/peak_panic/act_1/peak_panic_1.tscn"],
	["Peak Panic 2", "res://levels/peak_panic/act_2/peak_panic_2.tscn"],
	["Wood Works 1", "res://levels/wood_works/act_1/wood_works_1.tscn"],
	["Wood Works 2", "res://levels/wood_works/act_2/wood_works_2.tscn"],
]
## Ticks tras coger el anillo: su destello entero.
const RING_TICKS := 40


## Todas las direcciones de los tres personajes (normal, Super y REMAKE) y del
## polvo del Spin Dash.
func _directions() -> Array:
	var result: Array = []
	var handles: Array[int] = [PlayerEffectsScript.HANDLE_SPINDASH_DUST]
	for character: int in [PhysicsConstants.CHARACTER_SONIC, PhysicsConstants.CHARACTER_TAILS,
			PhysicsConstants.CHARACTER_KNUCKLES]:
		handles.append_array(PlayerArt.skin_for(character).handles())
		handles.append_array(SuperSkin.for_character(character).handles())
	for handle: int in handles:
		var data := PlayerAnimationData.for_object(handle)
		for anim: int in data.animation_indices():
			for direction: int in data.directions(anim):
				result.append(data.get_direction(anim, direction))
	var remake := RemakeSprites.new()
	remake.load_for(PlayerArt.SONIC_HANDLE, PlayerAnimationData.for_object(PlayerArt.SONIC_HANDLE))
	for variants: Array in remake._loaded.values():
		for item: Dictionary in variants:
			result.append(item["dir"])
	return result


const PlayerEffectsScript := preload("res://engine/presentation/player/player_effects.gd")


func _image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	return image


func _foot_line_from_images(d: PlayerAnimationData.Direction) -> int:
	var lines: Array[int] = []
	for i in d.frame_count():
		lines.append(_image(d.textures[i]).get_used_rect().end.y - d.hotspots[i].y)
	lines.sort()
	return lines[lines.size() / 2]


func _reach_from_image(d: PlayerAnimationData.Direction, i: int, side: int) -> int:
	var used := _image(d.textures[i]).get_used_rect()
	if used.size == Vector2i.ZERO:
		return 0
	return d.hotspots[i].x - used.position.x if side < 0 else used.end.x - 1 - d.hotspots[i].x


func _bottom_from_image(d: PlayerAnimationData.Direction, i: int) -> Array[Vector2]:
	var image := _image(d.textures[i])
	var used := image.get_used_rect()
	var points: Array[Vector2] = []
	for x in range(used.position.x, used.end.x):
		for y in range(used.end.y - 1, used.position.y - 1, -1):
			if image.get_pixel(x, y).a > 0.0:
				points.append(Vector2(x + 0.5, y + 1) - Vector2(d.hotspots[i]))
				break
	return points


func test_la_tabla_da_lo_mismo_que_la_imagen() -> Variant:
	var checked := {}
	for d: PlayerAnimationData.Direction in _directions():
		PlayerAnimator._foot_lines.erase(d)
		PlayerAnimator._wall_reaches.erase(d)
		for i in d.frame_count():
			var path := d.textures[i].resource_path
			if not OpaqueBounds.has_rect(path):
				return "la tabla no trae %s (tools/fusion/export_opaque_bounds.py)" % path
			if not checked.has(path):
				checked[path] = true
				var used := _image(d.textures[i]).get_used_rect()
				if OpaqueBounds.used_rect(d.textures[i]) != used:
					return "%s: tabla %s, imagen %s" % [path, OpaqueBounds.used_rect(d.textures[i]), used]
		if PlayerAnimator.foot_line(d) != _foot_line_from_images(d):
			return "foot_line distinto en %s" % d.textures[0].resource_path
		for side: int in [-1, 1]:
			var most := 0
			for i in d.frame_count():
				var expected := _reach_from_image(d, i, side)
				most = expected if i == 0 else maxi(most, expected)
				if PlayerAnimator.wall_reach(d, side, i) != expected:
					return "wall_reach distinto en %s lado %d" % [d.textures[i].resource_path, side]
			if PlayerAnimator.wall_reach(d, side) != maxi(most, 0):
				return "wall_reach máximo distinto en %s" % d.textures[0].resource_path
	return true


func test_el_borde_de_la_tabla_de_nieve_sale_de_la_tabla() -> Variant:
	var sonic := PlayerArt.skin_for(PhysicsConstants.CHARACTER_SONIC)
	var data := PlayerAnimationData.for_object(sonic.body_handle)
	var dirs: Array = []
	for pose: int in sonic.edge_poses():
		for direction: int in data.directions(sonic.body_anim(pose)):
			dirs.append(data.get_direction(sonic.body_anim(pose), direction))
	var remake := RemakeSprites.new()
	remake.load_for(PlayerArt.SONIC_HANDLE, data)
	for variants: Array in remake._loaded.values():
		for item: Dictionary in variants:
			dirs.append(item["dir"])
	for d: PlayerAnimationData.Direction in dirs:
		for i in d.frame_count():
			var path := d.textures[i].resource_path
			if not OpaqueBounds.has_bottoms(path):
				return "la tabla no trae el borde de %s" % path
			if BoardRest._bottom_points(d, i) != _bottom_from_image(d, i):
				return "borde inferior distinto en %s" % path
	return true


func test_una_imagen_creada_en_memoria_se_mide() -> Variant:
	var image := Image.create(5, 4, false, Image.FORMAT_RGBA8)
	for point: Vector2i in [Vector2i(1, 1), Vector2i(1, 2), Vector2i(3, 3)]:
		image.set_pixel(point.x, point.y, Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	if OpaqueBounds.used_rect(texture) != Rect2i(1, 1, 3, 3):
		return "used_rect en memoria: %s" % OpaqueBounds.used_rect(texture)
	if OpaqueBounds.bottom_rows(texture) != PackedInt32Array([2, -1, 3]):
		return "bottom_rows en memoria: %s" % OpaqueBounds.bottom_rows(texture)
	return true


func test_el_primer_anillo_no_carga_imagenes() -> Variant:
	for act: Array in ACTS:
		PlayerAnimationData.clear_level_cache()
		var previous := MenuRoutes.launched_character_id
		MenuRoutes.launched_character_id = "sonic"
		var scene: Node2D = (load(act[1]) as PackedScene).instantiate()
		var ok: bool = scene.setup(VIEW, true, InputSource.new())
		MenuRoutes.launched_character_id = previous
		var err := "no cargó" if not ok else _collect_first_ring(scene)
		scene.free()
		AudioCatalog.set_zone("")
		if err != "":
			return "%s: %s" % [act[0], err]
	return true


func _collect_first_ring(scene: Node2D) -> String:
	scene.flush_staged_setup()
	var level: Level = scene.level
	var ring: Ring = level.rings[0]
	scene.player.set_pixel_position(ring.x, ring.y)
	level.camera.reset_to_target()
	scene.objects_view.tick()
	var before := PlayerAnimationData._cache.keys()
	for i in RING_TICKS:
		level.tick()
	if ring.active:
		return "el jugador no cogió el anillo"
	# El brillo dorado, con el acto ya en marcha.
	if not level.giant_rings.is_empty():
		level.giant_rings[0].sparkles.append({"x": ring.x, "y": ring.y, "age": 0})
		scene.objects_view.tick()
	var added := PlayerAnimationData._cache.keys().filter(
			func(key: String) -> bool: return not key in before)
	return "" if added.is_empty() else "se cargó en juego: %s" % str(added)
