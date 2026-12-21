class_name DeathEggFallView
extends Node2D
## Vista de la cinemática Death Egg Fall (A114).
##
## SOLO DIBUJO: lee DeathEggFallSim y nunca la modifica. Reutiliza
## FlightSceneAssets para cargar texturas y hotspots desde
## port/assets/death_egg_fall/escena.json y mantiene un Sprite2D reutilizado
## por identificador de actor (sin crear ni destruir nodos cada tick).
##
## Las nubes se ven en toda la vista; los demás actores solo dentro del frame de
## 320 px (lo que espera fuera no asoma por las bandas laterales).

const Z_FADE := 1200
const Z_UI := 1300

const CLOUD_HANDLES: Array = [
	DeathEggFallSim.HANDLE_SMALL_CLOUD,
	DeathEggFallSim.HANDLE_SMALL_MEDIUM_CLOUD,
	DeathEggFallSim.HANDLE_MEDIUM_CLOUD,
	DeathEggFallSim.HANDLE_LARGE_CLOUD,
]

## Se omite el rótulo fijo "PRESS P TO SKIP" del original porque
## death_egg_fall.gd muestra UiInputHints adaptable a teclado, mando y móvil.
const IGNORED_HANDLES: Array[int] = [DeathEggFallSim.HANDLE_SKIP_HINT]

var _sim: DeathEggFallSim = null
var _assets: FlightSceneAssets = null
var _view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _clouds_layer: Node2D = null
var _frame_clip: Control = null
var _actors_layer: Node2D = null
var _fade_rect: ColorRect = null
var _add_material: CanvasItemMaterial = null

var _actor_sprites: Dictionary = {} # id: String -> Sprite2D
var _setup_done: bool = false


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

		_clouds_layer = Node2D.new()
		_clouds_layer.name = "CloudsLayer"
		add_child(_clouds_layer)

		_frame_clip = Control.new()
		_frame_clip.name = "FrameClip"
		_frame_clip.clip_contents = true
		_frame_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_frame_clip)

		_actors_layer = Node2D.new()
		_actors_layer.name = "ActorsLayer"
		_frame_clip.add_child(_actors_layer)

		_fade_rect = ColorRect.new()
		_fade_rect.name = "FadeOverlay"
		_fade_rect.color = DeathEggFallSim.FADE_COLOR
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.z_index = Z_FADE
		_fade_rect.visible = false
		add_child(_fade_rect)

		_setup_done = true

	set_view_size(p_view_size)
	sync()
	return true


## Centra el frame, ajusta el recorte y cubre toda la vista con el fundido.
func set_view_size(p_view_size: Vector2i) -> void:
	if p_view_size.x > 0 and p_view_size.y > 0:
		_view_size = p_view_size
	if not _setup_done:
		return
	var offset := frame_offset()
	_clouds_layer.position = offset
	_frame_clip.position = Vector2(offset.x, 0.0)
	_frame_clip.size = Vector2(DeathEggFallSim.FRAME_WIDTH, float(_view_size.y))
	_actors_layer.position = Vector2(0.0, offset.y)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(_view_size)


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


## Rectángulo que recorta a todos los actores salvo las nubes.
func frame_clip() -> Control:
	return _frame_clip


func clouds_layer() -> Node2D:
	return _clouds_layer


func actors_layer() -> Node2D:
	return _actors_layer


func fade_rect() -> ColorRect:
	return _fade_rect


func _sync_actors() -> void:
	for existing_var in _actor_sprites.values():
		var existing := existing_var as Sprite2D
		if existing != null:
			existing.visible = false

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
		var hs := _assets.image_hotspot(img_id)
		var pos: Vector2 = a["position"]
		var order := int(a["order"])
		var blend := String(a["blend"])
		var alpha := clampf(float(a["alpha"]), 0.0, 1.0)

		sp.texture = tex
		sp.position = Vector2(roundi(pos.x) - hs.x, roundi(pos.y) - hs.y)
		sp.z_index = order
		if blend == "add":
			sp.material = _add_material
			sp.modulate = Color(1.0, 1.0, 1.0, alpha)
		elif blend == "alpha":
			sp.material = null
			sp.modulate = Color(1.0, 1.0, 1.0, alpha)
		else:
			sp.material = null
			sp.modulate = Color(1.0, 1.0, 1.0, 1.0)
		sp.visible = true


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
	var sp := Sprite2D.new()
	sp.name = id
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var layer := _clouds_layer if handle in CLOUD_HANDLES else _actors_layer
	layer.add_child(sp)
	_actor_sprites[id] = sp
	return sp
