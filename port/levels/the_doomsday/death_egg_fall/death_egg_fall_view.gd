class_name DeathEggFallView
extends Node2D
## Vista de la cinemática Death Egg Fall (A114/A124).
##
## SOLO DIBUJO: lee DeathEggFallSim y nunca la modifica. Reutiliza
## FlightSceneAssets para cargar texturas y hotspots desde
## port/assets/death_egg_fall/escena.json y reutiliza nodos Sprite2D (con pool
## para explosiones y destellos).
##
## Sin recorte duro al frame de 320 px: fuera de las nubes y los láseres, cada
## actor se desplaza en el dibujo con banda lateral suave según su X de anclaje.
## La tinta OR (tinta 5 de Fusion) usa ink_or.gdshader con un BackBufferCopy por
## grupo de efectos en su orden de dibujo.
## Con DOOMSDAY FORM en HYPER, Super Sonic lleva la paleta, las estrellas y la
## estela de Hyper hasta que pierde la transformación.

const Z_FADE := 1200
const Z_UI := 1300

const INK_OR_SHADER := preload("res://engine/presentation/ink_or.gdshader")

const BAND_LEFT_OUT := -68.0
const BAND_LEFT_IN := 40.0
const BAND_RIGHT_IN := 280.0
const BAND_RIGHT_OUT := 336.0

const CLOUD_HANDLES: Array = [
	DeathEggFallSim.HANDLE_SMALL_CLOUD,
	DeathEggFallSim.HANDLE_SMALL_MEDIUM_CLOUD,
	DeathEggFallSim.HANDLE_MEDIUM_CLOUD,
	DeathEggFallSim.HANDLE_LARGE_CLOUD,
]

const UNSHIFTED_HANDLES: Array[int] = [
	DeathEggFallSim.HANDLE_LASER_1,
	DeathEggFallSim.HANDLE_LASER_2,
]

## Se desplazan siempre la banda lateral entera: con la banda suave entraban a
## tirones. Así esperan fuera de la vista y vuelan a la velocidad de la simulación.
const FULL_BAND_HANDLES: Array[int] = [
	DeathEggFallSim.HANDLE_FLICKY_1,
	DeathEggFallSim.HANDLE_FLICKY_3,
	DeathEggFallSim.HANDLE_FLICKY_8,
]

const POOLED_EFFECT_HANDLES: Array[int] = [
	DeathEggFallSim.HANDLE_EXPLOSION,
	DeathEggFallSim.HANDLE_EXPLOSION_2,
	DeathEggFallSim.HANDLE_BOSS_EXPLOSION,
	DeathEggFallSim.HANDLE_EMERALD_SPARKLE,
]

const OR_COPY_GROUPS: Array[Dictionary] = [
	{"handle": DeathEggFallSim.HANDLE_SUPER_SONIC_2, "order": 33, "name": "BackBufferCopy_SS2"},
	{"handle": DeathEggFallSim.HANDLE_EXPLOSION, "order": DeathEggFallSim.EXPLOSION_ORDER, "name": "BackBufferCopy_Explosion"},
	{"handle": DeathEggFallSim.HANDLE_BOSS_EXPLOSION, "order": DeathEggFallSim.BOSS_EXPLOSION_ORDER, "name": "BackBufferCopy_BossExplosion"},
	{"handle": DeathEggFallSim.HANDLE_EMERALD_SPARKLE, "order": 56, "name": "BackBufferCopy_Sparkle"},
	{"handle": DeathEggFallSim.HANDLE_EXPLOSION_2, "order": DeathEggFallSim.DEBRIS_EXPLOSION_ORDER, "name": "BackBufferCopy_Explosion2"},
]

## Se omite el rótulo fijo "PRESS P TO SKIP" del original porque
## death_egg_fall.gd muestra UiInputHints adaptable a teclado, mando y móvil.
const IGNORED_HANDLES: Array[int] = [DeathEggFallSim.HANDLE_SKIP_HINT]

var _sim: DeathEggFallSim = null
var _assets: FlightSceneAssets = null
var _view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _clouds_layer: Node2D = null
var _actors_layer: Node2D = null
var _fade_rect: ColorRect = null
var _add_material: CanvasItemMaterial = null
var _or_material: ShaderMaterial = null
var _back_buffer_copies: Dictionary = {} # handle: int -> BackBufferCopy

var _actor_sprites: Dictionary = {} # id: String -> Sprite2D
var _actor_handles: Dictionary = {} # id: String -> int
var _effect_pool: Dictionary = {} # handle: int -> Array[Sprite2D]
var _setup_done: bool = false

var _hyper: bool = false
var _hyper_tick: int = 0
var _hyper_drawn_real_tick: int = -1
var _hyper_material: ShaderMaterial = null
var _hyper_trail: HyperTrail = null
var _hyper_stars: HyperStars = null


## Arma la vista a partir de la simulación y el tamaño de vista.
func setup(
	p_sim: DeathEggFallSim,
	p_view_size: Vector2i,
	p_assets: FlightSceneAssets = null
) -> bool:
	if p_sim == null:
		return false
	_sim = p_sim
	_assets = p_assets if p_assets != null else FlightSceneAssets.load_from_json(DeathEggFallSim.ESCENA_JSON_PATH)
	if _assets == null or not _assets.is_valid():
		return false

	if not _setup_done:
		_add_material = CanvasItemMaterial.new()
		_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		_or_material = ShaderMaterial.new()
		_or_material.shader = INK_OR_SHADER

		_clouds_layer = Node2D.new()
		_clouds_layer.name = "CloudsLayer"
		add_child(_clouds_layer)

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

		_fade_rect = ColorRect.new()
		_fade_rect.name = "FadeOverlay"
		_fade_rect.color = DeathEggFallSim.FADE_COLOR
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.z_index = Z_FADE
		_fade_rect.visible = false
		add_child(_fade_rect)

		_hyper_material = HyperPalette.create_material(Color.WHITE, true)
		_hyper_trail = HyperTrail.new()
		_hyper_trail.name = "HyperTrail"
		_actors_layer.add_child(_hyper_trail)
		_hyper_trail.setup()
		_hyper_stars = HyperStars.new()
		_hyper_stars.name = "HyperStars"
		_actors_layer.add_child(_hyper_stars)
		if not _hyper_stars.setup(DeathEggFallSim.ESCENA_JSON_PATH):
			return false

		_setup_done = true

	_hyper = HyperPalette.is_hyper()
	_hyper_tick = 0
	_hyper_drawn_real_tick = -1
	_hyper_trail.clear()
	_hyper_stars.reset()

	set_view_size(p_view_size)
	sync()
	return true


## Todas las imágenes de la cinemática (LevelGate las pide en hilo).
static func texture_paths() -> PackedStringArray:
	return FlightSceneAssets.load_from_json(DeathEggFallSim.ESCENA_JSON_PATH).image_paths()


## Materiales que la cinemática usará, para compilarlos antes de empezar.
func materials() -> Array[Material]:
	return [_or_material, _add_material, _hyper_material if _hyper else null]


## Carga todas las texturas, para que ninguna se suba a mitad de la escena.
func preload_textures() -> void:
	for id: String in _assets.data.get("imagenes", {}):
		_assets.load_image_texture(int(id))


## Centra el frame y cubre toda la vista con el fundido.
func set_view_size(p_view_size: Vector2i) -> void:
	if p_view_size.x > 0 and p_view_size.y > 0:
		_view_size = p_view_size
	if not _setup_done:
		return
	var offset := frame_offset()
	_clouds_layer.position = offset
	_actors_layer.position = offset
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(_view_size)


## Ancho de cada banda lateral que la vista añade al frame de 320 px.
static func side_band(view_width: int) -> float:
	return maxf(0.0, (float(view_width) - DeathEggFallSim.FRAME_WIDTH) * 0.5)


## Desplazamiento lateral suave de solo dibujo para ocultar lo que espera fuera
## en 16:9/16:10 sin cortar objetos con una línea vertical. En 4:3 devuelve 0.
static func band_shift_x(frame_x: float, view_width: int) -> float:
	var band := side_band(view_width)
	if band <= 0.0:
		return 0.0
	if frame_x <= BAND_LEFT_OUT:
		return -band
	if frame_x < BAND_LEFT_IN:
		var t := (frame_x - BAND_LEFT_OUT) / (BAND_LEFT_IN - BAND_LEFT_OUT)
		return -band * (1.0 - smoothstep(0.0, 1.0, t))
	if frame_x <= BAND_RIGHT_IN:
		return 0.0
	if frame_x < BAND_RIGHT_OUT:
		var t := (frame_x - BAND_RIGHT_IN) / (BAND_RIGHT_OUT - BAND_RIGHT_IN)
		return band * smoothstep(0.0, 1.0, t)
	return band


## Desplazamiento entero para centrar horizontalmente el frame de 320x240 sin recorte.
func frame_offset() -> Vector2:
	var offset_x := floorf((float(_view_size.x) - DeathEggFallSim.FRAME_WIDTH) * 0.5)
	var offset_y := maxf(0.0, floorf((float(_view_size.y) - DeathEggFallSim.VIEW_HEIGHT) * 0.5))
	return Vector2(offset_x, offset_y)


## Sincroniza el dibujo con el estado actual de DeathEggFallSim sin mutarla.
func sync() -> void:
	if not _setup_done or _sim == null:
		return
	_sync_actors()
	_sync_fade()


func actor_sprite(id: String) -> Sprite2D:
	return _actor_sprites.get(id, null) as Sprite2D


func actor_sprites() -> Dictionary:
	return _actor_sprites.duplicate()


## Total de nodos Sprite2D creados en la vista (activos y en pool).
func sprite_node_count() -> int:
	var total := 0
	for child in _clouds_layer.get_children():
		if child is Sprite2D:
			total += 1
	for child in _actors_layer.get_children():
		if child is Sprite2D:
			total += 1
	return total


func back_buffer_copies() -> Dictionary:
	return _back_buffer_copies.duplicate()


func hyper_trail() -> HyperTrail:
	return _hyper_trail


func hyper_stars() -> HyperStars:
	return _hyper_stars


func clouds_layer() -> Node2D:
	return _clouds_layer


func actors_layer() -> Node2D:
	return _actors_layer


func fade_rect() -> ColorRect:
	return _fade_rect


func _sync_actors() -> void:
	var active_ids: Dictionary = {}
	var active_or_handles: Dictionary = {}
	var super_sonic: Sprite2D = null
	var super_sonic_hotspot := Vector2i.ZERO

	var actors: Array[Dictionary] = _sim.actors()
	for a in actors:
		var handle := int(a["handle"])
		if handle in IGNORED_HANDLES:
			continue
		var id := String(a["id"])
		var img_id := int(a["image"])
		var tex := _assets.load_image_texture(img_id)
		if tex == null:
			continue
		var sp := _get_or_create_actor_sprite(id, handle)
		active_ids[id] = true
		var hs := _assets.image_hotspot(img_id)
		var pos: Vector2 = a["position"]
		var shift_x := 0.0
		if handle in FULL_BAND_HANDLES:
			shift_x = side_band(_view_size.x)
		elif not (handle in CLOUD_HANDLES) and not (handle in UNSHIFTED_HANDLES):
			shift_x = band_shift_x(float(a.get("anchor_x", pos.x)), _view_size.x)
		var order := int(a["order"])
		var blend := String(a["blend"])
		var alpha := clampf(float(a["alpha"]), 0.0, 1.0)

		sp.texture = tex
		sp.position = Vector2(roundi(pos.x + shift_x) - hs.x, roundi(pos.y) - hs.y)
		sp.z_index = order
		if blend == "or":
			sp.material = _or_material
			sp.modulate = Color(1.0, 1.0, 1.0, alpha)
			if _back_buffer_copies.has(handle):
				active_or_handles[handle] = true
		elif blend == "add":
			sp.material = _add_material
			sp.modulate = Color(1.0, 1.0, 1.0, alpha)
		elif blend == "alpha":
			sp.material = null
			sp.modulate = Color(1.0, 1.0, 1.0, alpha)
		else:
			sp.material = null
			sp.modulate = Color(1.0, 1.0, 1.0, 1.0)
		sp.visible = true
		if handle == DeathEggFallSim.HANDLE_SUPER_SONIC:
			super_sonic = sp
			super_sonic_hotspot = hs

	_sync_hyper(super_sonic, super_sonic_hotspot)
	_release_stale_actors(active_ids)
	_sync_back_buffer(active_or_handles)


## Oculta los sprites que la simulación ya no tiene y devuelve al pool los de
## efectos (los demás se reutilizan por id).
func _release_stale_actors(active_ids: Dictionary) -> void:
	var to_release: Array[String] = []
	for existing_id_var in _actor_sprites.keys():
		var existing_id := String(existing_id_var)
		if active_ids.has(existing_id):
			continue
		var existing := _actor_sprites[existing_id] as Sprite2D
		if existing != null:
			existing.visible = false
		var existing_handle := int(_actor_handles.get(existing_id, -1))
		if existing_handle in POOLED_EFFECT_HANDLES:
			to_release.append(existing_id)

	for release_id in to_release:
		var sp_rel := _actor_sprites[release_id] as Sprite2D
		var h_rel := int(_actor_handles[release_id])
		_actor_sprites.erase(release_id)
		_actor_handles.erase(release_id)
		if sp_rel != null:
			if not _effect_pool.has(h_rel):
				var arr: Array[Sprite2D] = []
				_effect_pool[h_rel] = arr
			(_effect_pool[h_rel] as Array[Sprite2D]).append(sp_rel)


## Las copias de back buffer solo se ven mientras su mezcla OR esté activa.
func _sync_back_buffer(active_or_handles: Dictionary) -> void:
	for h_var in _back_buffer_copies.keys():
		var bbc := _back_buffer_copies[h_var] as BackBufferCopy
		if bbc != null:
			bbc.visible = active_or_handles.has(int(h_var))


## Viste de Hyper a `sonic` (null cuando ya no está). Las estrellas y la estela
## solo avanzan cuando la simulación ha avanzado.
func _sync_hyper(sonic: Sprite2D, hotspot: Vector2i) -> void:
	var new_tick := _sim.real_tick() != _hyper_drawn_real_tick
	if new_tick:
		_hyper_drawn_real_tick = _sim.real_tick()
		_hyper_tick += 1

	if not _hyper or sonic == null:
		_hyper_trail.clear()
		_hyper_trail.refresh(false)
		_hyper_stars.tick(Vector2.ZERO, false)
		return

	var tint := HyperPalette.tint_for_tick(_hyper_tick)
	HyperPalette.update_material(_hyper_material, tint, true)
	sonic.material = _hyper_material
	if not new_tick:
		return

	# En el z de Sonic y detrás de él en el árbol: lo que hoy lo tapa (z mayor, o
	# igual y posterior) sigue tapando también a las estrellas de delante.
	_hyper_trail.z_index = sonic.z_index
	_hyper_stars.z_index = sonic.z_index
	if _hyper_stars.get_index() < sonic.get_index():
		_actors_layer.move_child(_hyper_stars, sonic.get_index())

	var anchor := sonic.position + Vector2(hotspot)
	_hyper_trail.record(sonic.texture, hotspot, anchor, tint)
	_hyper_trail.refresh(true)
	_hyper_stars.tick(anchor + FlightSparklesView.HYPER_CENTER_OFFSET, true)


func _sync_fade() -> void:
	var alpha := clampf(_sim.fade_alpha(), 0.0, 1.0)
	if alpha <= 0.0:
		_fade_rect.visible = false
		return
	var c := DeathEggFallSim.FADE_COLOR
	_fade_rect.color = Color(c.r, c.g, c.b, alpha)
	_fade_rect.visible = true


func _get_or_create_actor_sprite(id: String, handle: int) -> Sprite2D:
	if _actor_sprites.has(id):
		return _actor_sprites[id] as Sprite2D
	var sp: Sprite2D = null
	if handle in POOLED_EFFECT_HANDLES and _effect_pool.has(handle):
		var pool: Array[Sprite2D] = _effect_pool[handle]
		if not pool.is_empty():
			sp = pool.pop_back()
	if sp == null:
		sp = Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var layer := _clouds_layer if handle in CLOUD_HANDLES else _actors_layer
		layer.add_child(sp)
	sp.name = id
	_actor_sprites[id] = sp
	_actor_handles[id] = handle
	return sp
