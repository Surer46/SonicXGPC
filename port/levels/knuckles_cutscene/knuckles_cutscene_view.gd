class_name KnucklesCutsceneView
extends Node2D
## Vista de la cinemática de Knuckles antes de Final Fall 1 (A348).
##
## Solo dibujo: lee KnucklesCutsceneSim y nunca la modifica. Reutiliza
## FlightSceneAssets para cargar escena.json propio y el Death Egg / explosiones
## nítidos de death_egg_fall/escena.json.

const Z_BACKGROUND := -100
const Z_FADE := 1200

const DE_PRELOAD_HANDLES: Array[int] = [
	KnucklesCutsceneSim.HANDLE_DEATH_EGG,
	KnucklesCutsceneSim.HANDLE_EXPLOSION,
]

var _sim: KnucklesCutsceneSim = null
var _main_assets: FlightSceneAssets = null
var _de_assets: FlightSceneAssets = null
var _view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _background: ColorRect = null
var _sky_actors_layer: Node2D = null
var _strip_layer: Node2D = null
var _actors_layer: Node2D = null
var _overlay_layer: Node2D = null
var _fade_rect: ColorRect = null

var _strip_tiles: Array[Sprite2D] = []
var _actor_sprites: Dictionary = {} # id: String -> Sprite2D
var _exp_pool: Array[Sprite2D] = []
var _preloaded_count: int = 0
var _setup_done: bool = false


func setup(
	p_sim: KnucklesCutsceneSim,
	p_view_size: Vector2i,
	p_main: FlightSceneAssets = null,
	p_de: FlightSceneAssets = null
) -> bool:
	if p_sim == null:
		return false
	_sim = p_sim
	_main_assets = p_main if p_main != null \
			else FlightSceneAssets.load_from_json(KnucklesCutsceneSim.ESCENA_JSON_PATH)
	_de_assets = p_de if p_de != null \
			else FlightSceneAssets.load_from_json(KnucklesCutsceneSim.DEATH_EGG_JSON_PATH)
	if _main_assets == null or not _main_assets.is_valid():
		return false
	if _de_assets == null or not _de_assets.is_valid():
		return false
	_preloaded_count = _preload_textures()
	if not _setup_done:
		_build_nodes()
		_setup_done = true
	set_view_size(p_view_size)
	sync()
	return true


func _build_nodes() -> void:
	_background = ColorRect.new()
	_background.name = "SkyBackground"
	_background.color = KnucklesCutsceneSim.SKY_COLOR
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.z_index = Z_BACKGROUND
	add_child(_background)

	_sky_actors_layer = Node2D.new()
	_sky_actors_layer.name = "SkyActorsLayer"
	add_child(_sky_actors_layer)

	_strip_layer = Node2D.new()
	_strip_layer.name = "StripLayer"
	add_child(_strip_layer)

	_actors_layer = Node2D.new()
	_actors_layer.name = "ActorsLayer"
	add_child(_actors_layer)

	_overlay_layer = Node2D.new()
	_overlay_layer.name = "OverlayLayer"
	add_child(_overlay_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeOverlay"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.z_index = Z_FADE
	add_child(_fade_rect)


static func texture_paths() -> PackedStringArray:
	var out := FlightSceneAssets.load_from_json(KnucklesCutsceneSim.ESCENA_JSON_PATH).image_paths()
	out.append_array(FlightSceneAssets.load_from_json(KnucklesCutsceneSim.DEATH_EGG_JSON_PATH)
			.image_paths(DE_PRELOAD_HANDLES))
	return out


func materials() -> Array[Material]:
	return []


func _preload_textures() -> int:
	var count := 0
	for key: String in _main_assets.data.get("imagenes", {}):
		if _main_assets.load_image_texture(int(key)) != null:
			count += 1
	for handle in DE_PRELOAD_HANDLES:
		for img: Variant in _de_assets.object_data(handle).get("imagenes", []):
			if _de_assets.load_image_texture(int(img)) != null:
				count += 1
	return count


func set_view_size(p_view_size: Vector2i) -> void:
	if p_view_size.x > 0 and p_view_size.y > 0:
		_view_size = p_view_size
	if not _setup_done:
		return
	var sx := maxf(0.0, float(_view_size.x) - KnucklesCutsceneSim.BASE_WIDTH)
	var sy := maxf(0.0, float(_view_size.y) - KnucklesCutsceneSim.BASE_HEIGHT)
	_background.position = Vector2.ZERO
	_background.size = Vector2(_view_size)
	_sky_actors_layer.position = Vector2(sx, 0.0)
	_strip_layer.position = Vector2(0.0, sy)
	_actors_layer.position = Vector2(sx, sy)
	_overlay_layer.position = Vector2.ZERO
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(_view_size)


func sync() -> void:
	if not _setup_done or _sim == null:
		return
	var active_ids: Dictionary = {}
	for a in _sim.actors():
		if a.is_strip:
			_sync_strip(a)
			continue
		if not a.visible:
			continue
		var assets := _main_assets if a.source == KnucklesCutsceneSim.SOURCE_MAIN else _de_assets
		var tex := assets.load_image_texture(a.image)
		if tex == null:
			continue
		var sp := _acquire_sprite(a)
		active_ids[a.id] = true
		_apply_actor(a, assets, tex, sp)
	_release_unused_sprites(active_ids)
	_sync_fade()


func _sync_strip(a: KnucklesCutsceneSim.Actor) -> void:
	var tex := _main_assets.load_image_texture(a.image)
	if tex == null:
		return
	var hs := _main_assets.image_hotspot(a.image)
	var tile_w := float(tex.get_width())
	var needed := int(ceilf(float(_view_size.x) / tile_w)) + 2
	while _strip_tiles.size() < needed:
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_strip_layer.add_child(sp)
		_strip_tiles.append(sp)
	var sx := maxf(0.0, float(_view_size.x) - KnucklesCutsceneSim.BASE_WIDTH)
	var base_x := roundf(fposmod(sx + a.x - float(hs.x), tile_w) - tile_w)
	var pos_y := roundf(a.y - float(hs.y))
	for i in _strip_tiles.size():
		var sp := _strip_tiles[i]
		if i < needed:
			sp.texture = tex
			sp.position = Vector2(base_x + float(i) * tile_w, pos_y)
			sp.z_index = a.order
			sp.visible = true
		else:
			sp.visible = false


func _apply_actor(
	a: KnucklesCutsceneSim.Actor,
	assets: FlightSceneAssets,
	tex: Texture2D,
	sp: Sprite2D
) -> void:
	var hs := assets.image_hotspot(a.image)
	var flip_h := a.handle == KnucklesCutsceneSim.HANDLE_DEATH_EGG
	var hs_x := float(tex.get_width() - 1 - hs.x) if flip_h else float(hs.x)
	sp.texture = tex
	sp.flip_h = flip_h
	sp.z_index = a.order
	sp.position = Vector2(roundf(a.x) - hs_x, roundf(a.y) - float(hs.y))
	sp.scale = Vector2.ONE
	sp.material = null
	sp.modulate = Color(1.0, 1.0, 1.0, a.alpha)
	sp.visible = true


func _sync_fade() -> void:
	var alpha := _sim.fade_alpha()
	if alpha <= 0.0:
		_fade_rect.visible = false
		return
	_fade_rect.color = Color(0.0, 0.0, 0.0, alpha)
	_fade_rect.visible = true


func _acquire_sprite(a: KnucklesCutsceneSim.Actor) -> Sprite2D:
	if _actor_sprites.has(a.id):
		return _actor_sprites[a.id] as Sprite2D
	var sp: Sprite2D = null
	if a.handle == KnucklesCutsceneSim.HANDLE_EXPLOSION and not _exp_pool.is_empty():
		sp = _exp_pool.pop_back()
	if sp == null:
		sp = Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_layer_for(a).add_child(sp)
	sp.name = a.id
	_actor_sprites[a.id] = sp
	return sp


func _layer_for(a: KnucklesCutsceneSim.Actor) -> Node2D:
	if a.fixed_to_view:
		return _overlay_layer
	if a.fixed_vertical:
		return _sky_actors_layer
	return _actors_layer


func _release_unused_sprites(active_ids: Dictionary) -> void:
	var to_pool: Array[String] = []
	for id_var in _actor_sprites.keys():
		var id := String(id_var)
		if active_ids.has(id):
			continue
		var sp := _actor_sprites[id] as Sprite2D
		if sp != null:
			sp.visible = false
		if id.begins_with("exp_"):
			to_pool.append(id)
	for id in to_pool:
		var sp_rel := _actor_sprites[id] as Sprite2D
		_actor_sprites.erase(id)
		_exp_pool.append(sp_rel)


func preloaded_texture_count() -> int:
	return _preloaded_count


func actor_sprite(id: String) -> Sprite2D:
	return _actor_sprites.get(id, null) as Sprite2D


func strip_tiles() -> Array[Sprite2D]:
	return _strip_tiles


func background_rect() -> ColorRect:
	return _background


func fade_rect() -> ColorRect:
	return _fade_rect


func actors_layer() -> Node2D:
	return _actors_layer


func sky_actors_layer() -> Node2D:
	return _sky_actors_layer


func strip_layer() -> Node2D:
	return _strip_layer


func overlay_layer() -> Node2D:
	return _overlay_layer
