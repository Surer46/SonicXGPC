class_name AndroidEffectBackend
extends EffectBackend
## Efectos por android.media.SoundPool (A177): pista rápida de Android. SoundPool
## no dice qué sigue sonando, así que cada voz se lleva aquí por su duración.

## Voces de partida, y aparte las de interfaz: así ninguna clase roba a la otra.
const MAX_STREAMS := GameAudio.EFFECT_PLAYER_COUNT
const INTERFACE_STREAMS := 4
const STREAM_MUSIC := 3
## Los bucles van por encima para que SoundPool no los robe.
const PRIORITY_EFFECT := 0
const PRIORITY_LOOP := 1
const LOOP_FOREVER := -1
const NO_LOOP := 0
## Cargas por fotograma, para no alargar ninguno.
const LOADS_PER_UPDATE := 4


class Voice:
	var id: String
	var stream: int
	var left: float
	var right: float
	var loop: bool
	var interface: bool
	var start: float
	var length: float


## Segundos de reloj sin contar el tiempo en pausa.
class PausableClock:
	var source: Callable
	var paused := false
	var _since := 0.0
	var _total := 0.0

	func _init(p_source: Callable) -> void:
		source = p_source

	## false si ya estaba así.
	func set_paused(value: bool) -> bool:
		if value == paused:
			return false
		paused = value
		if value:
			_since = source.call()
		else:
			_total += float(source.call()) - _since
		return true

	func now() -> float:
		var clock: float = _since if paused else source.call()
		return clock - _total


var _pool: Object = null
var _game_clock: PausableClock
## El de la interfaz no se detiene con la pausa del juego.
var _interface_clock: PausableClock
var _samples: Dictionary = {}  # id -> {sound, seconds}
var _voices: Dictionary = {}  # voz -> Voice, de la más antigua a la más nueva
var _next_voice := 1
var _volume := 1.0
var _game_paused := false
var _app_paused := false

var _thread: Thread = null
var _mutex := Mutex.new()
var _converted: Array[Dictionary] = []
var _cancel := false


## null si el equipo no da un SoundPool.
static func create_pool() -> Object:
	var wrapper = JavaClassWrapper.wrap("android.media.SoundPool")
	if wrapper == null:
		return null
	return wrapper.SoundPool(MAX_STREAMS + INTERFACE_STREAMS, STREAM_MUSIC, 0)


## clock: reloj en segundos; las pruebas ponen el suyo.
func _init(pool: Object, clock: Callable = Callable()) -> void:
	_pool = pool
	var source := clock if clock.is_valid() \
			else func() -> float: return Time.get_ticks_usec() / 1000000.0
	_game_clock = PausableClock.new(source)
	_interface_clock = PausableClock.new(source)


## Convierte en un hilo todos los efectos; update() los va cargando. Los jingles
## se quedan en Godot, como la música.
func prepare_all(dir: String = EffectPcm.DIR) -> void:
	if _thread != null:
		return
	var jobs: Array[Dictionary] = []
	for entry in AudioCatalog.effect_entries():
		var id := str(entry["id"])
		var sample := str(entry.get("nombre", ""))
		if SampleNames.is_music_sample(sample):
			continue
		var looped := SampleNames.LOOPED.has(sample)
		jobs.append({"id": id, "path": str(entry["path"]),
			"from": SampleLeadIn.start_seconds(id, looped)})
	_thread = Thread.new()
	_thread.start(_convert.bind(jobs, dir), Thread.PRIORITY_LOW)


## Carga un WAV en SoundPool. La carga es asíncrona: hasta que termina, play()
## de SoundPool devuelve 0 y el efecto sale por Godot.
func add_sample(id: String, path: String, seconds: float) -> void:
	var sound := _as_id(_pool.load(ProjectSettings.globalize_path(path), 1))
	if sound != 0:
		_samples[id] = {"sound": sound, "seconds": seconds}


func play(id: String, left: float, right: float, loop: bool, interface := false) -> int:
	if not _samples.has(id):
		return 0
	_prune()
	var limit := INTERFACE_STREAMS if interface else MAX_STREAMS
	if _voice_count(interface) >= limit and not _steal(interface):
		return 0
	var sample: Dictionary = _samples[id]
	var stream := _as_id(_pool.play(sample["sound"], left * _volume, right * _volume,
		PRIORITY_LOOP if loop else PRIORITY_EFFECT, LOOP_FOREVER if loop else NO_LOOP, 1.0))
	if stream == 0:
		return 0
	if _clock_of(interface).paused:
		_pool.pause(stream)
	var voice := Voice.new()
	voice.id = id
	voice.stream = stream
	voice.left = left
	voice.right = right
	voice.loop = loop
	voice.interface = interface
	voice.start = _clock_of(interface).now()
	voice.length = sample["seconds"]
	var handle := _next_voice
	_next_voice += 1
	_voices[handle] = voice
	return handle


func stop_sample(id: String) -> void:
	for handle: int in _voices.keys():
		if (_voices[handle] as Voice).id == id:
			_stop(handle)


func stop_all(include_interface := false) -> void:
	for handle: int in _voices.keys():
		if include_interface or not (_voices[handle] as Voice).interface:
			_stop(handle)
	_apply_pause(false, _app_paused)


func set_paused(paused: bool) -> void:
	_apply_pause(paused, _app_paused)


func set_app_paused(paused: bool) -> void:
	_apply_pause(_game_paused, paused)


func set_volume(volume: float) -> void:
	_volume = volume
	_prune()
	for voice: Voice in _voices.values():
		_pool.setVolume(voice.stream, voice.left * _volume, voice.right * _volume)


func count(id: String = "") -> int:
	_prune()
	var total := 0
	for voice: Voice in _voices.values():
		if id == "" or voice.id == id:
			total += 1
	return total


func has_loop(id: String) -> bool:
	for voice: Voice in _voices.values():
		if voice.loop and voice.id == id:
			return true
	return false


func is_playing(handle: int) -> bool:
	_prune()
	return _voices.has(handle)


func position(handle: int) -> float:
	if not is_playing(handle):
		return 0.0
	var voice: Voice = _voices[handle]
	return _clock_of(voice.interface).now() - voice.start


func update() -> void:
	if _thread == null:
		return
	_mutex.lock()
	var batch := _converted.slice(0, LOADS_PER_UPDATE)
	_converted = _converted.slice(batch.size())
	_mutex.unlock()
	for done in batch:
		add_sample(done["id"], done["path"], done["seconds"])


func release() -> void:
	if _thread != null:
		_mutex.lock()
		_cancel = true
		_mutex.unlock()
		_thread.wait_to_finish()
		_thread = null
	stop_all(true)
	_samples.clear()
	_pool.release()


func _convert(jobs: Array[Dictionary], dir: String) -> void:
	for job in jobs:
		_mutex.lock()
		var cancelled := _cancel
		_mutex.unlock()
		if cancelled:
			return
		var wav := EffectPcm.cached_wav(job["id"], job["path"], job["from"], dir)
		if wav.is_empty():
			continue
		wav["id"] = job["id"]
		_mutex.lock()
		_converted.append(wav)
		_mutex.unlock()


## Un id de SoundPool; 0 si la llamada falló.
static func _as_id(value: Variant) -> int:
	return value if typeof(value) == TYPE_INT else 0


func _clock_of(interface: bool) -> PausableClock:
	return _interface_clock if interface else _game_clock


## La pausa del juego solo para las voces de partida; el segundo plano, todas.
func _apply_pause(game: bool, app: bool) -> void:
	_game_paused = game
	_app_paused = app
	for interface: bool in [false, true]:
		var paused := app or (game and not interface)
		if not _clock_of(interface).set_paused(paused):
			continue
		for voice: Voice in _voices.values():
			if voice.interface != interface:
				continue
			if paused:
				_pool.pause(voice.stream)
			else:
				_pool.resume(voice.stream)


func _stop(handle: int) -> void:
	_pool.stop((_voices[handle] as Voice).stream)
	_voices.erase(handle)


func _prune() -> void:
	for handle: int in _voices.keys():
		var voice: Voice = _voices[handle]
		if not voice.loop and _clock_of(voice.interface).now() - voice.start >= voice.length:
			_voices.erase(handle)


func _voice_count(interface: bool) -> int:
	var total := 0
	for voice: Voice in _voices.values():
		if voice.interface == interface:
			total += 1
	return total


## Para la voz más antigua de esa clase que no sea un bucle.
func _steal(interface: bool) -> bool:
	for handle: int in _voices.keys():
		var voice: Voice = _voices[handle]
		if voice.interface == interface and not voice.loop:
			_stop(handle)
			return true
	return false
