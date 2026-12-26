class_name GameAudio
extends Node
## Base de reproducción de audio del juego (A90).
##
## Gestiona los buses Music y Effects bajo Master (creándolos por código si no
## existen), un reproductor único de música y un grupo fijo de reproductores de
## efectos que pueden sonar a la vez. La simulación nunca conoce este módulo.
## Cada efecto sale por el EffectBackend si este lo acepta (A177) y, si no, por
## un reproductor de Godot: nunca por los dos.
##
## Hay efectos de partida y de interfaz (A213). Los de interfaz tienen sus
## propios reproductores: la pausa no los toca y stop_effects() los respeta;
## solo stop_all() (o pedirlo) los corta.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_EFFECTS := &"Effects"
## Envían a Effects (heredan su volumen) con paneo total a un lado.
const BUS_EFFECTS_LEFT := &"EffectsLeft"
const BUS_EFFECTS_RIGHT := &"EffectsRight"
const SIDE_LEFT_CHANNEL := -1
const SIDE_CENTER_CHANNEL := 0
const SIDE_RIGHT_CHANNEL := 1
## Demo39 (1,25 s) se pide cada 9 ticks en la caída de Angel Island: 9 a la vez.
const EFFECT_PLAYER_COUNT := 12
const INTERFACE_PLAYER_COUNT := 4
const SILENT_DB := -80.0

static var _shared: GameAudio = null

var _music_player: AudioStreamPlayer = null
var _effect_players: Array[AudioStreamPlayer] = []
var _next_effect_index: int = 0
var _interface_players: Array[AudioStreamPlayer] = []
var _next_interface_index: int = 0

var _current_music_id: String = ""
var _music_duration: float = 0.0
var _music_loop: bool = false
var _persist_music: bool = false
var _music_scene: Node = null
var _music_volume: int = 100
var _music_paused: bool = false
var _music_start_position: float = 0.0

var _last_effect_player: AudioStreamPlayer = null
var _last_effect_id: String = ""
var _last_effect_duration: float = 0.0
## Segundo del archivo en que empezó (silencio inicial saltado).
var _last_effect_start: float = 0.0

## Por reproductor de efectos: id que tiene puesto y si está en bucle.
var _effect_ids: Dictionary = {}
var _looping: Dictionary = {}
var _effects_paused := false

var _backend: EffectBackend = null
## Voz del backend del último efecto; 0 si salió por un reproductor.
var _last_effect_voice := 0


static func ensure_buses() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_EFFECTS)
	_ensure_pan_bus(BUS_EFFECTS_LEFT, -1.0)
	_ensure_pan_bus(BUS_EFFECTS_RIGHT, 1.0)


static func _ensure_pan_bus(bus_name: StringName, pan: float) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	var idx := _ensure_bus(bus_name)
	AudioServer.set_bus_send(idx, BUS_EFFECTS)
	var panner := AudioEffectPanner.new()
	panner.pan = pan
	AudioServer.add_bus_effect(idx, panner)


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


## Volumen relativo de una pista (escala 0..100 de Fusion) sobre el bus Music.
static func track_volume_to_db(volume: int) -> float:
	var clamped := clampi(volume, 0, 100)
	if clamped <= 0:
		return SILENT_DB
	return linear_to_db(float(clamped) / 100.0)


static func _apply_bus_volume(bus_name: StringName, volume: int) -> void:
	var idx := _ensure_bus(bus_name)
	var clamped := UserSettings.sanitize_volume(volume)
	if clamped <= UserSettings.MIN_VOLUME:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, SILENT_DB)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, volume_to_db(clamped))


func _init(backend: EffectBackend = null) -> void:
	ensure_buses()
	_build_players()
	_backend = backend if backend != null else _create_backend()
	UserSettings.subscribe(self, _on_settings_changed)
	_on_settings_changed()


## Única elección de plataforma de los efectos.
static func _create_backend() -> EffectBackend:
	if OS.has_feature("android"):
		var pool := AndroidEffectBackend.create_pool()
		if pool != null:
			var android := AndroidEffectBackend.new(pool)
			android.prepare_all()
			return android
	return EffectBackend.new()


## El backend no pasa por los buses: recibe el volumen aparte.
func _on_settings_changed() -> void:
	apply_volume_settings()
	var volume := UserSettings.sanitize_volume(UserSettings.active().sfx_volume)
	_backend.set_volume(float(volume) / float(UserSettings.MAX_VOLUME))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_backend.set_app_paused(true)
		NOTIFICATION_APPLICATION_RESUMED:
			_backend.set_app_paused(false)
		NOTIFICATION_PREDELETE:
			_backend.release()


func _process(_delta: float) -> void:
	_backend.update()
	if _current_music_id == "":
		return
	if is_inside_tree() and _music_scene != null:
		var tree := get_tree()
		if tree != null and tree.current_scene != _music_scene and not _persist_music:
			stop_music()


func play_music(id: String, loop: bool = true, persist_between_screens: bool = false,
		volume: int = 100, from_position: float = 0.0) -> bool:
	ensure_buses()
	stop_music()
	var resolved := AudioCatalog.resolve(id)
	if resolved == "":
		return false
	var stream := AudioCatalog.load_stream(resolved, loop)
	if stream == null:
		return false
	_music_player.bus = BUS_MUSIC
	_music_player.stream = stream
	_music_volume = clampi(volume, 0, 100)
	_music_player.volume_db = track_volume_to_db(_music_volume)
	_music_paused = false
	_music_player.stream_paused = false
	_current_music_id = resolved
	_music_loop = loop
	_persist_music = persist_between_screens
	var stream_len := stream.get_length()
	_music_duration = stream_len if stream_len > 0.0 else AudioCatalog.duration_seconds(resolved)
	_music_start_position = maxf(from_position, 0.0)
	_music_scene = get_tree().current_scene if is_inside_tree() and get_tree() != null else null
	if _music_player.is_inside_tree():
		_music_player.play(_music_start_position)
	return true


func stop_music() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
		_music_player.stream_paused = false
	_current_music_id = ""
	_music_duration = 0.0
	_music_loop = false
	_persist_music = false
	_music_scene = null
	_music_volume = 100
	_music_paused = false
	_music_start_position = 0.0


func set_music_volume(volume: int) -> void:
	_music_volume = clampi(volume, 0, 100)
	if _music_player != null:
		_music_player.volume_db = track_volume_to_db(_music_volume)


func music_volume() -> int:
	return _music_volume if is_music_playing() else 0


func set_music_paused(paused: bool) -> void:
	_music_paused = paused
	if _music_player != null:
		_music_player.stream_paused = paused


func music_paused() -> bool:
	return _music_paused


func music_start_position() -> float:
	return _music_start_position if is_music_playing() else 0.0


## key: id o nombre de Fusion. side: SIDE_*_CHANNEL. Un bucle que ya suena no se
## apila. volume: 0..100, solo para esta reproducción. track: false deja intactos
## los datos de «último efecto» (is_effect_playing() y compañía). interface:
## efecto de interfaz, suena entero aunque la partida esté en pausa.
func play_effect(key: String, side: int = SIDE_CENTER_CHANNEL, loop: bool = false,
		volume: int = 100, track: bool = true, interface: bool = false) -> bool:
	ensure_buses()
	var stream := AudioCatalog.load_stream(key, loop)
	if stream == null:
		return false
	var id := AudioCatalog.find_id(key)
	if loop:
		if _backend.has_loop(id):
			return true
		for other: AudioStreamPlayer in _looping:
			if _effect_ids.get(other) == id:
				return true
	var start := SampleLeadIn.start_seconds(id, loop)
	var gain := clampi(volume, 0, 100) / 100.0
	var voice := _backend.play(id, 0.0 if side == SIDE_RIGHT_CHANNEL else gain,
		0.0 if side == SIDE_LEFT_CHANNEL else gain, loop, interface)
	var player: AudioStreamPlayer = null
	if voice == 0:
		player = _play_on_player(stream, id, side, loop, volume, start, interface)
		if player == null:
			return false
	if track:
		_last_effect_start = start
		_last_effect_player = player
		_last_effect_voice = voice
		_last_effect_id = id
		var stream_len := stream.get_length()
		var total := stream_len if stream_len > 0.0 else AudioCatalog.duration_seconds(id)
		_last_effect_duration = total - start
	return true


func _play_on_player(stream: AudioStream, id: String, side: int, loop: bool,
		volume: int, start: float, interface: bool) -> AudioStreamPlayer:
	var player := _acquire_effect_player(interface)
	if player == null:
		return null
	player.bus = BUS_EFFECTS
	if side == SIDE_LEFT_CHANNEL:
		player.bus = BUS_EFFECTS_LEFT
	elif side == SIDE_RIGHT_CHANNEL:
		player.bus = BUS_EFFECTS_RIGHT
	player.stream = stream
	# Siempre se fija: el reproductor reutilizado no hereda el volumen anterior.
	player.volume_db = track_volume_to_db(volume)
	_effect_ids[player] = id
	if loop:
		_looping[player] = true
	else:
		_looping.erase(player)
	if player.is_inside_tree():
		player.play(start)
		player.stream_paused = _effects_paused and not interface
	return player


## Para todas las copias de una muestra (id o nombre de Fusion).
func stop_sample(key: String) -> void:
	var id := AudioCatalog.resolve(key)
	if id == "":
		return
	_backend.stop_sample(id)
	for player: AudioStreamPlayer in _effect_ids.keys():
		if _effect_ids[player] == id:
			_release_effect_player(player)


## Cuántas copias de esa muestra están puestas ahora mismo.
func sample_count(key: String) -> int:
	var id := AudioCatalog.find_id(key)
	if id == "":
		return 0
	var count := _backend.count(id)
	for player: AudioStreamPlayer in _effect_ids:
		if _effect_ids[player] == id and _is_busy(player):
			count += 1
	return count


## Solo los efectos de partida: los de interfaz no se pausan.
func set_effects_paused(paused: bool) -> void:
	_effects_paused = paused
	_backend.set_paused(paused)
	for player in _effect_players:
		player.stream_paused = paused


func effects_paused() -> bool:
	return _effects_paused


## Congela (o reanuda en su punto) la música y los efectos: menú de pausa.
func set_gameplay_paused(paused: bool) -> void:
	set_music_paused(paused)
	set_effects_paused(paused)


func _release_effect_player(player: AudioStreamPlayer) -> void:
	player.stop()
	player.stream = null
	player.bus = BUS_EFFECTS
	_effect_ids.erase(player)
	_looping.erase(player)


func _is_busy(player: AudioStreamPlayer) -> bool:
	if player.is_inside_tree():
		return player.playing or player.stream_paused
	return player.stream != null


## Corta los efectos de partida; los de interfaz solo si include_interface.
func stop_effects(include_interface: bool = false) -> void:
	_backend.stop_all(include_interface)
	for player in (_all_effect_players() if include_interface else _effect_players):
		if player != null:
			_release_effect_player(player)
	_effects_paused = false
	_last_effect_player = null
	_last_effect_voice = 0
	_last_effect_id = ""
	_last_effect_duration = 0.0
	_last_effect_start = 0.0


func stop_all() -> void:
	stop_music()
	stop_effects(true)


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
	return _music_start_position


func music_duration() -> float:
	return _music_duration if is_music_playing() else 0.0


func is_effect_playing() -> bool:
	if _last_effect_voice != 0:
		return _backend.is_playing(_last_effect_voice)
	if _last_effect_id == "" or _last_effect_player == null:
		return false
	if _last_effect_player.is_inside_tree():
		return _last_effect_player.playing
	return _last_effect_player.stream != null


func last_effect_id() -> String:
	return _last_effect_id if is_effect_playing() else ""


## Segundo del archivo en que empezó el último efecto.
func last_effect_start() -> float:
	return _last_effect_start if is_effect_playing() else 0.0


## Contada desde el punto de arranque, como last_effect_duration().
func last_effect_position() -> float:
	if not is_effect_playing():
		return 0.0
	if _last_effect_voice != 0:
		return _backend.position(_last_effect_voice)
	if _last_effect_player.is_inside_tree():
		return maxf(_last_effect_player.get_playback_position() - _last_effect_start, 0.0)
	return 0.0


func last_effect_duration() -> float:
	return _last_effect_duration if is_effect_playing() else 0.0


func active_effect_count() -> int:
	var count := _backend.count()
	for player in _all_effect_players():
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


func interface_players() -> Array[AudioStreamPlayer]:
	return _interface_players.duplicate()


func _all_effect_players() -> Array[AudioStreamPlayer]:
	return _effect_players + _interface_players


func _build_players() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = BUS_MUSIC
	add_child(_music_player)

	_build_pool(_effect_players, "EffectPlayer", EFFECT_PLAYER_COUNT)
	_build_pool(_interface_players, "InterfacePlayer", INTERFACE_PLAYER_COUNT)


func _build_pool(pool: Array[AudioStreamPlayer], prefix: String, count: int) -> void:
	pool.clear()
	for i in count:
		var p := AudioStreamPlayer.new()
		p.name = "%s%d" % [prefix, i]
		p.bus = BUS_EFFECTS
		add_child(p)
		pool.append(p)


## Cada clase de efecto roba solo de sus reproductores: un sonido de interfaz
## nunca quita el suyo a un efecto de partida congelado.
func _acquire_effect_player(interface: bool) -> AudioStreamPlayer:
	var pool := _interface_players if interface else _effect_players
	var first := _next_interface_index if interface else _next_effect_index
	var chosen := -1
	for i in pool.size():
		var idx := (first + i) % pool.size()
		if not _is_busy(pool[idx]):
			chosen = idx
			break
	# Todos ocupados: se roba el siguiente que no sea un bucle.
	if chosen < 0:
		for i in pool.size():
			var idx := (first + i) % pool.size()
			if not _looping.has(pool[idx]):
				chosen = idx
				break
	if chosen < 0:
		return null
	if interface:
		_next_interface_index = (chosen + 1) % pool.size()
	else:
		_next_effect_index = (chosen + 1) % pool.size()
	return pool[chosen]
