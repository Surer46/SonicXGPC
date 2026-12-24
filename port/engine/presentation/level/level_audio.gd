class_name LevelAudio
extends Node
## Sonido de un nivel: escucha a la simulación y reproduce con GameAudio.
##
## SOLO PRESENTACIÓN: se entera por señales y nunca escribe en la simulación.
## attach() para los niveles con terreno, attach_flight() para los de vuelo.
## Al salir del árbol (o al liberarse) se desconecta y para los efectos y la
## música. attach_music() monta solo la música (A174: suena desde la tarjeta) y
## attach_effects() solo los efectos, cuando el montaje llega a su etapa.

## Frame de Fusion de The Doomsday, para precargar sus muestras.
const FLIGHT_SCENE := 7

var _audio: GameAudio = null
var _level: Node = null
var music: LevelMusic = null
## A174: la escena avisó que está en la presentación (tarjeta del acto). La
## música sigue y los efectos quedan callados. Estado explícito, no se deduce
## de si hay una tarjeta en el árbol.
var _presentation := false
## [señal, función] de cada conexión hecha.
var _connections: Array = []
var _ring_side := GameAudio.SIDE_LEFT_CHANNEL


func _init() -> void:
	name = "LevelAudio"
	# Tiene que seguir corriendo con el nivel parado para pausar los efectos.
	process_mode = Node.PROCESS_MODE_ALWAYS


## Pide en hilo los efectos del frame, para que attach() no los lea de golpe.
static func request_effects(frame: int) -> void:
	for entry: Dictionary in AudioCatalog.effect_entries():
		for scene: Variant in entry.get("escenas", []):
			if int(scene) != frame:
				continue
			var looped := SampleNames.LOOPED.has(str(entry.get("nombre", "")))
			AudioCatalog.preload_stream_async(str(entry["id"]), looped)
			break


func attach(level: Level, audio: GameAudio = null) -> void:
	attach_music(level, audio)
	attach_effects(level, audio)


## Solo la música: puede sonar desde la tarjeta del acto, antes de que el resto
## del montaje repartido cree los efectos (A174).
func attach_music(level: Level, audio: GameAudio = null) -> void:
	_begin(level, audio)
	_ensure_music().attach(level, _audio)


## Solo los efectos: los conecta y precarga cuando el montaje llega a su etapa.
func attach_effects(level: Level, audio: GameAudio = null) -> void:
	if _level != level:
		_begin(level, audio)
	AudioCatalog.preload_scene_effects(level.frame_index)
	_link(level.sound_requested, play)
	_link(level.sound_stopped, stop)


func attach_flight(level: FlightLevel, audio: GameAudio = null,
		music_track: String = "", music_volume: int = LevelMusic.VOLUME_DEFAULT) -> void:
	_begin(level, audio)
	AudioCatalog.preload_scene_effects(FLIGHT_SCENE)
	for p: FlightPlayer in level.players:
		_link(p.boost_started, play.bind(SampleNames.DASH))
		_link(p.rings_lost, play.bind(SampleNames.LOSE_RINGS).unbind(3))
		_link(p.defeated, play.bind(SampleNames.FLIGHT_DEFEAT))
	if level.hazards != null:
		_link(level.hazards.sound_requested, play)
		_link(level.hazards.sound_stopped, stop)
	if level.boss != null:
		_link(level.boss.sound_requested, play)
		_link(level.boss.sound_stopped, stop)
	_ensure_music().attach_flight(level, music_track, music_volume, _audio)


## Desconecta todo y no deja ningún efecto ni música sonando.
func detach() -> void:
	_presentation = false
	if is_instance_valid(music):
		music.set_presentation(false)
		music.detach()
	if _level == null:
		return
	for c: Array in _connections:
		var sig: Signal = c[0]
		if is_instance_valid(sig.get_object()) and sig.is_connected(c[1]):
			sig.disconnect(c[1])
	_connections.clear()
	_level = null
	if is_instance_valid(_audio):
		_audio.stop_effects()


## A174: la escena dice si está en la presentación (tarjeta del acto). Mientras
## dura, la música suena y los efectos no.
func set_presentation(active: bool) -> void:
	_presentation = active
	if is_instance_valid(music):
		music.set_presentation(active)
	sync_pause()


## Reproduce la muestra pedida por la simulación (nombre de Fusion).
func play(sample: String) -> void:
	if not is_instance_valid(_audio) or SampleNames.is_music_sample(sample):
		return
	var side := GameAudio.SIDE_CENTER_CHANNEL
	if sample == SampleNames.RING:
		# Alternan izquierda y derecha en todos los niveles (sonido.md, D3).
		side = _ring_side
		_ring_side = -_ring_side
	_audio.play_effect(sample, side, SampleNames.LOOPED.has(sample))


func stop(sample: String) -> void:
	if is_instance_valid(_audio):
		_audio.stop_sample(sample)


## Pausa o reanuda los efectos y la música según si el nivel avanza. En la
## presentación (A174) el nivel está parado pero la música sigue: solo se
## callan los efectos.
func sync_pause() -> void:
	if not is_instance_valid(_level) or not is_instance_valid(_audio):
		return
	var level_paused := _level.process_mode == Node.PROCESS_MODE_DISABLED \
			or (_level.is_inside_tree() and not _level.can_process())
	var effects_paused := level_paused or _presentation
	if effects_paused != _audio.effects_paused():
		_audio.set_effects_paused(effects_paused)
	if is_instance_valid(music):
		music.sync_pause()


func _process(_delta: float) -> void:
	sync_pause()


func _exit_tree() -> void:
	detach()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		detach()


func _begin(level: Node, audio: GameAudio) -> void:
	detach()
	_level = level
	_audio = audio if audio != null else GameAudio.shared()


func _ensure_music() -> LevelMusic:
	if not is_instance_valid(music):
		music = LevelMusic.new()
		add_child(music)
		music.set_presentation(_presentation)
	return music


func _link(sig: Signal, fn: Callable) -> void:
	sig.connect(fn)
	_connections.append([sig, fn])
