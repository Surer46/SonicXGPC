class_name FlightHazardsView
extends Node2D
## Vista de peligros y efectos visuales de un nivel de vuelo (A94):
## asteroides, anillos, trozos de asteroide, destellos de anillo, anillos
## perdidos en círculo y fundido a negro al reiniciar tras derrota.
##
## SOLO DIBUJO: lee FlightLevel/FlightHazards/FlightPlayer y usa su propio
## RandomNumberGenerator; nunca modifica la simulación.

const FRAME_STEP := 100

## Trozos de asteroide: izquierda 3..9 px/tick, caen acelerando, borran en y > 260.
const DEBRIS_VX_MIN := 3.0
const DEBRIS_VX_MAX := 9.0
const DEBRIS_VY_MIN := -3.0
const DEBRIS_VY_MAX := 1.0
const DEBRIS_GRAVITY := 0.25
const DEBRIS_DESPAWN_Y := 260.0

## Anillos perdidos en círculo: velocidad 3, rozamiento 0,99, gravedad 0,17.
const LOST_RING_SPEED := 3.0
const LOST_RING_DRAG := 0.99
const LOST_RING_GRAVITY := 0.17
const LOST_RING_MARGIN := 32.0

const Z_RINGS := 5
const Z_ASTEROIDS := 10
const Z_EFFECTS := 15
const FADE_LAYER := 90

var level: FlightLevel = null
var hazards: FlightHazards = null
var player: FlightPlayer = null
var view_size: Vector2i = Vector2i(427, 240)

## Listas expuestas para inspección y pruebas.
var asteroid_sprites: Dictionary = {} # id -> Sprite2D
var ring_sprites: Dictionary = {} # id -> Sprite2D
var debris_entries: Array[Dictionary] = []
var sparkle_entries: Array[Dictionary] = []
var lost_ring_entries: Array[Dictionary] = []
var fade_rect: ColorRect = null
var fade_alpha: float = 0.0

var _rng := RandomNumberGenerator.new()
var _asteroid_anims: Dictionary = {} # size -> {textures, hotspots, speed, loop}
var _debris_anims: Array[Dictionary] = []
var _ring_anim: Dictionary = {}
var _sparkle_anim: Dictionary = {}
var _lost_ring_anim: Dictionary = {}
var _ring_frame: int = 0
var _ring_accum: int = 0
var _fade_layer: CanvasLayer = null


## Config esperada:
##   asteroid_handles: {0: int, 1: int, 2: int}
##   debris_handles: [int, int]
##   ring_handle: int
##   sparkle_handle: int
##   lost_ring_handle: int
func setup(
	p_assets: FlightSceneAssets,
	p_level: FlightLevel,
	p_player: FlightPlayer,
	p_config: Dictionary,
	p_seed: int = 94
) -> bool:
	if p_assets == null or not p_assets.is_valid() or p_level == null or p_level.hazards == null:
		return false
	level = p_level
	hazards = p_level.hazards
	player = p_player
	view_size = p_level.view_size
	_rng = RandomNumberGenerator.new()
	_rng.seed = p_seed

	_asteroid_anims.clear()
	var ast_handles: Dictionary = p_config.get("asteroid_handles", {})
	for sz in [FlightHazards.AsteroidSize.SMALL, FlightHazards.AsteroidSize.MEDIUM, FlightHazards.AsteroidSize.LARGE]:
		var h := int(ast_handles.get(sz, -1))
		var anim := _load_anim(p_assets, h, 100)
		if anim.is_empty():
			return false
		_asteroid_anims[sz] = anim

	_debris_anims.clear()
	for dh in p_config.get("debris_handles", []):
		var anim := _load_anim(p_assets, int(dh), 25)
		if not anim.is_empty():
			_debris_anims.append(anim)
	if _debris_anims.is_empty():
		return false

	_ring_anim = _load_anim(p_assets, int(p_config.get("ring_handle", -1)), 28)
	_sparkle_anim = _load_anim(p_assets, int(p_config.get("sparkle_handle", -1)), 15)
	_lost_ring_anim = _load_anim(p_assets, int(p_config.get("lost_ring_handle", -1)), 28)
	if _ring_anim.is_empty() or _sparkle_anim.is_empty() or _lost_ring_anim.is_empty():
		return false

	_build_fade_overlay()
	_connect_signals()
	return true


func _load_anim(p_assets: FlightSceneAssets, handle: int, default_speed: int) -> Dictionary:
	if handle < 0:
		return {}
	var raw := p_assets.object_first_animation(handle)
	if raw.is_empty():
		return {}
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2i] = []
	for img_id in raw.get("frames", []):
		var tex := p_assets.load_image_texture(int(img_id))
		if tex == null:
			return {}
		textures.append(tex)
		hotspots.append(p_assets.image_hotspot(int(img_id)))
	if textures.is_empty():
		return {}
	return {
		"textures": textures,
		"hotspots": hotspots,
		"speed": maxi(1, int(raw.get("speed", default_speed))),
		"loop": bool(raw.get("loop", true)),
	}


## A167: cambia el ancho de la vista.
func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	if fade_rect != null:
		fade_rect.size = Vector2(view_size)


func _build_fade_overlay() -> void:
	if _fade_layer != null:
		return
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "DefeatFadeLayer"
	_fade_layer.layer = FADE_LAYER
	add_child(_fade_layer)
	fade_rect = ColorRect.new()
	fade_rect.name = "FadeRect"
	fade_rect.position = Vector2.ZERO
	fade_rect.size = Vector2(view_size)
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.visible = false
	_fade_layer.add_child(fade_rect)


func _connect_signals() -> void:
	if not hazards.asteroid_spawned.is_connected(_on_asteroid_spawned):
		hazards.asteroid_spawned.connect(_on_asteroid_spawned)
	if not hazards.asteroid_broken.is_connected(_on_asteroid_broken):
		hazards.asteroid_broken.connect(_on_asteroid_broken)
	if not hazards.asteroid_removed.is_connected(_on_asteroid_removed):
		hazards.asteroid_removed.connect(_on_asteroid_removed)
	if not hazards.ring_spawned.is_connected(_on_ring_spawned):
		hazards.ring_spawned.connect(_on_ring_spawned)
	if not hazards.ring_collected.is_connected(_on_ring_collected):
		hazards.ring_collected.connect(_on_ring_collected)
	if not hazards.ring_removed.is_connected(_on_ring_removed):
		hazards.ring_removed.connect(_on_ring_removed)
	if is_instance_valid(player) and not player.rings_lost.is_connected(_on_rings_lost):
		player.rings_lost.connect(_on_rings_lost)
	if not level.level_restarted.is_connected(clear_visuals):
		level.level_restarted.connect(clear_visuals)


func clear_visuals() -> void:
	for id in asteroid_sprites.keys():
		var sp: Sprite2D = asteroid_sprites[id]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	asteroid_sprites.clear()
	for id in ring_sprites.keys():
		var sp: Sprite2D = ring_sprites[id]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	ring_sprites.clear()
	for e in debris_entries:
		var sp: Sprite2D = e["sprite"]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	debris_entries.clear()
	for e in sparkle_entries:
		var sp: Sprite2D = e["sprite"]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	sparkle_entries.clear()
	for e in lost_ring_entries:
		var sp: Sprite2D = e["sprite"]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	lost_ring_entries.clear()
	fade_alpha = 0.0
	if fade_rect != null:
		fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		fade_rect.visible = false


func _on_asteroid_spawned(id: int, size: int, x_px: float, y_px: float) -> void:
	var anim: Dictionary = _asteroid_anims.get(size, {})
	if anim.is_empty():
		return
	var tex: Texture2D = (anim["textures"] as Array)[0]
	var hs: Vector2i = (anim["hotspots"] as Array)[0]
	var sp := _make_sprite("Asteroid_%d" % id, tex, Z_ASTEROIDS)
	sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
	asteroid_sprites[id] = sp


func _on_asteroid_broken(id: int, _size: int, x_px: float, y_px: float, debris_count: int) -> void:
	_on_asteroid_removed(id)
	for _i in debris_count:
		var anim: Dictionary = _debris_anims[_rng.randi_range(0, _debris_anims.size() - 1)]
		var tex: Texture2D = (anim["textures"] as Array)[0]
		var hs: Vector2i = (anim["hotspots"] as Array)[0]
		var sp := _make_sprite("Debris", tex, Z_EFFECTS)
		sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
		debris_entries.append({
			"sprite": sp,
			"anim": anim,
			"x": x_px,
			"y": y_px,
			"vx": -_rng.randf_range(DEBRIS_VX_MIN, DEBRIS_VX_MAX),
			"vy": _rng.randf_range(DEBRIS_VY_MIN, DEBRIS_VY_MAX),
			"frame": 0,
			"accum": 0,
		})


func _on_asteroid_removed(id: int) -> void:
	if not asteroid_sprites.has(id):
		return
	var sp: Sprite2D = asteroid_sprites[id]
	asteroid_sprites.erase(id)
	if is_instance_valid(sp):
		remove_child(sp)
		sp.free()


func _on_ring_spawned(id: int, x_px: float, y_px: float) -> void:
	var tex: Texture2D = (_ring_anim["textures"] as Array)[_ring_frame]
	var hs: Vector2i = (_ring_anim["hotspots"] as Array)[_ring_frame]
	var sp := _make_sprite("Ring_%d" % id, tex, Z_RINGS)
	sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
	ring_sprites[id] = sp


func _on_ring_collected(id: int, _player: FlightPlayer, x_px: float, y_px: float) -> void:
	_on_ring_removed(id)
	var tex: Texture2D = (_sparkle_anim["textures"] as Array)[0]
	var hs: Vector2i = (_sparkle_anim["hotspots"] as Array)[0]
	var sp := _make_sprite("RingSparkle", tex, Z_EFFECTS)
	sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
	sparkle_entries.append({
		"sprite": sp,
		"x": x_px,
		"y": y_px,
		"frame": 0,
		"accum": 0,
	})


func _on_ring_removed(id: int) -> void:
	if not ring_sprites.has(id):
		return
	var sp: Sprite2D = ring_sprites[id]
	ring_sprites.erase(id)
	if is_instance_valid(sp):
		remove_child(sp)
		sp.free()


func _on_rings_lost(x_px: float, y_px: float, count: int) -> void:
	if count <= 0:
		return
	var tex: Texture2D = (_lost_ring_anim["textures"] as Array)[0]
	var hs: Vector2i = (_lost_ring_anim["hotspots"] as Array)[0]
	for i in count:
		var angle := (TAU * float(i)) / float(count)
		var sp := _make_sprite("LostRing_%d" % i, tex, Z_EFFECTS)
		sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
		lost_ring_entries.append({
			"sprite": sp,
			"x": x_px,
			"y": y_px,
			"vx": cos(angle) * LOST_RING_SPEED,
			"vy": sin(angle) * LOST_RING_SPEED,
			"frame": 0,
			"accum": 0,
		})


## Avanza un tick de dibujo (60 Hz).
func tick() -> void:
	if hazards == null:
		return
	_sync_asteroids()
	_sync_rings()
	_step_debris()
	_step_sparkles()
	_step_lost_rings()
	_sync_fade()


func _sync_asteroids() -> void:
	var sub_f := float(PhysicsConstants.SUBPIXELS_PER_PIXEL)
	for a in hazards.asteroids:
		var id := int(a["id"])
		if not asteroid_sprites.has(id):
			continue
		var sp: Sprite2D = asteroid_sprites[id]
		var anim: Dictionary = _asteroid_anims[int(a["size"])]
		var hs: Vector2i = (anim["hotspots"] as Array)[0]
		var x_px := float(int(a["x_sub"])) / sub_f
		var y_px := float(int(a["y_sub"])) / sub_f
		sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)


func _sync_rings() -> void:
	var textures: Array = _ring_anim["textures"]
	if textures.size() > 1:
		_ring_accum += int(_ring_anim["speed"])
		while _ring_accum >= FRAME_STEP:
			_ring_accum -= FRAME_STEP
			_ring_frame = (_ring_frame + 1) % textures.size()
	var tex: Texture2D = textures[_ring_frame]
	var hs: Vector2i = (_ring_anim["hotspots"] as Array)[_ring_frame]
	var sub_f := float(PhysicsConstants.SUBPIXELS_PER_PIXEL)
	for r in hazards.rings:
		var id := int(r["id"])
		if not ring_sprites.has(id):
			continue
		var sp: Sprite2D = ring_sprites[id]
		sp.texture = tex
		var x_px := float(int(r["x_sub"])) / sub_f
		var y_px := float(int(r["y_sub"])) / sub_f
		sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)


func _step_debris() -> void:
	if debris_entries.is_empty():
		return
	var keep: Array[Dictionary] = []
	for e in debris_entries:
		var x := float(e["x"]) + float(e["vx"])
		var vy := float(e["vy"]) + DEBRIS_GRAVITY
		var y := float(e["y"]) + vy
		var sp: Sprite2D = e["sprite"]
		if y > DEBRIS_DESPAWN_Y:
			remove_child(sp)
			sp.free()
			continue
		e["x"] = x
		e["y"] = y
		e["vy"] = vy
		var anim: Dictionary = e["anim"]
		var textures: Array = anim["textures"]
		var frame := int(e["frame"])
		var accum := int(e["accum"]) + int(anim["speed"])
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame = (frame + 1) % textures.size()
		e["frame"] = frame
		e["accum"] = accum
		sp.texture = textures[frame] as Texture2D
		var hs: Vector2i = (anim["hotspots"] as Array)[frame]
		sp.position = Vector2(roundi(x) - hs.x, roundi(y) - hs.y)
		keep.append(e)
	debris_entries = keep


func _step_sparkles() -> void:
	if sparkle_entries.is_empty():
		return
	var textures: Array = _sparkle_anim["textures"]
	var hotspots: Array = _sparkle_anim["hotspots"]
	var speed := int(_sparkle_anim["speed"])
	var keep: Array[Dictionary] = []
	for e in sparkle_entries:
		var frame := int(e["frame"])
		var accum := int(e["accum"]) + speed
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame += 1
		var sp: Sprite2D = e["sprite"]
		if frame >= textures.size():
			remove_child(sp)
			sp.free()
			continue
		e["frame"] = frame
		e["accum"] = accum
		sp.texture = textures[frame] as Texture2D
		var hs: Vector2i = hotspots[frame]
		sp.position = Vector2(roundi(float(e["x"])) - hs.x, roundi(float(e["y"])) - hs.y)
		keep.append(e)
	sparkle_entries = keep


func _step_lost_rings() -> void:
	if lost_ring_entries.is_empty():
		return
	var textures: Array = _lost_ring_anim["textures"]
	var hotspots: Array = _lost_ring_anim["hotspots"]
	var speed := int(_lost_ring_anim["speed"])
	var keep: Array[Dictionary] = []
	for e in lost_ring_entries:
		var vx := float(e["vx"])
		var vy := float(e["vy"])
		var x := float(e["x"]) + vx
		var y := float(e["y"]) + vy
		vx *= LOST_RING_DRAG
		vy = vy * LOST_RING_DRAG + LOST_RING_GRAVITY
		var sp: Sprite2D = e["sprite"]
		if y > float(view_size.y) + LOST_RING_MARGIN or x < -LOST_RING_MARGIN or x > float(view_size.x) + LOST_RING_MARGIN:
			remove_child(sp)
			sp.free()
			continue
		e["x"] = x
		e["y"] = y
		e["vx"] = vx
		e["vy"] = vy
		var frame := int(e["frame"])
		var accum := int(e["accum"]) + speed
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame = (frame + 1) % textures.size()
		e["frame"] = frame
		e["accum"] = accum
		sp.texture = textures[frame] as Texture2D
		var hs: Vector2i = hotspots[frame]
		sp.position = Vector2(roundi(x) - hs.x, roundi(y) - hs.y)
		keep.append(e)
	lost_ring_entries = keep


func _sync_fade() -> void:
	if fade_rect == null:
		return
	var alpha := 0.0
	if is_instance_valid(player) and player.gone and not player.game_over:
		var total := float(maxi(1, PhysicsConstants.RESTART_COUNTDOWN))
		alpha = maxf(alpha, clampf(1.0 - float(player.restart_countdown) / total, 0.0, 1.0))
	if level != null and level.victory:
		alpha = maxf(alpha, level.victory_fade_progress())
	fade_alpha = alpha
	if alpha > 0.0:
		fade_rect.color = Color(0.0, 0.0, 0.0, alpha)
		fade_rect.visible = true
	else:
		fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		fade_rect.visible = false


func _make_sprite(node_name: String, tex: Texture2D, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	sp.z_index = z
	add_child(sp)
	return sp
