class_name FlightSparklesView
extends Node2D
## Vista de destellos del jugador en vuelo (A104 / A109):
## - Forma Hyper: 3 estrellas blancas «starl 4» (handle 903) orbitales
##   separadas 120° alrededor de Sonic, desfasadas un tercio de su animación,
##   detrás en la mitad superior y delante en la inferior.
## - Forma Super (opcional, UserSettings.super_stars): una estrella blanca
##   «starl 4» periódica por detrás de Sonic que se desplaza a la izquierda
##   mientras recorre una vez su animación y desaparece al acabar.
##
## SOLO DIBUJO: lee FlightPlayer y UserSettings, nunca modifica la simulación.

const DEFAULT_SPARKLE_HANDLE := 903
const SPARKLE_ANIM_ID := 0
const SPARKLE_DIRECTION := 0
const FRAME_STEP := 100
const DEFAULT_ANIM_SPEED := 49

const Z_BEHIND := -1
const Z_FRONT := 1

const HYPER_COUNT := 3
## ESTIMADO sobre el vídeo de S3K
const HYPER_RADIUS_PX := 30.0
## ESTIMADO sobre el vídeo de S3K
const HYPER_ORBIT_PERIOD_TICKS := 12
const HYPER_ANGLE_STEP := TAU / float(HYPER_ORBIT_PERIOD_TICKS)
const HYPER_SPACING_RAD := TAU / float(HYPER_COUNT)
const HYPER_CENTER_OFFSET := Vector2(-4.0, -6.0)

## ESTIMADO sobre el vídeo de Sonic 3 A.I.R.
const SUPER_SPAWN_INTERVAL_TICKS := 18
## ESTIMADO sobre el vídeo de Sonic 3 A.I.R.
const SUPER_BOOST_INTERVAL_TICKS := 9
## ESTIMADO sobre el vídeo de Sonic 3 A.I.R.
const SUPER_SPAWN_OFFSET_X := -36.0
## ESTIMADO sobre el vídeo de Sonic 3 A.I.R.
const SUPER_DRIFT_X_PX := 2.0
## ESTIMADO sobre el vídeo de Sonic 3 A.I.R.
const SUPER_SPAWN_CENTER_Y := -6.0
## ESTIMADO sobre el vídeo de Sonic 3 A.I.R.
const SUPER_SPAWN_OFFSETS_Y: Array[int] = [-6, 6, -3, 3]

var player: FlightPlayer = null
var hyper_sprites: Array[Sprite2D] = []
var super_entries: Array[Dictionary] = []
var hyper_angle: float = 0.0
var hyper_enabled: bool = true
var super_stars_enabled: bool = true

var _textures: Array[Texture2D] = []
var _hotspots: Array[Vector2i] = []
var _anim_speed: int = DEFAULT_ANIM_SPEED
var _hyper_frame: int = 0
var _hyper_accum: int = 0
var _super_spawn_ticks: int = 0
var _super_spawn_index: int = 0


func setup(_p_assets: FlightSceneAssets, p_player: FlightPlayer, p_sparkle_handle: int = DEFAULT_SPARKLE_HANDLE) -> bool:
	if p_player == null:
		return false

	var anim_data := PlayerAnimationData.for_object(p_sparkle_handle)
	if anim_data == null:
		return false
	var dir := anim_data.get_direction(SPARKLE_ANIM_ID, SPARKLE_DIRECTION)
	if dir == null or dir.textures.is_empty():
		return false

	if is_instance_valid(player) and player != p_player and player.boost_started.is_connected(_on_boost_started):
		player.boost_started.disconnect(_on_boost_started)

	player = p_player
	if not player.boost_started.is_connected(_on_boost_started):
		player.boost_started.connect(_on_boost_started)

	_textures.assign(dir.textures)
	_hotspots.assign(dir.hotspots)
	_anim_speed = maxi(1, dir.speed)

	_ensure_hyper_nodes()
	_clear_super_entries()
	UserSettings.subscribe(self, _on_settings_changed)

	hyper_angle = 0.0
	_hyper_frame = 0
	_hyper_accum = 0
	_super_spawn_ticks = 0
	_super_spawn_index = 0
	hyper_enabled = HyperPalette.is_hyper()
	super_stars_enabled = UserSettings.is_super_stars_enabled()

	_apply_hyper_visual()
	return true


func _ensure_hyper_nodes() -> void:
	if not hyper_sprites.is_empty():
		return
	hyper_sprites.resize(HYPER_COUNT)
	for i in HYPER_COUNT:
		var sp := Sprite2D.new()
		sp.name = "HyperSparkle%d" % i
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.z_index = Z_FRONT
		sp.visible = false
		add_child(sp)
		hyper_sprites[i] = sp


func _on_settings_changed() -> void:
	var new_hyper := HyperPalette.is_hyper()
	var new_super_stars := UserSettings.is_super_stars_enabled()
	if new_hyper != hyper_enabled:
		_super_spawn_ticks = 0
	hyper_enabled = new_hyper
	super_stars_enabled = new_super_stars
	if hyper_enabled or not super_stars_enabled:
		_clear_super_entries()
		_super_spawn_ticks = 0
	_apply_hyper_visual()


func _on_boost_started() -> void:
	_super_spawn_ticks = 0


## Avanza un tick de dibujo (60 Hz) leyendo el estado de FlightPlayer.
func tick() -> void:
	if not is_instance_valid(player) or _textures.is_empty():
		return

	if not _is_player_active():
		_hide_hyper()
		_clear_super_entries()
		_super_spawn_ticks = 0
		return

	if hyper_enabled:
		_clear_super_entries()
		_super_spawn_ticks = 0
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
	for i in HYPER_COUNT:
		var angle := hyper_sparkle_angle(i)
		var frame_idx := hyper_frame_index(i)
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


func _hide_hyper() -> void:
	for sp in hyper_sprites:
		if is_instance_valid(sp):
			sp.visible = false


func _step_super() -> void:
	if not super_stars_enabled:
		_clear_super_entries()
		_super_spawn_ticks = 0
		return
	_advance_super_entries()
	var interval := SUPER_BOOST_INTERVAL_TICKS if player.boost_timer > 0 else SUPER_SPAWN_INTERVAL_TICKS
	if _super_spawn_ticks == 0 or _super_spawn_ticks >= interval:
		_spawn_super_sparkle()
		_super_spawn_ticks = 1
	else:
		_super_spawn_ticks += 1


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
		var pos: Vector2 = (e["position"] as Vector2) - Vector2(SUPER_DRIFT_X_PX, 0.0)
		e["position"] = pos
		e["frame"] = frame
		e["accum"] = accum
		sp.position = pos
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


func hyper_frame_index(index: int) -> int:
	if _textures.is_empty():
		return 0
	var phase := floori(float(index * _textures.size()) / float(HYPER_COUNT))
	return (_hyper_frame + phase) % _textures.size()


func visible_hyper_count() -> int:
	var n := 0
	for sp in hyper_sprites:
		if is_instance_valid(sp) and sp.visible:
			n += 1
	return n


func active_super_count() -> int:
	return super_entries.size()
