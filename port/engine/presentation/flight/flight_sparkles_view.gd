class_name FlightSparklesView
extends Node2D
## Vista de destellos del jugador en vuelo (A104 / A109 / A127):
## - Forma Hyper: estrellas de HyperStars alrededor de Sonic.
## - Forma Super (opcional, UserSettings.super_stars): una estrella blanca
##   «starl 4» periódica por detrás de Sonic que se desplaza a la izquierda
##   mientras recorre una vez su animación y desaparece al acabar.
##
## SOLO DIBUJO: lee FlightPlayer y UserSettings, nunca modifica la simulación.

const DEFAULT_SPARKLE_HANDLE := HyperStars.STAR_HANDLE
const FRAME_STEP := 100
const DEFAULT_ANIM_SPEED := 49

const Z_BEHIND := -1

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
var hyper_stars: HyperStars = null
var super_entries: Array[Dictionary] = []
var hyper_enabled: bool = true
var super_stars_enabled: bool = true

var _textures: Array[Texture2D] = []
var _hotspots: Array[Vector2i] = []
var _anim_speed: int = DEFAULT_ANIM_SPEED
var _super_spawn_ticks: int = 0
var _super_spawn_index: int = 0


func setup(_p_assets: FlightSceneAssets, p_player: FlightPlayer, p_sparkle_handle: int = DEFAULT_SPARKLE_HANDLE, p_scene_json_path: String = "") -> bool:
	if p_player == null:
		return false

	var anim_data := PlayerAnimationData.for_object(p_sparkle_handle)
	if anim_data == null:
		return false
	var dir := anim_data.get_direction(HyperStars.STAR_ANIM_ID, HyperStars.STAR_DIRECTION)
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

	if hyper_stars == null:
		hyper_stars = HyperStars.new()
		hyper_stars.name = "HyperStars"
		add_child(hyper_stars)
	if not hyper_stars.setup(p_scene_json_path):
		return false
	_clear_super_entries()
	UserSettings.subscribe(self, _on_settings_changed)

	_super_spawn_ticks = 0
	_super_spawn_index = 0
	hyper_enabled = HyperPalette.is_hyper()
	super_stars_enabled = UserSettings.is_super_stars_enabled()

	hyper_stars.reset()
	_step_hyper()
	return true


func _on_settings_changed() -> void:
	var new_hyper := HyperPalette.is_hyper()
	var new_super_stars := UserSettings.is_super_stars_enabled()
	var form_changed := new_hyper != hyper_enabled
	hyper_enabled = new_hyper
	super_stars_enabled = new_super_stars
	if form_changed:
		_super_spawn_ticks = 0
		hyper_stars.reset()
		_step_hyper()
	if hyper_enabled or not super_stars_enabled:
		_clear_super_entries()
		_super_spawn_ticks = 0


func _on_boost_started() -> void:
	_super_spawn_ticks = 0


## Avanza un tick de dibujo (60 Hz) leyendo el estado de FlightPlayer.
func tick() -> void:
	if not is_instance_valid(player) or _textures.is_empty():
		return

	_step_hyper()
	if hyper_enabled or not _is_player_active():
		_clear_super_entries()
		_super_spawn_ticks = 0
	else:
		_step_super()


func _is_player_active() -> bool:
	return is_instance_valid(player) \
			and player.state == FlightPlayer.State.ACTIVE \
			and not player.gone


func _should_show_hyper() -> bool:
	if not is_instance_valid(player) or player.gone:
		return false
	match player.state:
		FlightPlayer.State.ENTERING:
			return player.entry_phase != FlightPlayer.EntryPhase.WAITING_BOSS
		FlightPlayer.State.ACTIVE:
			return true
		FlightPlayer.State.VICTORY:
			return not player.victory_exited_screen
		_:
			return false


func _step_hyper() -> void:
	hyper_stars.tick(hyper_center(), hyper_enabled and _should_show_hyper())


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


func visible_hyper_count() -> int:
	return hyper_stars.visible_count() if hyper_stars != null else 0


func active_super_count() -> int:
	return super_entries.size()
