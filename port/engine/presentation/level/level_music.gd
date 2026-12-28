class_name LevelMusic
extends Node
## Música de un nivel y sus transiciones de estado (A144).
##
## SOLO PRESENTACIÓN: lee el estado de la simulación y sus señales, nunca la
## modifica. No nombra zonas: cada zona declara sus pistas en ZoneRules (o en
## los argumentos de attach_flight() para niveles de vuelo).
##
## Prioridad de mayor a menor (docs/eventos/sonido.md, sección 2):
##   Game Over / Fin de acto (terminales, cortan la música del nivel) >
##   Muerte (silencio hasta el reinicio, A368) > Ahogo > Jefe > Super o Hyper > Jingle Super Form (D6) > Invencibilidad >
##   Pluma > Zapatillas > Nivel.

const C := preload("res://engine/physics_constants.gd")

const VOLUME_DEFAULT := 100
const VOLUME_SUPER := 100
const VOLUME_INVINCIBLE := 90
const VOLUME_FEATHER := 65
const VOLUME_SPEED_SHOES := 70
const VOLUME_DROWN := 100
const VOLUME_ACT_END := 100
const VOLUME_GAME_OVER := 100
const VOLUME_BOSS_DEFAULT := 70

## Efectos de la forma Super (nombres de audio.json).
const SOUND_SUPER_TRANSFORM := "its supa time!"
const SOUND_SUPER_CANCEL := "Super Cancel"

enum State {
	NONE,
	LEVEL,
	SPEED_SHOES,
	FEATHER,
	INVINCIBLE,
	SUPER_FORM_JINGLE,
	SUPER,
	BOSS,
	BOSS_DEFEATED_SILENCE,
	DROWN,
	ACT_END,
	GAME_OVER,
	DEAD,
}

enum IntroPhase {
	INTRO,
	TRANSITION,
	MAIN,
}

var _audio: GameAudio = null
var _level: Node = null
var _is_flight := false
var _flight_track := ""
var _flight_volume := VOLUME_DEFAULT

## [señal, callable] de cada conexión hecha para desconectar en detach().
var _connections: Array = []
## Jefes y objetos de zona con su music_requested ya enlazado.
var _wired_sources: Array = []
## Pista que un objeto de zona pone en lugar de la del nivel ("" = ninguna).
var _zone_track := ""
var _zone_volume := 0

var _active_state: int = State.NONE
var _active_track := ""
var _active_volume := -1
var _active_loop := false
var _intro_phase: int = IntroPhase.MAIN
## ¿Pedía la zona música de entrada la última vez? Al volver a pedirla (la escena
## inicial se reinició) se regresa a INTRO.
var _intro_was_active := false
## A174: la escena avisó que está en la presentación (tarjeta del acto). La
## música del nivel sigue; los efectos los calla LevelAudio.
var _presentation := false

var _boss_track := ""
var _boss_volume := 0
var _boss_source: Object = null
## A204: silencio tras vencer al jefe final del acto hasta zoneend / salida.
var _boss_defeated_silence := false
## Volumen temporal de fundido pedido por un jefe (-1 = sin fundido).
var _level_fade_volume := -1
## Tope de volumen del nivel pedido por un jefe (-1 = sin tope).
var _level_cap := -1

## A276/A280: tiempo visto en el sync anterior del efecto temporizado actual
## (invencibilidad o pluma), por jugador, para reiniciar la pista con otro monitor.
var _timed_effect_state: int = State.NONE
var _timed_effect_times: Array = []

var _super_paused_pos := 0.0
var _super_resume_pending := false
var _super_form_jingle_active := false
var _act_end_triggered := false
var _game_over_triggered := false
var _terminal_finished := false


func _init() -> void:
	name = "LevelMusic"
	# Debe seguir corriendo con el nivel pausado para pausar/reanudar la música.
	process_mode = Node.PROCESS_MODE_ALWAYS


func attach(level: Level, audio: GameAudio = null) -> void:
	_begin(level, audio, false)
	_link(level.sound_requested, _on_sound_requested)
	_ensure_music_connections()
	var z := level.zone
	_intro_was_active = z != null and z.intro_music_track != "" and z.is_intro_music_active(level)
	_intro_phase = IntroPhase.INTRO if _intro_was_active else IntroPhase.MAIN
	preload_level_tracks(level)
	sync()


func attach_flight(level: FlightLevel, track: String, volume: int = VOLUME_DEFAULT,
		audio: GameAudio = null) -> void:
	_begin(level, audio, true)
	_flight_track = track
	_flight_volume = clampi(volume, 0, 100)
	_intro_phase = IntroPhase.MAIN
	_preload_flight_tracks()
	sync()


## Desconecta todo y detiene la música para que no queden restos al salir.
func detach() -> void:
	if _level == null:
		return
	for c: Array in _connections:
		var sig: Signal = c[0]
		if is_instance_valid(sig.get_object()) and sig.is_connected(c[1]):
			sig.disconnect(c[1])
	_connections.clear()
	_wired_sources.clear()
	_level = null
	_is_flight = false
	_flight_track = ""
	_flight_volume = VOLUME_DEFAULT
	_reset_state()
	if is_instance_valid(_audio):
		_audio.stop_music()


func current_state() -> int:
	return _active_state


## A174: estado explícito de la presentación (tarjeta del acto). No se deduce
## del árbol: lo dice la escena.
func set_presentation(active: bool) -> void:
	_presentation = active


## Evalúa el estado actual de la simulación y aplica la pista que corresponda.
func sync() -> void:
	if not is_instance_valid(_level) or not is_instance_valid(_audio):
		return
	if _audio.music_paused():
		return
	if not _is_flight:
		_ensure_music_connections()
		_update_intro_phase()

	var next_state := _desired_state()
	if next_state == State.DEAD:
		# Un jingle cortado por la muerte no vuelve al reaparecer.
		_super_form_jingle_active = false
	# A276/A280: si el tiempo sube (otro monitor de invencibilidad o pluma),
	# reiniciar la pista.
	var restart_effect := false
	if _is_restartable_state(next_state) and next_state == _active_state:
		restart_effect = _timed_effect_restarted(next_state)
	elif _is_restartable_state(next_state):
		_track_timed_effect_times(next_state)
	else:
		_timed_effect_state = State.NONE
		_timed_effect_times.clear()
	if next_state == State.NONE:
		if _active_track != "":
			_audio.stop_music()
		_active_state = State.NONE
		_active_track = ""
		_active_volume = -1
		_active_loop = false
		return

	if _terminal_finished and (next_state == State.ACT_END or next_state == State.GAME_OVER):
		return

	var spec := _track_spec_for(next_state)
	var track := str(spec["track"])
	var volume := int(spec["volume"])
	var loop := bool(spec["loop"])
	if track == "":
		if _active_track != "":
			_audio.stop_music()
		_active_state = next_state
		_active_track = ""
		_active_volume = -1
		_active_loop = false
		return

	var same_track := next_state == _active_state and track == _active_track \
			and loop == _active_loop and _audio.is_music_playing() \
			and not restart_effect
	if same_track:
		if volume != _active_volume:
			_active_volume = volume
			_audio.set_music_volume(volume)
		return

	var start_pos := 0.0
	if next_state == State.SUPER and _super_resume_pending:
		start_pos = _super_paused_pos
		_super_resume_pending = false
		_super_paused_pos = 0.0
	elif next_state != State.BOSS and next_state != State.DROWN and not _has_super_player():
		_super_resume_pending = false
		_super_paused_pos = 0.0

	_active_state = next_state
	_active_track = track
	_active_volume = volume
	_active_loop = loop
	_audio.play_music(track, loop, false, volume, start_pos)


## Pausa o reanuda la música según si el nivel avanza. Durante la tarjeta del
## acto (presentación) el nivel está parado pero la música del nivel sigue.
func sync_pause() -> void:
	if not is_instance_valid(_level) or not is_instance_valid(_audio):
		return
	var paused := _level.process_mode == Node.PROCESS_MODE_DISABLED \
			or (_level.is_inside_tree() and not _level.can_process())
	if _presentation:
		paused = false
	if paused != _audio.music_paused():
		_audio.set_music_paused(paused)


## Avisa que terminó la pista actual de una sola reproducción (señal finished
## del reproductor o pruebas headless sin reloj de audio).
func notify_track_finished() -> void:
	if not is_instance_valid(_level) or not is_instance_valid(_audio):
		return
	if _audio.music_paused():
		return
	if _active_state == State.ACT_END or _active_state == State.GAME_OVER:
		_terminal_finished = true
		_active_track = ""
		_audio.stop_music()
		return
	if _active_state == State.SUPER_FORM_JINGLE:
		_super_form_jingle_active = false
		_active_track = ""
		sync()
		return
	if _active_state == State.LEVEL and _intro_phase == IntroPhase.TRANSITION:
		_intro_phase = IntroPhase.MAIN
		_active_track = ""
		sync()


func _process(_delta: float) -> void:
	AudioCatalog.poll_preloads()
	sync_pause()
	sync()


func _exit_tree() -> void:
	detach()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		detach()


func _begin(level: Node, audio: GameAudio, flight: bool) -> void:
	detach()
	_level = level
	_audio = audio if audio != null else GameAudio.shared()
	_is_flight = flight
	_reset_state()
	if is_instance_valid(_audio) and _audio.music_player() != null:
		_link(_audio.music_player().finished, notify_track_finished)


func _reset_state() -> void:
	_active_state = State.NONE
	_active_track = ""
	_active_volume = -1
	_active_loop = false
	_intro_phase = IntroPhase.MAIN
	_intro_was_active = false
	_boss_track = ""
	_boss_volume = 0
	_boss_source = null
	_boss_defeated_silence = false
	_level_fade_volume = -1
	_level_cap = -1
	_zone_track = ""
	_zone_volume = 0
	_timed_effect_state = State.NONE
	_timed_effect_times.clear()
	_super_paused_pos = 0.0
	_super_resume_pending = false
	_super_form_jingle_active = false
	_act_end_triggered = false
	_game_over_triggered = false
	_terminal_finished = false


func _link(sig: Signal, fn: Callable) -> void:
	sig.connect(fn)
	_connections.append([sig, fn])


func _ensure_music_connections() -> void:
	var lv := _level as Level
	if lv == null:
		return
	for p: Player in lv.players:
		if _wired_sources.has(p):
			continue
		_link(p.super_form.transform_started, _play_super_sound.bind(SOUND_SUPER_TRANSFORM))
		_link(p.super_form.reverted, _play_super_sound.bind(SOUND_SUPER_CANCEL))
		_wired_sources.append(p)
	for boss: BossActor in lv.bosses:
		if _wired_sources.has(boss):
			continue
		_link(boss.music_requested, _on_boss_music.bind(boss))
		_wired_sources.append(boss)
	for object: ZoneObject in lv.zone_objects:
		if _wired_sources.has(object):
			continue
		_link(object.music_requested, _on_zone_music)
		_wired_sources.append(object)
		# Ya apuntado: la petición llama a sync(), que vuelve a pasar por aquí.
		object.announce_music()


func _play_super_sound(sample: String) -> void:
	if is_instance_valid(_audio) and not _presentation:
		_audio.play_effect(sample, GameAudio.SIDE_CENTER_CHANNEL, false)


## La pista de un objeto de zona ocupa el sitio de la del nivel (State.LEVEL):
## todo lo que manda sobre la del nivel manda también sobre ella.
func _on_zone_music(action: String, sample_name: String, value: int) -> void:
	match action:
		"replace":
			_zone_track = sample_name
			_zone_volume = value
		"channel_volume":
			_zone_volume = value
		"restore":
			_zone_track = ""
	sync()


func _on_sound_requested(sample: String) -> void:
	if sample == SampleNames.ACT_END:
		_act_end_triggered = true
		sync()
	elif sample == SampleNames.GAME_OVER:
		_game_over_triggered = true
		sync()
	elif sample == SampleNames.SUPER_FORM_JINGLE:
		_super_form_jingle_active = true
		sync()
	elif _intro_phase == IntroPhase.INTRO:
		var lv := _level as Level
		if lv != null and lv.zone != null and lv.zone.intro_transition_track != "" \
				and sample == lv.zone.intro_transition_track:
			_intro_phase = IntroPhase.TRANSITION
			sync()


func _on_boss_music(action: String, sample_name: String, value: int, source: Object) -> void:
	match action:
		"channel_volume":
			var vol := clampi(value, 0, 100)
			if _level_cap >= 0:
				vol = mini(vol, _level_cap)
			_level_fade_volume = vol
			if _active_state == State.LEVEL and _intro_phase == IntroPhase.MAIN \
					and is_instance_valid(_audio) and _audio.is_music_playing():
				var eff := _effective_level_volume()
				_active_volume = eff
				_audio.set_music_volume(eff)
		"sample_volume":
			if sample_name != SampleNames.SUPER_MUSIC:
				_level_cap = clampi(value, 0, 100)
				if _level_fade_volume >= 0:
					_level_fade_volume = mini(_level_fade_volume, _level_cap)
				if _active_state == State.LEVEL and _intro_phase == IntroPhase.MAIN \
						and is_instance_valid(_audio) and _audio.is_music_playing():
					var eff := _effective_level_volume()
					_active_volume = eff
					_audio.set_music_volume(eff)
		"pause":
			if sample_name == SampleNames.SUPER_MUSIC:
				if is_instance_valid(_audio) and _active_state == State.SUPER:
					_super_paused_pos = _audio.music_position()
				_super_resume_pending = true
		"resume":
			if sample_name == SampleNames.SUPER_MUSIC:
				_super_resume_pending = true
		"restore":
			_boss_track = ""
			_boss_volume = 0
			_boss_source = null
			_boss_defeated_silence = false
			_level_fade_volume = -1
			sync()
		"play":
			if _active_state == State.SUPER and is_instance_valid(_audio):
				_super_paused_pos = _audio.music_position()
			_boss_track = sample_name
			_boss_volume = clampi(value, 0, 100) if value > 0 else VOLUME_BOSS_DEFAULT
			_boss_source = source
			sync()
		"stop":
			if sample_name == _boss_track:
				var boss := source as BossActor
				_boss_track = ""
				_boss_volume = 0
				_boss_source = null
				if boss != null and boss.ends_act() and boss.is_defeated():
					_boss_defeated_silence = true
				else:
					_boss_defeated_silence = false
					if boss != null and boss.restores_level_music_on_stop():
						_level_fade_volume = -1
				sync()
			else:
				# Un jefe detiene la música del nivel justo antes de lanzar la suya.
				_level_fade_volume = 0


func _update_intro_phase() -> void:
	var lv := _level as Level
	if lv == null or lv.zone == null:
		_intro_phase = IntroPhase.MAIN
		return
	var active: bool = lv.zone.intro_music_track != "" and lv.zone.is_intro_music_active(lv)
	if active and not _intro_was_active:
		_intro_phase = IntroPhase.INTRO
	_intro_was_active = active
	if active or _intro_phase == IntroPhase.MAIN:
		return
	if lv.zone.skips_intro_transition(lv) or lv.zone.intro_transition_track == "":
		_intro_phase = IntroPhase.MAIN
	elif _intro_phase == IntroPhase.INTRO:
		_intro_phase = IntroPhase.TRANSITION


func _desired_state() -> int:
	if _is_game_over():
		return State.GAME_OVER
	if _is_act_end():
		return State.ACT_END
	if _all_players_down():
		return State.DEAD
	if not _is_flight:
		if _has_drowning_player():
			return State.DROWN
		if _boss_defeated_silence:
			return State.BOSS_DEFEATED_SILENCE
		if _boss_track != "":
			return State.BOSS
		if _has_super_player():
			return State.SUPER
		if _super_form_jingle_active:
			return State.SUPER_FORM_JINGLE
		if _has_invincible_player():
			return State.INVINCIBLE
		if _has_feather_player():
			return State.FEATHER
		if _has_speed_shoes_player():
			return State.SPEED_SHOES
	return State.LEVEL if _has_level_track() else State.NONE


func _track_spec_for(state: int) -> Dictionary:
	match state:
		State.GAME_OVER:
			return {"track": SampleNames.GAME_OVER, "volume": VOLUME_GAME_OVER, "loop": false}
		State.ACT_END:
			return {"track": SampleNames.ACT_END, "volume": VOLUME_ACT_END, "loop": false}
		State.DROWN:
			return {"track": SampleNames.DROWN, "volume": VOLUME_DROWN, "loop": false}
		State.BOSS:
			return {"track": _boss_track, "volume": _boss_volume, "loop": true}
		State.SUPER:
			return {"track": SampleNames.SUPER_MUSIC, "volume": VOLUME_SUPER, "loop": true}
		State.SUPER_FORM_JINGLE:
			return {"track": SampleNames.SUPER_FORM_JINGLE, "volume": VOLUME_DEFAULT, "loop": false}
		State.INVINCIBLE:
			return {"track": SampleNames.INVINCIBLE, "volume": VOLUME_INVINCIBLE, "loop": false}
		State.FEATHER:
			return {"track": SampleNames.FEATHER, "volume": VOLUME_FEATHER, "loop": false}
		State.SPEED_SHOES:
			return {"track": SampleNames.SPEED_SHOES, "volume": VOLUME_SPEED_SHOES, "loop": false}
		State.LEVEL:
			if _is_flight:
				return {"track": _flight_track, "volume": _flight_volume, "loop": true}
			var lv := _level as Level
			var z: ZoneRules = lv.zone if lv != null else null
			if z == null:
				return {"track": "", "volume": 0, "loop": false}
			if _zone_track != "":
				return {"track": _zone_track, "volume": _effective_level_volume(), "loop": true}
			if _intro_phase == IntroPhase.INTRO and z.intro_music_track != "":
				return {"track": z.intro_music_track, "volume": z.intro_music_volume, "loop": true}
			if _intro_phase == IntroPhase.TRANSITION and z.intro_transition_track != "":
				return {"track": z.intro_transition_track, "volume": z.intro_transition_volume, "loop": false}
			return {"track": z.music_track, "volume": _effective_level_volume(), "loop": true}
	return {"track": "", "volume": 0, "loop": false}


func _effective_level_volume() -> int:
	var lv := _level as Level
	var base := lv.zone.music_volume if lv != null and lv.zone != null else VOLUME_DEFAULT
	if _zone_track != "":
		base = _zone_volume
	var vol := _level_fade_volume if _level_fade_volume >= 0 else base
	if _level_cap >= 0:
		vol = mini(vol, _level_cap)
	return clampi(vol, 0, 100)


func _has_level_track() -> bool:
	if _is_flight:
		return _flight_track != ""
	var lv := _level as Level
	if lv == null or lv.zone == null:
		return false
	return lv.zone.music_track != "" or lv.zone.intro_music_track != ""


func _is_game_over() -> bool:
	if _game_over_triggered:
		return true
	if _is_flight:
		var fl := _level as FlightLevel
		if fl == null or fl.players.is_empty():
			return false
		for p: FlightPlayer in fl.players:
			if not p.game_over:
				return false
		return true
	var lv := _level as Level
	if lv == null or lv.players.is_empty():
		return false
	for p: Player in lv.players:
		if not p.game_over:
			return false
	return true


## Todos muertos, ahogados o derrotados, hasta que reaparezcan (A368).
func _all_players_down() -> bool:
	var players: Array = (_level as FlightLevel).players if _is_flight else (_level as Level).players
	for p: Object in players:
		if not _is_down(p):
			return false
	return not players.is_empty()


static func _is_down(p: Object) -> bool:
	if p is FlightPlayer:
		return p.gone or p.state == FlightPlayer.State.DEFEATED
	return p.gone or p.dead or p.drowning


func _is_act_end() -> bool:
	if _act_end_triggered:
		return true
	if _is_flight:
		return false
	var lv := _level as Level
	return lv != null and lv.act_end != null and lv.act_end.finished == 1


func _has_drowning_player() -> bool:
	var lv := _level as Level
	if lv == null:
		return false
	for p: Player in lv.players:
		if is_instance_valid(p) and not p.dead and not p.gone and not p.drowning \
				and p.underwater and p.air_left <= C.AIR_COUNTDOWN_START:
			return true
	return false


func _has_super_player() -> bool:
	var lv := _level as Level
	if lv == null:
		return false
	for p: Player in lv.players:
		if _is_super_or_hyper(p):
			return true
	return false


func _has_invincible_player() -> bool:
	var lv := _level as Level
	if lv == null:
		return false
	for p: Player in lv.players:
		if is_instance_valid(p) and not p.dead and not p.gone and p.invincible:
			return true
	return false


static func _is_restartable_state(state: int) -> bool:
	return state == State.INVINCIBLE or state == State.FEATHER


static func _timed_effect_time(state: int, p: Player) -> int:
	if state == State.INVINCIBLE and p.invincible:
		return p.invincibility_time
	if state == State.FEATHER and p.feather:
		return p.feather_time
	return -1


func _track_timed_effect_times(state: int) -> void:
	_timed_effect_state = state
	_timed_effect_times.clear()
	var lv := _level as Level
	if lv == null:
		return
	for p: Player in lv.players:
		if not is_instance_valid(p):
			continue
		var t := _timed_effect_time(state, p)
		if t >= 0:
			_timed_effect_times.append([p, t])


func _timed_effect_restarted(state: int) -> bool:
	var lv := _level as Level
	if lv == null or _timed_effect_state != state:
		_track_timed_effect_times(state)
		return false
	var rose := false
	var next: Array = []
	for p: Player in lv.players:
		if not is_instance_valid(p):
			continue
		var t := _timed_effect_time(state, p)
		if t < 0:
			continue
		var prev := -1
		for entry: Array in _timed_effect_times:
			if entry[0] == p:
				prev = int(entry[1])
				break
		if prev >= 0 and t > prev:
			rose = true
		next.append([p, t])
	_timed_effect_times = next
	return rose


func _has_feather_player() -> bool:
	var lv := _level as Level
	if lv == null:
		return false
	for p: Player in lv.players:
		if is_instance_valid(p) and not p.dead and not p.gone and p.feather:
			return true
	return false


func _has_speed_shoes_player() -> bool:
	var lv := _level as Level
	if lv == null:
		return false
	for p: Player in lv.players:
		if is_instance_valid(p) and not p.dead and not p.gone and p.speed_shoes:
			return true
	return false


static func _is_super_or_hyper(p: Player) -> bool:
	if p == null or not is_instance_valid(p) or p.dead or p.gone:
		return false
	return p.super_form.active or bool(p.get_meta("super", false)) or bool(p.get_meta("hyper", false))


## Precarga en hilo las pistas que puede usar el nivel al entrar (sin tirones).
## Se puede pedir antes de montar la música (A174: primer fotograma de la
## tarjeta) para que attach() no lea el archivo de golpe.
static func preload_level_tracks(level: Level) -> void:
	var z := level.zone
	if z != null:
		if z.music_track != "":
			AudioCatalog.preload_stream_async(z.music_track, true)
		if z.intro_music_track != "":
			AudioCatalog.preload_stream_async(z.intro_music_track, true)
		if z.intro_transition_track != "":
			AudioCatalog.preload_stream_async(z.intro_transition_track, false)
	AudioCatalog.preload_stream_async(SampleNames.DROWN, false)
	AudioCatalog.preload_stream_async(SampleNames.SUPER_MUSIC, true)
	AudioCatalog.preload_stream_async(SampleNames.INVINCIBLE, false)
	AudioCatalog.preload_stream_async(SampleNames.FEATHER, false)
	AudioCatalog.preload_stream_async(SampleNames.SPEED_SHOES, false)
	AudioCatalog.preload_stream_async(SampleNames.ACT_END, false)
	AudioCatalog.preload_stream_async(SampleNames.GAME_OVER, false)
	for boss: BossActor in level.bosses:
		var track := boss.preload_track()
		if track != "":
			AudioCatalog.preload_stream_async(track, true)
	for object: ZoneObject in level.zone_objects:
		if object.preload_track() != "":
			AudioCatalog.preload_stream_async(object.preload_track(), true)


func _preload_flight_tracks() -> void:
	if _flight_track != "":
		AudioCatalog.preload_stream_async(_flight_track, true)
	AudioCatalog.preload_stream_async(SampleNames.GAME_OVER, false)
