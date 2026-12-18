class_name FlightPlayerView
extends Node2D
## Vista del jugador en vuelo (A93): sprite con hotspot, sin suavizado,
## animaciones 0 (volar) y 1 (golpe, para A94), balanceo e inclinación visual.
##
## SOLO DIBUJO: lee FlightPlayer y nunca modifica la simulación.

const ANIM_FLY := 0
const ANIM_HURT := 1
const ANIM_DEFEAT := 2
const FRAME_STEP := 100

## Inclinación visual: hasta ±25 grados, 4 por tick, vuelve a 0 sin pulsar.
const TILT_MAX_DEG := 25
const TILT_STEP_DEG := 4

var player: FlightPlayer = null
var sprite: Sprite2D = null
var current_anim: int = ANIM_FLY
var current_frame: int = 0
var tilt_deg: int = 0

var _anims: Dictionary = {} # anim_id -> {textures: Array[Texture2D], hotspots: Array[Vector2i], speed: int, loop: bool}
var _accum: int = 0


func setup(p_assets: FlightSceneAssets, p_player: FlightPlayer, p_object_handle: int, p_death_handle: int = -1) -> bool:
	if p_assets == null or not p_assets.is_valid() or p_player == null:
		return false
	player = p_player
	_anims.clear()
	for anim_id in [ANIM_FLY, ANIM_HURT]:
		var raw := p_assets.object_animation(p_object_handle, anim_id, 0)
		if raw.is_empty():
			if anim_id == ANIM_FLY:
				return false
			continue
		if not _store_anim(p_assets, anim_id, raw, 80):
			return false

	if p_death_handle >= 0:
		var raw_death := p_assets.object_first_animation(p_death_handle)
		if not raw_death.is_empty():
			_store_anim(p_assets, ANIM_DEFEAT, raw_death, 50)

	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)

	current_anim = ANIM_FLY
	current_frame = 0
	_accum = 0
	tilt_deg = 0
	_apply_visual()
	return true


func _store_anim(p_assets: FlightSceneAssets, anim_id: int, raw: Dictionary, default_speed: int) -> bool:
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2i] = []
	for img_id in raw.get("frames", []):
		var tex := p_assets.load_image_texture(int(img_id))
		if tex == null:
			return false
		textures.append(tex)
		hotspots.append(p_assets.image_hotspot(int(img_id)))
	if textures.is_empty():
		return false
	_anims[anim_id] = {
		"textures": textures,
		"hotspots": hotspots,
		"speed": maxi(1, int(raw.get("speed", default_speed))),
		"loop": bool(raw.get("loop", true)) or anim_id == ANIM_HURT,
	}
	return true


## Avanza un tick de dibujo (60 Hz) leyendo el estado de FlightPlayer.
func tick() -> void:
	if not is_instance_valid(player) or sprite == null:
		return

	if player.state == FlightPlayer.State.DEFEATED:
		tilt_deg = 0
		if _anims.has(ANIM_DEFEAT) and current_anim != ANIM_DEFEAT:
			current_anim = ANIM_DEFEAT
			current_frame = 0
			_accum = 0
		_apply_visual()
		return

	var target_tilt := 0
	if player.vertical_input < 0:
		target_tilt = -TILT_MAX_DEG
	elif player.vertical_input > 0:
		target_tilt = TILT_MAX_DEG
	if tilt_deg < target_tilt:
		tilt_deg = mini(tilt_deg + TILT_STEP_DEG, target_tilt)
	elif tilt_deg > target_tilt:
		tilt_deg = maxi(tilt_deg - TILT_STEP_DEG, target_tilt)

	var desired_anim := ANIM_HURT if (player.hurt_timer > 0 and _anims.has(ANIM_HURT)) else ANIM_FLY
	if desired_anim != current_anim:
		current_anim = desired_anim
		current_frame = 0
		_accum = 0
	else:
		var anim: Dictionary = _anims[current_anim]
		var textures: Array = anim["textures"]
		if textures.size() > 1:
			_accum += int(anim["speed"])
			while _accum >= FRAME_STEP:
				_accum -= FRAME_STEP
				if bool(anim["loop"]):
					current_frame = (current_frame + 1) % textures.size()
				else:
					current_frame = mini(current_frame + 1, textures.size() - 1)

	_apply_visual()


func _apply_visual() -> void:
	var anim: Dictionary = _anims[current_anim]
	var textures: Array = anim["textures"]
	var hotspots: Array = anim["hotspots"]
	var idx := clampi(current_frame, 0, textures.size() - 1)
	sprite.visible = not player.gone
	sprite.texture = textures[idx] as Texture2D
	var hs: Vector2i = hotspots[idx]
	# Pivot en el hotspot: al rotar con tilt_deg gira alrededor del centro del sprite.
	sprite.offset = Vector2(-hs.x, -hs.y)
	sprite.position = Vector2(roundi(player.x_px()), roundi(player.collision_y_px()))
	sprite.rotation_degrees = float(tilt_deg)
