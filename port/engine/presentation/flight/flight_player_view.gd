class_name FlightPlayerView
extends Node2D
## Vista del jugador en vuelo (A93 / A96): sprite recto con hotspot, sin
## suavizado, animaciones 0 (volar), 1 (golpe) y 2 (derrota), y forma Hyper o
## Super controlada por UserSettings.doomsday_form a través de HyperPalette.
##
## SOLO DIBUJO: lee FlightPlayer y nunca modifica la simulación.

const ANIM_FLY := 0
const ANIM_HURT := 1
const ANIM_DEFEAT := 2
const FRAME_STEP := 100

var player: FlightPlayer = null
var sprite: Sprite2D = null
var hyper_trail: HyperTrail = null
## Copias de la estela de Hyper (las de `hyper_trail`).
var trail_sprites: Array[Sprite2D] = []
var sparkles_view: FlightSparklesView = null
var current_anim: int = ANIM_FLY
var current_frame: int = 0
var color_tick: int = 0
var hyper_enabled: bool = true

var _anims: Dictionary = {} # anim_id -> {textures: Array[Texture2D], hotspots: Array[Vector2i], speed: int, loop: bool}
var _accum: int = 0
var _sprite_material: ShaderMaterial = null


func setup(p_assets: FlightSceneAssets, p_player: FlightPlayer, p_object_handle: int, p_death_handle: int = -1, p_sparkle_handle: int = FlightSparklesView.DEFAULT_SPARKLE_HANDLE, p_scene_json_path: String = "") -> bool:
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

	_ensure_nodes()
	# Un handle negativo monta la vista sin destellos.
	if p_sparkle_handle >= 0 and sparkles_view != null:
		sparkles_view.setup(p_assets, p_player, p_scene_json_path)
	UserSettings.subscribe(self, _on_settings_changed)

	current_anim = ANIM_FLY
	current_frame = 0
	_accum = 0
	color_tick = 0
	hyper_trail.clear()
	hyper_enabled = HyperPalette.is_hyper()

	_record_history_if_active()
	_apply_visual()
	return true


func _ensure_nodes() -> void:
	if hyper_trail == null:
		# Antes de Sonic para dibujarse siempre detrás.
		hyper_trail = HyperTrail.new()
		hyper_trail.name = "HyperTrail"
		add_child(hyper_trail)
		hyper_trail.setup()
		trail_sprites = hyper_trail.sprites

	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.z_index = 0
		_sprite_material = HyperPalette.create_material(Color.WHITE, true)
		add_child(sprite)

	if sparkles_view == null:
		sparkles_view = FlightSparklesView.new()
		sparkles_view.name = "Sparkles"
		add_child(sparkles_view)


func _on_settings_changed() -> void:
	hyper_enabled = HyperPalette.is_hyper()
	if is_instance_valid(player) and sprite != null and _anims.has(current_anim):
		_apply_visual()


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

	color_tick += 1

	if player.state == FlightPlayer.State.DEFEATED:
		if _anims.has(ANIM_DEFEAT) and current_anim != ANIM_DEFEAT:
			current_anim = ANIM_DEFEAT
			current_frame = 0
			_accum = 0
		hyper_trail.clear()
		_apply_visual()
		if sparkles_view != null:
			sparkles_view.tick()
		return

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

	_record_history_if_active()
	_apply_visual()
	if sparkles_view != null:
		sparkles_view.tick()


func _can_show_trails() -> bool:
	if not is_instance_valid(player):
		return false
	return not player.gone \
			and player.state != FlightPlayer.State.DEFEATED \
			and player.hurt_timer <= 0


func _record_history_if_active() -> void:
	if not _can_show_trails():
		hyper_trail.clear()
		return
	var anim: Dictionary = _anims[current_anim]
	var textures: Array = anim["textures"]
	var hotspots: Array = anim["hotspots"]
	var idx := clampi(current_frame, 0, textures.size() - 1)
	hyper_trail.record(
		textures[idx] as Texture2D,
		hotspots[idx] as Vector2i,
		Vector2(roundi(player.x_px()), roundi(player.collision_y_px())),
		HyperPalette.tint_for_tick(color_tick)
	)


func current_tint() -> Color:
	return HyperPalette.tint_for_tick(color_tick)


func trail_tint(index: int) -> Color:
	return hyper_trail.copy_tint(index) if hyper_trail != null else Color.WHITE


func _apply_visual() -> void:
	var anim: Dictionary = _anims[current_anim]
	var textures: Array = anim["textures"]
	var hotspots: Array = anim["hotspots"]
	var idx := clampi(current_frame, 0, textures.size() - 1)
	sprite.visible = not player.gone
	sprite.texture = textures[idx] as Texture2D
	var hs: Vector2i = hotspots[idx]
	sprite.offset = Vector2(-hs.x, -hs.y)
	sprite.position = Vector2(roundi(player.x_px()), roundi(player.collision_y_px()))
	sprite.rotation_degrees = 0.0

	if hyper_enabled:
		HyperPalette.update_material(_sprite_material, HyperPalette.tint_for_tick(color_tick), true)
		sprite.material = _sprite_material
	else:
		sprite.material = null

	hyper_trail.refresh(hyper_enabled and _can_show_trails())
