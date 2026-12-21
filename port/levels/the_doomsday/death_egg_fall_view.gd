class_name DeathEggFallView
extends Node2D
## Vista de la cinemática Death Egg Fall (A114).
##
## SOLO DIBUJO: lee DeathEggFallSim y nunca la modifica. Reutiliza
## FlightSceneAssets para cargar texturas y hotspots desde
## port/assets/death_egg_fall/escena.json y mantiene un Sprite2D reutilizado
## por identificador de actor (sin crear ni destruir nodos cada tick).

const LASER_HANDLE_1 := 821
const LASER_HANDLE_2 := 841
const LASER_ANIM_FRAME_STEP := 100
const LASER_DEFAULT_SPEED := 100
const LASER_FLASH_COLOR_WARM := Color(1.0, 0.85, 0.55, 0.35)
const LASER_FLASH_COLOR_WHITE := Color(1.0, 1.0, 1.0, 0.45)
const LASER_FLASH_COLOR_DIM := Color(1.0, 1.0, 1.0, 0.15)

const Z_LASER_BEAM := 1100
const Z_LASER_FLASH := 1110
const Z_FADE := 1200
const Z_UI := 1300

## Se omite el rótulo fijo "PRESS P TO SKIP" del original porque
## death_egg_fall.gd muestra UiInputHints adaptable a teclado, mando y móvil.
const IGNORED_HANDLES: Array[int] = [DeathEggFallSim.HANDLE_SKIP_HINT]

var _sim: DeathEggFallSim = null
var _assets: FlightSceneAssets = null
var _view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _actors_layer: Node2D = null
var _overlay_layer: Node2D = null
var _laser_sprite: Sprite2D = null
var _laser_flash_rect: ColorRect = null
var _fade_rect: ColorRect = null
var _add_material: CanvasItemMaterial = null

var _actor_sprites: Dictionary = {} # id: String -> Sprite2D
var _laser_anims: Dictionary = {} # flash_id (1|2) -> {textures, hotspots, speed}
var _prev_laser_flash: int = 0
var _laser_frame: int = 0
var _laser_accum: int = 0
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

	_laser_anims.clear()
	_laser_anims[1] = _load_laser_anim(LASER_HANDLE_1)
	_laser_anims[2] = _load_laser_anim(LASER_HANDLE_2)

	if not _setup_done:
		_add_material = CanvasItemMaterial.new()
		_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		_actors_layer = Node2D.new()
		_actors_layer.name = "ActorsLayer"
		add_child(_actors_layer)

		_overlay_layer = Node2D.new()
		_overlay_layer.name = "OverlayLayer"
		add_child(_overlay_layer)

		_laser_sprite = Sprite2D.new()
		_laser_sprite.name = "LaserBeam"
		_laser_sprite.centered = false
		_laser_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_laser_sprite.z_index = Z_LASER_BEAM
		_laser_sprite.visible = false
		_overlay_layer.add_child(_laser_sprite)

		_laser_flash_rect = ColorRect.new()
		_laser_flash_rect.name = "LaserFlash"
		_laser_flash_rect.material = _add_material
		_laser_flash_rect.color = LASER_FLASH_COLOR_WARM
		_laser_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_laser_flash_rect.z_index = Z_LASER_FLASH
		_laser_flash_rect.visible = false
		_overlay_layer.add_child(_laser_flash_rect)

		_fade_rect = ColorRect.new()
		_fade_rect.name = "FadeOverlay"
		_fade_rect.color = DeathEggFallSim.FADE_COLOR
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.z_index = Z_FADE
		_fade_rect.visible = false
		_overlay_layer.add_child(_fade_rect)

		_setup_done = true

	_prev_laser_flash = 0
	_laser_frame = 0
	_laser_accum = 0
	set_view_size(p_view_size)
	sync()
	return true


## Ajusta el encuadre del frame de 320x240 y cubre toda la vista con destellos y fundidos.
func set_view_size(p_view_size: Vector2i) -> void:
	if p_view_size.x > 0 and p_view_size.y > 0:
		_view_size = p_view_size
	var offset := frame_offset()
	if _actors_layer != null:
		_actors_layer.position = offset
	if _laser_sprite != null:
		_laser_sprite.position = offset
	var full_size := Vector2(_view_size)
	if _laser_flash_rect != null:
		_laser_flash_rect.position = Vector2.ZERO
		_laser_flash_rect.size = full_size
	if _fade_rect != null:
		_fade_rect.position = Vector2.ZERO
		_fade_rect.size = full_size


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
	_sync_laser()
	_sync_fade()


func actor_sprite(id: String) -> Sprite2D:
	return _actor_sprites.get(id, null) as Sprite2D


func actor_sprites() -> Dictionary:
	return _actor_sprites.duplicate()


func actors_layer() -> Node2D:
	return _actors_layer


func laser_sprite() -> Sprite2D:
	return _laser_sprite


func laser_flash_rect() -> ColorRect:
	return _laser_flash_rect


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
		var sp := _get_or_create_actor_sprite(id)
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


func _sync_laser() -> void:
	var flash_id := _sim.laser_flash()
	if flash_id == 0:
		_prev_laser_flash = 0
		_laser_frame = 0
		_laser_accum = 0
		_laser_sprite.visible = false
		_laser_flash_rect.visible = false
		return

	var anim: Dictionary = _laser_anims.get(flash_id, {})
	var textures: Array = anim.get("textures", [])
	var hotspots: Array = anim.get("hotspots", [])
	if flash_id != _prev_laser_flash:
		_prev_laser_flash = flash_id
		_laser_frame = 0
		_laser_accum = 0
	elif textures.size() > 1:
		_laser_accum += int(anim.get("speed", LASER_DEFAULT_SPEED))
		while _laser_accum >= LASER_ANIM_FRAME_STEP:
			_laser_accum -= LASER_ANIM_FRAME_STEP
			_laser_frame = (_laser_frame + 1) % textures.size()

	var offset := frame_offset()
	if not textures.is_empty():
		var idx := clampi(_laser_frame, 0, textures.size() - 1)
		_laser_sprite.texture = textures[idx] as Texture2D
		var hs: Vector2i = hotspots[idx] as Vector2i
		_laser_sprite.position = Vector2(offset.x - float(hs.x), offset.y - float(hs.y))
		_laser_sprite.visible = true
	else:
		_laser_sprite.visible = false

	var flash_color := LASER_FLASH_COLOR_WARM
	if _laser_frame == 1:
		flash_color = LASER_FLASH_COLOR_WHITE
	elif _laser_frame >= 2:
		flash_color = LASER_FLASH_COLOR_DIM
	_laser_flash_rect.color = flash_color
	_laser_flash_rect.visible = true


func _sync_fade() -> void:
	var alpha := clampf(_sim.fade_alpha(), 0.0, 1.0)
	if alpha <= 0.0:
		_fade_rect.visible = false
		return
	var c := DeathEggFallSim.FADE_COLOR
	_fade_rect.color = Color(c.r, c.g, c.b, alpha)
	_fade_rect.visible = true


func _get_or_create_actor_sprite(id: String) -> Sprite2D:
	if _actor_sprites.has(id):
		return _actor_sprites[id] as Sprite2D
	var sp := Sprite2D.new()
	sp.name = id
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_actors_layer.add_child(sp)
	_actor_sprites[id] = sp
	return sp


func _load_laser_anim(handle: int) -> Dictionary:
	var raw := _assets.object_animation(handle, 0, 0)
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2i] = []
	for img_var in raw.get("frames", []):
		var img_id := int(img_var)
		var tex := _assets.load_image_texture(img_id)
		if tex != null:
			textures.append(tex)
			hotspots.append(_assets.image_hotspot(img_id))
	return {
		"textures": textures,
		"hotspots": hotspots,
		"speed": maxi(1, int(raw.get("speed", LASER_DEFAULT_SPEED))),
	}
