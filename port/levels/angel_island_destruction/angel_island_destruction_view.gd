class_name AngelIslandDestructionView
extends Node2D
## Vista de la cinemática The Destruction of Angel Island (A228).
##
## Solo dibujo: lee AngelIslandDestructionSim y nunca la modifica. Reutiliza
## FlightSceneAssets e ink_or.gdshader. Precarga únicamente los PNG usados por
## la escena, repite nubes en bucle para vistas de 320 a 576 px sin huecos ni
## espejos, y cubre toda la vista con destello, velo y blanco final.

const D := preload("res://levels/angel_island_destruction/angel_island_destruction_data.gd")
const INK_OR_SHADER := preload("res://engine/presentation/ink_or.gdshader")
const PERSPECTIVE_SHADER := preload("res://levels/angel_island_destruction/perspective_clouds.gdshader")
const Z_BACKGROUND := -100
const Z_PERSPECTIVE := -5
const Z_WHITEOUT := 100
const PERSPECTIVE_ZOOM := 0.85
const PERSPECTIVE_CENTER_Y := 130.0 / 240.0

const OR_COPY_GROUPS: Array[Dictionary] = [
	{"handle": D.HANDLE_SMOKE_AO19, "order": D.Z_SMOKE, "name": "BackBufferCopy_Smoke"},
	{"handle": D.HANDLE_BOSS_EXPLOSION, "order": D.Z_BOSS_EXPLOSION, "name": "BackBufferCopy_BossExp"},
]

const POOLED_HANDLES: Array[int] = [
	D.HANDLE_STREEK,
	D.HANDLE_FRAGMENT_AO6,
	D.HANDLE_BOSS_EXPLOSION,
	D.HANDLE_SMOKE_AO19,
]

const FULLSCREEN_HANDLES: Array[int] = [
	D.HANDLE_FLASH_AO4,
	D.HANDLE_BAR_AO5,
	D.HANDLE_VEIL_AO8,
]

const DEMO_PRELOAD_HANDLES: Array[int] = [
	D.HANDLE_DEATH_EGG_2,
	D.HANDLE_CLOUD_1,
	D.HANDLE_CLOUD_2,
	D.HANDLE_CLOUD_3,
	D.HANDLE_CLOUD_5,
	D.HANDLE_STREEK,
	D.HANDLE_GLOW_AO3,
	D.HANDLE_FLASH_AO4,
	D.HANDLE_BAR_AO5,
	D.HANDLE_FRAGMENT_AO6,
	D.HANDLE_BOSS_EXPLOSION,
	D.HANDLE_SMOKE_AO19,
	D.HANDLE_VEIL_AO8,
	D.HANDLE_DEB1,
	D.HANDLE_DEB2,
	D.HANDLE_DEB3,
	D.HANDLE_DEB4,
	D.HANDLE_DEB5,
]

const COMPLETE_PRELOAD_HANDLES: Array[int] = [
	D.HANDLE_TORNADO,
	D.HANDLE_TORNADO_EXPLOSION,
]

var _sim: AngelIslandDestructionSim = null
var _demo_assets: FlightSceneAssets = null
var _complete_assets: FlightSceneAssets = null
var _view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _background: ColorRect = null
var _clouds_layer: Node2D = null
var _perspective_bbc: BackBufferCopy = null
var _perspective_rect: ColorRect = null
var _actors_layer: Node2D = null
var _overlay_layer: Node2D = null
var _whiteout: ColorRect = null
var _add_material: CanvasItemMaterial = null
var _or_material: ShaderMaterial = null
var _back_buffer_copies: Dictionary = {}

var _cloud_tiles: Dictionary = {}   # id: String -> Array[Sprite2D]
var _actor_sprites: Dictionary = {} # id: String -> Sprite2D
var _actor_handles: Dictionary = {} # id: String -> int
var _effect_pool: Dictionary = {}   # handle: int -> Array[Sprite2D]
var _preloaded_count: int = 0
var _setup_done: bool = false


## Las tablas pueden venir ya leídas (A245).
func setup(p_sim: AngelIslandDestructionSim, p_view_size: Vector2i,
		p_demo: FlightSceneAssets = null, p_complete: FlightSceneAssets = null) -> bool:
	if p_sim == null:
		return false
	_sim = p_sim
	_demo_assets = p_demo if p_demo != null else FlightSceneAssets.load_from_json(D.DEMO_ESCENA_JSON)
	_complete_assets = p_complete if p_complete != null \
			else FlightSceneAssets.load_from_json(D.COMPLETE_ESCENA_JSON)
	if _demo_assets == null or not _demo_assets.is_valid():
		return false
	if _complete_assets == null or not _complete_assets.is_valid():
		return false
	_preloaded_count = _preload_used_textures()

	if not _setup_done:
		_build_nodes()
		_setup_done = true
	set_view_size(p_view_size)
	sync()
	return true


func _build_nodes() -> void:
	_add_material = CanvasItemMaterial.new()
	_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_or_material = ShaderMaterial.new()
	_or_material.shader = INK_OR_SHADER

	_background = ColorRect.new()
	_background.name = "SkyBackground"
	_background.color = D.SKY_COLOR
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.z_index = Z_BACKGROUND
	add_child(_background)

	_clouds_layer = Node2D.new()
	_clouds_layer.name = "CloudsLayer"
	add_child(_clouds_layer)

	_perspective_bbc = BackBufferCopy.new()
	_perspective_bbc.name = "PerspectiveCopy"
	_perspective_bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_perspective_bbc.z_index = Z_PERSPECTIVE
	add_child(_perspective_bbc)

	var persp_mat := ShaderMaterial.new()
	persp_mat.shader = PERSPECTIVE_SHADER
	persp_mat.set_shader_parameter("zoom", PERSPECTIVE_ZOOM)
	persp_mat.set_shader_parameter("center_y", PERSPECTIVE_CENTER_Y)
	_perspective_rect = ColorRect.new()
	_perspective_rect.name = "PerspectiveClouds"
	_perspective_rect.material = persp_mat
	_perspective_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perspective_rect.z_index = Z_PERSPECTIVE
	add_child(_perspective_rect)

	_actors_layer = Node2D.new()
	_actors_layer.name = "ActorsLayer"
	add_child(_actors_layer)

	for group in OR_COPY_GROUPS:
		var bbc := BackBufferCopy.new()
		bbc.name = String(group["name"])
		bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		bbc.z_index = int(group["order"])
		bbc.visible = false
		_actors_layer.add_child(bbc)
		_back_buffer_copies[int(group["handle"])] = bbc

	_overlay_layer = Node2D.new()
	_overlay_layer.name = "OverlayLayer"
	add_child(_overlay_layer)

	_whiteout = ColorRect.new()
	_whiteout.name = "Whiteout"
	_whiteout.color = Color(1.0, 1.0, 1.0, 0.0)
	_whiteout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whiteout.z_index = Z_WHITEOUT
	_whiteout.visible = false
	add_child(_whiteout)


## Todas las imágenes que dibuja la cinemática (LevelGate las pide en hilo).
static func texture_paths() -> PackedStringArray:
	var out := FlightSceneAssets.load_from_json(D.DEMO_ESCENA_JSON).image_paths(DEMO_PRELOAD_HANDLES)
	out.append_array(FlightSceneAssets.load_from_json(D.COMPLETE_ESCENA_JSON)
			.image_paths(COMPLETE_PRELOAD_HANDLES))
	return out


## Materiales que la cinemática usará, para compilarlos antes de empezar.
func materials() -> Array[Material]:
	return [_or_material, _perspective_rect.material, _add_material]


func _preload_used_textures() -> int:
	return (_preload_handles(_demo_assets, DEMO_PRELOAD_HANDLES)
			+ _preload_handles(_complete_assets, COMPLETE_PRELOAD_HANDLES))


static func _preload_handles(assets: FlightSceneAssets, handles: Array[int]) -> int:
	var count := 0
	for handle in handles:
		for image: Variant in assets.object_data(handle).get("imagenes", []):
			if assets.load_image_texture(int(image)) != null:
				count += 1
	return count


func set_view_size(p_view_size: Vector2i) -> void:
	if p_view_size.x > 0 and p_view_size.y > 0:
		_view_size = p_view_size
	if not _setup_done:
		return
	var offset := frame_offset()
	_background.position = Vector2.ZERO
	_background.size = Vector2(_view_size)
	_clouds_layer.position = Vector2(0.0, offset.y)
	_perspective_rect.position = Vector2.ZERO
	_perspective_rect.size = Vector2(_view_size)
	_actors_layer.position = offset
	_overlay_layer.position = Vector2.ZERO
	_whiteout.position = Vector2.ZERO
	_whiteout.size = Vector2(_view_size)
	if _sim != null:
		_sim.set_view_width(float(_view_size.x))


func frame_offset() -> Vector2:
	var ox := floorf((float(_view_size.x) - D.FRAME_WIDTH) * 0.5)
	var oy := maxf(0.0, floorf((float(_view_size.y) - D.FRAME_HEIGHT) * 0.5))
	return Vector2(ox, oy)


func sync() -> void:
	if not _setup_done or _sim == null:
		return
	var active_ids: Dictionary = {}
	var active_or: Dictionary = {}
	for a in _sim.actors():
		if a.is_cloud:
			_sync_cloud(a)
			continue
		if not a.visible:
			continue
		var assets := _demo_assets if a.source == AngelIslandDestructionActor.SOURCE_DEMO else _complete_assets
		var tex := assets.load_image_texture(a.image)
		if tex == null:
			continue
		var sp := _acquire_sprite(a.id, a.handle, a.handle in FULLSCREEN_HANDLES)
		active_ids[a.id] = true
		_apply_actor_to_sprite(a, assets, tex, sp)
		if a.blend == "or" and _back_buffer_copies.has(a.handle):
			active_or[a.handle] = true
	_release_unused_sprites(active_ids)
	for h_var in _back_buffer_copies.keys():
		(_back_buffer_copies[h_var] as BackBufferCopy).visible = active_or.has(int(h_var))
	_sync_whiteout()


func _sync_cloud(a: AngelIslandDestructionActor) -> void:
	var tex := _demo_assets.load_image_texture(a.image)
	if tex == null:
		return
	var hs := _demo_assets.image_hotspot(a.image)
	var tex_w := float(tex.get_width())
	var tex_h := float(tex.get_height())
	var use_half := tex_w >= D.CLOUD_TILE_HALF_WIDTH * 2.0
	var tile_w := D.CLOUD_TILE_HALF_WIDTH if use_half else tex_w
	var needed := int(ceilf(float(_view_size.x) / tile_w)) + 2
	if not _cloud_tiles.has(a.id):
		var arr: Array[Sprite2D] = []
		_cloud_tiles[a.id] = arr
	var tiles: Array[Sprite2D] = _cloud_tiles[a.id]
	while tiles.size() < needed:
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.z_index = a.order
		_clouds_layer.add_child(sp)
		tiles.append(sp)
	var base_x := roundf(fposmod(frame_offset().x + a.x - float(hs.x), tile_w) - tile_w)
	var pos_y := roundf(a.y - float(hs.y))
	for i in tiles.size():
		var sp := tiles[i]
		if i < needed:
			sp.texture = tex
			sp.region_enabled = use_half
			if use_half:
				sp.region_rect = Rect2(0.0, 0.0, tile_w, tex_h)
			sp.position = Vector2(base_x + float(i) * tile_w, pos_y)
			sp.z_index = a.order
			sp.visible = true
		else:
			sp.visible = false


func _apply_actor_to_sprite(
	a: AngelIslandDestructionActor,
	assets: FlightSceneAssets,
	tex: Texture2D,
	sp: Sprite2D
) -> void:
	sp.texture = tex
	sp.z_index = a.order
	if a.handle in FULLSCREEN_HANDLES:
		# El cuadro de 320x240 se estira a la vista; el rayo, menor al nacer, se
		# abre desde su centro.
		var stretch := Vector2(_view_size) / Vector2(D.FRAME_WIDTH, D.FRAME_HEIGHT)
		sp.scale = stretch
		sp.position = (Vector2(a.x, a.y) - Vector2(assets.image_hotspot(a.image))) * stretch
	else:
		var hs := assets.image_hotspot(a.image)
		sp.scale = Vector2(a.scale, a.scale)
		sp.position = Vector2(roundf(a.x) - float(hs.x) * a.scale, roundf(a.y) - float(hs.y) * a.scale)
	if a.blend == "or":
		sp.material = _or_material
		sp.modulate = Color(1.0, 1.0, 1.0, a.alpha)
	elif a.blend == "add":
		sp.material = _add_material
		sp.modulate = Color(1.0, 1.0, 1.0, a.alpha)
	elif a.blend == "alpha":
		sp.material = null
		sp.modulate = Color(1.0, 1.0, 1.0, a.alpha)
	else:
		sp.material = null
		sp.modulate = Color(1.0, 1.0, 1.0, 1.0)
	sp.visible = true


func _sync_whiteout() -> void:
	var alpha := _sim.whiteout_alpha()
	if alpha <= 0.0:
		_whiteout.visible = false
		return
	_whiteout.color = Color(1.0, 1.0, 1.0, alpha)
	_whiteout.visible = true


func _acquire_sprite(id: String, handle: int, overlay: bool) -> Sprite2D:
	if _actor_sprites.has(id):
		return _actor_sprites[id] as Sprite2D
	var sp: Sprite2D = null
	if handle in POOLED_HANDLES and _effect_pool.has(handle):
		var pool: Array[Sprite2D] = _effect_pool[handle]
		if not pool.is_empty():
			sp = pool.pop_back()
	if sp == null:
		sp = Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		(_overlay_layer if overlay else _actors_layer).add_child(sp)
	sp.name = id
	_actor_sprites[id] = sp
	_actor_handles[id] = handle
	return sp


func _release_unused_sprites(active_ids: Dictionary) -> void:
	var to_pool: Array[String] = []
	for id_var in _actor_sprites.keys():
		var id := String(id_var)
		if active_ids.has(id):
			continue
		var sp := _actor_sprites[id] as Sprite2D
		if sp != null:
			sp.visible = false
		var h := int(_actor_handles.get(id, -1))
		if h in POOLED_HANDLES:
			to_pool.append(id)
	for id in to_pool:
		var sp_rel := _actor_sprites[id] as Sprite2D
		var h_rel := int(_actor_handles[id])
		_actor_sprites.erase(id)
		_actor_handles.erase(id)
		if not _effect_pool.has(h_rel):
			var arr: Array[Sprite2D] = []
			_effect_pool[h_rel] = arr
		(_effect_pool[h_rel] as Array[Sprite2D]).append(sp_rel)


func preloaded_texture_count() -> int:
	return _preloaded_count


func actor_sprite(id: String) -> Sprite2D:
	return _actor_sprites.get(id, null) as Sprite2D


func cloud_tiles(id: String) -> Array[Sprite2D]:
	return _cloud_tiles.get(id, []) as Array[Sprite2D]


func whiteout_rect() -> ColorRect:
	return _whiteout


func background_rect() -> ColorRect:
	return _background


func perspective_rect() -> ColorRect:
	return _perspective_rect
