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

## Estelas de Hyper: copias de 4, 8 y 12 ticks atrás, detrás de Sonic y desplazadas a la izquierda.
const TRAIL_DELAYS: Array[int] = [4, 8, 12]
const TRAIL_ALPHAS: Array[float] = [0.6, 0.45, 0.3]
const TRAIL_SCROLL_OFFSETS_X: Array[int] = [12, 24, 36]
const TRAIL_HISTORY_MAX := 13

var player: FlightPlayer = null
var sprite: Sprite2D = null
var trail_sprites: Array[Sprite2D] = []
var sparkles_view: FlightSparklesView = null
var current_anim: int = ANIM_FLY
var current_frame: int = 0
var color_tick: int = 0
var hyper_enabled: bool = true

var _anims: Dictionary = {} # anim_id -> {textures: Array[Texture2D], hotspots: Array[Vector2i], speed: int, loop: bool}
var _accum: int = 0
var _sprite_material: ShaderMaterial = null
var _trail_materials: Array[ShaderMaterial] = []
var _history: Array[Dictionary] = []


func setup(p_assets: FlightSceneAssets, p_player: FlightPlayer, p_object_handle: int, p_death_handle: int = -1, p_sparkle_handle: int = FlightSparklesView.DEFAULT_SPARKLE_HANDLE) -> bool:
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
	if p_sparkle_handle >= 0 and sparkles_view != null:
		sparkles_view.setup(p_assets, p_player, p_sparkle_handle)
	UserSettings.subscribe(self, _on_settings_changed)

	current_anim = ANIM_FLY
	current_frame = 0
	_accum = 0
	color_tick = 0
	_history.clear()
	hyper_enabled = HyperPalette.is_hyper()

	_record_history_if_active()
	_apply_visual()
	return true


func _ensure_nodes() -> void:
	if trail_sprites.is_empty():
		# Añadidos de atrás hacia adelante y antes de Sonic para dibujarse siempre detrás.
		trail_sprites.resize(TRAIL_DELAYS.size())
		_trail_materials.resize(TRAIL_DELAYS.size())
		for i in range(TRAIL_DELAYS.size() - 1, -1, -1):
			var ts := Sprite2D.new()
			ts.name = "Trail%d" % i
			ts.centered = false
			ts.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ts.z_index = -(i + 1)
			ts.visible = false
			var mat := HyperPalette.create_material(Color.WHITE, true)
			ts.material = mat
			add_child(ts)
			trail_sprites[i] = ts
			_trail_materials[i] = mat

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
		_history.clear()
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
		_history.clear()
		return
	var anim: Dictionary = _anims[current_anim]
	var textures: Array = anim["textures"]
	var hotspots: Array = anim["hotspots"]
	var idx := clampi(current_frame, 0, textures.size() - 1)
	_history.append({
		"texture": textures[idx] as Texture2D,
		"hotspot": hotspots[idx] as Vector2i,
		"position": Vector2(roundi(player.x_px()), roundi(player.collision_y_px())),
		"tint": HyperPalette.tint_for_tick(color_tick),
	})
	while _history.size() > TRAIL_HISTORY_MAX:
		_history.pop_front()


func current_tint() -> Color:
	return HyperPalette.tint_for_tick(color_tick)


func trail_tint(index: int) -> Color:
	if index < 0 or index >= _trail_materials.size():
		return Color.WHITE
	var v: Variant = _trail_materials[index].get_shader_parameter("target_tint")
	if v is Vector3:
		var vec := v as Vector3
		return Color(vec.x, vec.y, vec.z, 1.0)
	return Color.WHITE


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

	var show_trails := hyper_enabled and _can_show_trails()
	for i in trail_sprites.size():
		var ts := trail_sprites[i]
		var hist_idx := _history.size() - 1 - TRAIL_DELAYS[i]
		if not show_trails or hist_idx < 0:
			ts.visible = false
			continue
		var entry: Dictionary = _history[hist_idx]
		var e_hs: Vector2i = entry["hotspot"]
		var e_pos: Vector2 = entry["position"]
		var e_tint: Color = entry["tint"]
		ts.visible = true
		ts.texture = entry["texture"] as Texture2D
		ts.offset = Vector2(-e_hs.x, -e_hs.y)
		ts.position = Vector2(e_pos.x - float(TRAIL_SCROLL_OFFSETS_X[i]), e_pos.y)
		ts.rotation_degrees = 0.0
		ts.modulate = Color(1.0, 1.0, 1.0, TRAIL_ALPHAS[i])
		HyperPalette.update_material(_trail_materials[i], e_tint, true)
