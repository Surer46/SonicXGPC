class_name AndroidEffectBackend
extends EffectBackend
## Efectos por android.media.SoundPool (A177): pista rápida de Android. SoundPool
## no dice qué sigue sonando, así que cada voz se lleva aquí por su duración.

const MAX_STREAMS := 8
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
	var start: float
	var length: float


var _pool: Object = null
## Reloj en segundos; las pruebas ponen el suyo.
var _clock: Callable
var _samples: Dictionary = {}  # id -> {sound, seconds}
var _voices: Dictionary = {}  # voz -> Voice, de la más antigua a la más nueva
var _next_voice := 1
var _volume := 1.0
var _game_paused := false
var _app_paused := false
var _paused_since := 0.0
var _paused_total := 0.0

var _thread: Thread = null
var _mutex := Mutex.new()
var _converted: Array[Dictionary] = []
var _cancel := false


## null si el equipo no da un SoundPool.
static func create_pool() -> Object:
	var wrapper = JavaClassWrapper.wrap("android.media.SoundPool")
	if wrapper == null:
		return null
	return wrapper.SoundPool(MAX_STREAMS, STREAM_MUSIC, 0)


func _init(pool: Object, clock: Callable = Callable()) -> void:
	_pool = pool
	_clock = clock if clock.is_valid() else func() -> float: return Time.get_ticks_usec() / 1000000.0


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


func play(id: String, left: float, right: float, loop: bool) -> int:
	if not _samples.has(id):
		return 0
	_prune()
	if _voices.size() >= MAX_STREAMS and not _steal():
		return 0
	var sample: Dictionary = _samples[id]
	var stream := _as_id(_pool.play(sample["sound"], left * _volume, right * _volume,
		PRIORITY_LOOP if loop else PRIORITY_EFFECT, LOOP_FOREVER if loop else NO_LOOP, 1.0))
	if stream == 0:
		return 0
	if _is_paused():
		_pool.pause(stream)
	var voice := Voice.new()
	voice.id = id
	voice.stream = stream
	voice.left = left
	voice.right = right
	voice.loop = loop
	voice.start = _now()
	voice.length = sample["seconds"]
	var handle := _next_voice
	_next_voice += 1
	_voices[handle] = voice
	return handle


func stop_sample(id: String) -> void:
	for handle: int in _voices.keys():
		if (_voices[handle] as Voice).id == id:
			_stop(handle)


func stop_all() -> void:
	for handle: int in _voices.keys():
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
	return _now() - (_voices[handle] as Voice).start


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
	stop_all()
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


func _is_paused() -> bool:
	return _game_paused or _app_paused


## Segundos de reloj sin contar las pausas.
func _now() -> float:
	var clock: float = _paused_since if _is_paused() else _clock.call()
	return clock - _paused_total


func _apply_pause(game: bool, app: bool) -> void:
	var was := _is_paused()
	_game_paused = game
	_app_paused = app
	if _is_paused() == was:
		return
	if was:
		_paused_total += float(_clock.call()) - _paused_since
	else:
		_paused_since = _clock.call()
	for voice: Voice in _voices.values():
		if was:
			_pool.resume(voice.stream)
		else:
			_pool.pause(voice.stream)


func _stop(handle: int) -> void:
	_pool.stop((_voices[handle] as Voice).stream)
	_voices.erase(handle)


func _prune() -> void:
	var now := _now()
	for handle: int in _voices.keys():
		var voice: Voice = _voices[handle]
		if not voice.loop and now - voice.start >= voice.length:
			_voices.erase(handle)


## Para la voz más antigua que no sea un bucle.
func _steal() -> bool:
	for handle: int in _voices.keys():
		if not (_voices[handle] as Voice).loop:
			_stop(handle)
			return true
	return false
