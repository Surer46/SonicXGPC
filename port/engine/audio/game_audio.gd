class_name GameAudio
extends Node
## Base de reproducción de audio del juego (A90).
##
## Gestiona los buses Music y Effects bajo Master (creándolos por código si no
## existen), un reproductor único de música y un grupo fijo de reproductores de
## efectos que pueden sonar a la vez. La simulación nunca conoce este módulo.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_EFFECTS := &"Effects"
const EFFECT_PLAYER_COUNT := 8
const SILENT_DB := -80.0

static var _shared: GameAudio = null

var _music_player: AudioStreamPlayer = null
var _effect_players: Array[AudioStreamPlayer] = []
var _next_effect_index: int = 0

var _current_music_id: String = ""
var _music_duration: float = 0.0
var _music_loop: bool = false
var _persist_music: bool = false
var _music_scene: Node = null

var _last_effect_player: AudioStreamPlayer = null
var _last_effect_id: String = ""
var _last_effect_duration: float = 0.0


static func ensure_buses() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_EFFECTS)


static func _ensure_bus(bus_name: StringName) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return idx
	var new_idx := AudioServer.bus_count
	AudioServer.add_bus(new_idx)
	AudioServer.set_bus_name(new_idx, bus_name)
	AudioServer.set_bus_send(new_idx, BUS_MASTER)
	return new_idx


static func shared() -> GameAudio:
	ensure_buses()
	if _shared == null or not is_instance_valid(_shared):
		_shared = GameAudio.new()
		_shared.name = "GameAudio"
		var loop := Engine.get_main_loop()
		if loop is SceneTree:
			var root := (loop as SceneTree).root
			if root != null:
				root.add_child(_shared)
	return _shared


static func reset_shared() -> void:
	if _shared != null and is_instance_valid(_shared):
		_shared.stop_all()


static func apply_volume_settings() -> void:
	var s := UserSettings.active()
	_apply_bus_volume(BUS_MUSIC, s.music_volume)
	_apply_bus_volume(BUS_EFFECTS, s.sfx_volume)


static func volume_to_db(volume: int) -> float:
	var clamped := UserSettings.sanitize_volume(volume)
	if clamped <= UserSettings.MIN_VOLUME:
		return SILENT_DB
	return linear_to_db(float(clamped) / float(UserSettings.MAX_VOLUME))


static func _apply_bus_volume(bus_name: StringName, volume: int) -> void:
	var idx := _ensure_bus(bus_name)
	var clamped := UserSettings.sanitize_volume(volume)
	if clamped <= UserSettings.MIN_VOLUME:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, SILENT_DB)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, volume_to_db(clamped))


func _init() -> void:
	ensure_buses()
	_build_players()
	UserSettings.subscribe(self, _on_settings_changed)
	apply_volume_settings()


func _on_settings_changed() -> void:
	apply_volume_settings()


func _process(_delta: float) -> void:
	if _current_music_id == "":
		return
	if is_inside_tree() and _music_scene != null:
		var tree := get_tree()
		if tree != null and tree.current_scene != _music_scene and not _persist_music:
			stop_music()


func play_music(id: String, loop: bool = true, persist_between_screens: bool = false) -> bool:
	ensure_buses()
	stop_music()
	var stream := AudioCatalog.load_stream(id, loop)
	if stream == null:
		return false
	_music_player.bus = BUS_MUSIC
	_music_player.stream = stream
	_current_music_id = id
	_music_loop = loop
	_persist_music = persist_between_screens
	var stream_len := stream.get_length()
	_music_duration = stream_len if stream_len > 0.0 else AudioCatalog.duration_seconds(id)
	_music_scene = get_tree().current_scene if is_inside_tree() and get_tree() != null else null
	if _music_player.is_inside_tree():
		_music_player.play(0.0)
	return true


func stop_music() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	_current_music_id = ""
	_music_duration = 0.0
	_music_loop = false
	_persist_music = false
	_music_scene = null


func play_effect(id: String) -> bool:
	ensure_buses()
	var stream := AudioCatalog.load_stream(id, false)
	if stream == null:
		return false
	var player := _acquire_effect_player()
	if player == null:
		return false
	player.bus = BUS_EFFECTS
	player.stream = stream
	if player.is_inside_tree():
		player.play(0.0)
	_last_effect_player = player
	_last_effect_id = id
	var stream_len := stream.get_length()
	_last_effect_duration = stream_len if stream_len > 0.0 else AudioCatalog.duration_seconds(id)
	return true


func stop_effects() -> void:
	for player in _effect_players:
		if player != null:
			player.stop()
			player.stream = null
	_last_effect_player = null
	_last_effect_id = ""
	_last_effect_duration = 0.0


func stop_all() -> void:
	stop_music()
	stop_effects()


func on_screen_exit() -> void:
	stop_effects()
	if not _persist_music:
		stop_music()


func is_music_playing() -> bool:
	if _current_music_id == "" or _music_player == null:
		return false
	if _music_player.is_inside_tree():
		return _music_player.playing
	return _music_player.stream != null


func current_music_id() -> String:
	return _current_music_id if is_music_playing() else ""


func is_music_looping() -> bool:
	return _music_loop if is_music_playing() else false


func persist_music() -> bool:
	return _persist_music if is_music_playing() else false


func music_position() -> float:
	if not is_music_playing():
		return 0.0
	if _music_player.is_inside_tree():
		return maxf(_music_player.get_playback_position(), 0.0)
	return 0.0


func music_duration() -> float:
	return _music_duration if is_music_playing() else 0.0


func is_effect_playing() -> bool:
	if _last_effect_id == "" or _last_effect_player == null:
		return false
	if _last_effect_player.is_inside_tree():
		return _last_effect_player.playing
	return _last_effect_player.stream != null


func last_effect_id() -> String:
	return _last_effect_id if is_effect_playing() else ""


func last_effect_position() -> float:
	if not is_effect_playing():
		return 0.0
	if _last_effect_player.is_inside_tree():
		return maxf(_last_effect_player.get_playback_position(), 0.0)
	return 0.0


func last_effect_duration() -> float:
	return _last_effect_duration if is_effect_playing() else 0.0


func active_effect_count() -> int:
	var count := 0
	for player in _effect_players:
		if player == null:
			continue
		if player.is_inside_tree():
			if player.playing:
				count += 1
		elif player.stream != null:
			count += 1
	return count


func music_player() -> AudioStreamPlayer:
	return _music_player


func effect_players() -> Array[AudioStreamPlayer]:
	return _effect_players.duplicate()


func _build_players() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = BUS_MUSIC
	add_child(_music_player)

	_effect_players.clear()
	for i in EFFECT_PLAYER_COUNT:
		var p := AudioStreamPlayer.new()
		p.name = "EffectPlayer%d" % i
		p.bus = BUS_EFFECTS
		add_child(p)
		_effect_players.append(p)


func _acquire_effect_player() -> AudioStreamPlayer:
	if _effect_players.is_empty():
		return null
	for i in _effect_players.size():
		var idx := (_next_effect_index + i) % _effect_players.size()
		var candidate := _effect_players[idx]
		var busy := candidate.playing if candidate.is_inside_tree() else (candidate.stream != null)
		if not busy:
			_next_effect_index = (idx + 1) % _effect_players.size()
			return candidate
	var chosen := _effect_players[_next_effect_index]
	_next_effect_index = (_next_effect_index + 1) % _effect_players.size()
	return chosen
