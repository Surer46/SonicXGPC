class_name FlightSparklesView
extends Node2D
## Vista de destellos del jugador en vuelo (A104):
## - Forma Hyper: 3 destellos orbitales separados 120° alrededor de Sonic,
##   detrás en la mitad superior y delante en la inferior, teñidos con HyperPalette.
## - Forma Super: estela fija en pantalla cada 4 ticks durante el impulso
##   (boost_timer > 0), detrás de Sonic, reproduciendo una vez su animación.
##
## SOLO DIBUJO: lee FlightPlayer y UserSettings, nunca modifica la simulación.

const DEFAULT_SPARKLE_HANDLE := 761
const SPARKLE_ANIM_ID := 4
const FRAME_STEP := 100
const DEFAULT_ANIM_SPEED := 15

const Z_BEHIND := -1
const Z_FRONT := 1

const HYPER_COUNT := 3
const HYPER_RADIUS_PX := 20.0
const HYPER_ORBIT_PERIOD_TICKS := 32
const HYPER_ANGLE_STEP := TAU / float(HYPER_ORBIT_PERIOD_TICKS)
const HYPER_SPACING_RAD := TAU / float(HYPER_COUNT)
const HYPER_CENTER_OFFSET := Vector2(-4.0, -6.0)

const SUPER_SPAWN_INTERVAL_TICKS := 4
const SUPER_SPAWN_OFFSET_X := -20.0
const SUPER_SPAWN_CENTER_Y := -6.0
const SUPER_SPAWN_OFFSETS_Y: Array[int] = [-6, 6, -3, 3]

var player: FlightPlayer = null
var hyper_sprites: Array[Sprite2D] = []
var super_entries: Array[Dictionary] = []
var hyper_angle: float = 0.0
var hyper_enabled: bool = true
var color_tick: int = 0

var _textures: Array[Texture2D] = []
var _hotspots: Array[Vector2i] = []
var _anim_speed: int = DEFAULT_ANIM_SPEED
var _hyper_materials: Array[ShaderMaterial] = []
var _hyper_frame: int = 0
var _hyper_accum: int = 0
var _boost_ticks: int = 0
var _super_spawn_index: int = 0


func setup(p_assets: FlightSceneAssets, p_player: FlightPlayer, p_sparkle_handle: int = DEFAULT_SPARKLE_HANDLE) -> bool:
	if p_assets == null or not p_assets.is_valid() or p_player == null:
		return false

	var raw := p_assets.object_animation(p_sparkle_handle, SPARKLE_ANIM_ID, 0)
	if raw.is_empty():
		raw = p_assets.object_first_animation(p_sparkle_handle)
	if raw.is_empty():
		return false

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

	if is_instance_valid(player) and player != p_player and player.boost_started.is_connected(_on_boost_started):
		player.boost_started.disconnect(_on_boost_started)

	player = p_player
	if not player.boost_started.is_connected(_on_boost_started):
		player.boost_started.connect(_on_boost_started)

	_textures = textures
	_hotspots = hotspots
	_anim_speed = maxi(1, int(raw.get("speed", DEFAULT_ANIM_SPEED)))

	_ensure_hyper_nodes()
	_clear_super_entries()
	UserSettings.subscribe(self, _on_settings_changed)

	hyper_angle = 0.0
	color_tick = 0
	_hyper_frame = 0
	_hyper_accum = 0
	_boost_ticks = 0
	_super_spawn_index = 0
	hyper_enabled = HyperPalette.is_hyper()

	_apply_hyper_visual()
	return true


func _ensure_hyper_nodes() -> void:
	if not hyper_sprites.is_empty():
		return
	hyper_sprites.resize(HYPER_COUNT)
	_hyper_materials.resize(HYPER_COUNT)
	for i in HYPER_COUNT:
		var sp := Sprite2D.new()
		sp.name = "HyperSparkle%d" % i
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.z_index = Z_FRONT
		sp.visible = false
		var mat := HyperPalette.create_material(Color.WHITE, true)
		sp.material = mat
		add_child(sp)
		hyper_sprites[i] = sp
		_hyper_materials[i] = mat


func _on_settings_changed() -> void:
	hyper_enabled = HyperPalette.is_hyper()
	if hyper_enabled:
		_clear_super_entries()
		_boost_ticks = 0
	_apply_hyper_visual()


func _on_boost_started() -> void:
	_boost_ticks = 0


## Avanza un tick de dibujo (60 Hz) leyendo el estado de FlightPlayer.
func tick() -> void:
	if not is_instance_valid(player) or _textures.is_empty():
		return

	color_tick += 1

	if not _is_player_active():
		_hide_hyper()
		_clear_super_entries()
		_boost_ticks = 0
		return

	if hyper_enabled:
		_clear_super_entries()
		_boost_ticks = 0
		_step_hyper()
	else:
		_hide_hyper()
		_step_super()


func _is_player_active() -> bool:
	return is_instance_valid(player) \
			and player.state == FlightPlayer.State.ACTIVE \
			and not player.gone


func _step_hyper() -> void:
	hyper_angle = fposmod(hyper_angle + HYPER_ANGLE_STEP, TAU)
	if _textures.size() > 1:
		_hyper_accum += _anim_speed
		while _hyper_accum >= FRAME_STEP:
			_hyper_accum -= FRAME_STEP
			_hyper_frame = (_hyper_frame + 1) % _textures.size()
	_apply_hyper_visual()


func _apply_hyper_visual() -> void:
	if not hyper_enabled or not _is_player_active() or _textures.is_empty():
		_hide_hyper()
		return
	var center := hyper_center()
	var tint := HyperPalette.tint_for_tick(color_tick)
	for i in HYPER_COUNT:
		var angle := hyper_sparkle_angle(i)
		var frame_idx := (_hyper_frame + i) % _textures.size()
		var hs := _hotspots[frame_idx]
		var sp := hyper_sprites[i]
		sp.visible = true
		sp.texture = _textures[frame_idx]
		sp.offset = Vector2(-hs.x, -hs.y)
		sp.position = Vector2(
			roundf(center.x + cos(angle) * HYPER_RADIUS_PX),
			roundf(center.y + sin(angle) * HYPER_RADIUS_PX)
		)
		sp.z_index = Z_BEHIND if sin(angle) < 0.0 else Z_FRONT
		HyperPalette.update_material(_hyper_materials[i], tint, true)


func _hide_hyper() -> void:
	for sp in hyper_sprites:
		if is_instance_valid(sp):
			sp.visible = false


func _step_super() -> void:
	_advance_super_entries()
	if player.boost_timer > 0:
		if _boost_ticks % SUPER_SPAWN_INTERVAL_TICKS == 0:
			_spawn_super_sparkle()
		_boost_ticks += 1
	else:
		_boost_ticks = 0


func _spawn_super_sparkle() -> void:
	var sp := Sprite2D.new()
	sp.name = "SuperSparkle_%d" % _super_spawn_index
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.z_index = Z_BEHIND
	sp.texture = _textures[0]
	var hs := _hotspots[0]
	sp.offset = Vector2(-hs.x, -hs.y)
	var off_y := float(SUPER_SPAWN_OFFSETS_Y[_super_spawn_index % SUPER_SPAWN_OFFSETS_Y.size()])
	var pos := Vector2(
		roundf(float(roundi(player.x_px())) + SUPER_SPAWN_OFFSET_X),
		roundf(float(roundi(player.collision_y_px())) + SUPER_SPAWN_CENTER_Y + off_y)
	)
	sp.position = pos
	add_child(sp)
	super_entries.append({
		"sprite": sp,
		"position": pos,
		"frame": 0,
		"accum": 0,
	})
	_super_spawn_index += 1


func _advance_super_entries() -> void:
	if super_entries.is_empty():
		return
	var keep: Array[Dictionary] = []
	for e in super_entries:
		var frame := int(e["frame"])
		var accum := int(e["accum"]) + _anim_speed
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame += 1
		var sp: Sprite2D = e["sprite"]
		if frame >= _textures.size():
			if is_instance_valid(sp):
				remove_child(sp)
				sp.free()
			continue
		e["frame"] = frame
		e["accum"] = accum
		sp.texture = _textures[frame]
		var hs := _hotspots[frame]
		sp.offset = Vector2(-hs.x, -hs.y)
		keep.append(e)
	super_entries = keep


func _clear_super_entries() -> void:
	for e in super_entries:
		var sp: Sprite2D = e["sprite"]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	super_entries.clear()


func hyper_center() -> Vector2:
	if not is_instance_valid(player):
		return Vector2.ZERO
	return Vector2(roundi(player.x_px()), roundi(player.collision_y_px())) + HYPER_CENTER_OFFSET


func hyper_sparkle_angle(index: int) -> float:
	return fposmod(hyper_angle + float(index) * HYPER_SPACING_RAD, TAU)


func visible_hyper_count() -> int:
	var n := 0
	for sp in hyper_sprites:
		if is_instance_valid(sp) and sp.visible:
			n += 1
	return n


func active_super_count() -> int:
	return super_entries.size()
