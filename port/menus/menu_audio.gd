class_name MenuAudio
extends RefCounted
## Música y efectos de los menús (A176).
##
## Único lugar de port/menus que nombra las muestras y sus volúmenes. Las
## pantallas piden aquí la acción («cursor», «aceptar»...). En todas las
## funciones, `audio` = null usa GameAudio.shared().

const MENU_MUSIC := "sxgmenus_blake_robinson"
const TITLE_MUSIC := "titlescreen"
const MUSIC_VOLUME := 100

const SND_CURSOR := "blip"
const SND_ACCEPT := "ding_fix"
const SND_TOGGLE := "49"
const SND_PICK := "41"
const SND_DELETE_MOVE := "71"
const SND_ERASER := "49"
const SND_ERASE_SLOT := "54"
const SND_NEW_GAME := "warp"
const SND_START_GAME := "warpring"
const SND_TITLE_JINGLE := "twinkie_star"
const SND_PAUSE := "shoot1"
const SND_RESUME := "s3k_6b"

const ACCEPT_VOLUME := 30
const EFFECT_VOLUME := 100

## Textos de valor de los ajustes que son interruptores.
const TOGGLE_LABELS: Array[String] = ["ON", "OFF"]

## «Volver» pendiente de la pantalla siguiente (ver back_on_next_screen()).
static var _pending_back := false


## Al abrir una pantalla de menú: la música sigue si ya sonaba.
static func enter(audio: GameAudio = null) -> void:
	_ensure_music(MENU_MUSIC, true, true, audio)
	if _pending_back:
		_pending_back = false
		back(audio)


static func title_music(audio: GameAudio = null) -> void:
	_ensure_music(TITLE_MUSIC, false, false, audio)


static func is_title_music_playing(audio: GameAudio = null) -> bool:
	return _resolve(audio).current_music_id() == TITLE_MUSIC


static func title_jingle(audio: GameAudio = null) -> void:
	_play(SND_TITLE_JINGLE, audio)


static func cursor(audio: GameAudio = null) -> void:
	_play(SND_CURSOR, audio)


static func accept(audio: GameAudio = null) -> void:
	_play(SND_ACCEPT, audio, ACCEPT_VOLUME)


static func back(audio: GameAudio = null) -> void:
	accept(audio)


## Abrir la pausa de la partida.
static func pause(audio: GameAudio = null) -> void:
	_play(SND_PAUSE, audio)


## Volver de la pausa a la partida.
static func resume(audio: GameAudio = null) -> void:
	_play(SND_RESUME, audio)


## Para una pantalla que al salir corta todos los efectos: el «volver» lo hace
## sonar la siguiente en enter().
static func back_on_next_screen() -> void:
	_pending_back = true


static func toggle(audio: GameAudio = null) -> void:
	_play(SND_TOGGLE, audio)


## Un ajuste cambió de valor: interruptor o valor de lado.
static func value_changed(new_label: String, audio: GameAudio = null) -> void:
	if TOGGLE_LABELS.has(new_label):
		toggle(audio)
	else:
		cursor(audio)


## El valor de una fila de ajustes pasó a new_label. confirm: con «aceptar».
static func value_set(new_label: String, confirm: bool, audio: GameAudio = null) -> void:
	if confirm and not TOGGLE_LABELS.has(new_label):
		accept(audio)
	else:
		value_changed(new_label, audio)


static func pick(audio: GameAudio = null) -> void:
	_play(SND_PICK, audio)


static func delete_move(audio: GameAudio = null) -> void:
	_play(SND_DELETE_MOVE, audio)


static func eraser(audio: GameAudio = null) -> void:
	_play(SND_ERASER, audio)


static func erase_slot(audio: GameAudio = null) -> void:
	_play(SND_ERASE_SLOT, audio)


static func new_game(audio: GameAudio = null) -> void:
	_play(SND_NEW_GAME, audio)


static func start_game(audio: GameAudio = null) -> void:
	_play(SND_START_GAME, audio)


## Funde la música a la par de un fundido de pantalla de `duration` ticks.
static func fade_music(tick: int, duration: int, audio: GameAudio = null) -> void:
	var left := clampi(duration - tick, 0, duration)
	@warning_ignore("integer_division")
	_resolve(audio).set_music_volume(MUSIC_VOLUME * left / maxi(duration, 1))


static func stop_music(audio: GameAudio = null) -> void:
	_resolve(audio).stop_music()


static func _ensure_music(id: String, loop: bool, persist: bool, audio: GameAudio) -> void:
	var out := _resolve(audio)
	if out.current_music_id() != id:
		out.play_music(id, loop, persist, MUSIC_VOLUME)


## Sin registrar como «último efecto»: no desplaza el que muestra Sound Test.
## Siempre como interfaz: suena también con la partida en pausa.
static func _play(id: String, audio: GameAudio, volume: int = EFFECT_VOLUME) -> void:
	_resolve(audio).play_effect(id, GameAudio.SIDE_CENTER_CHANNEL, false, volume, false, true)


static func _resolve(audio: GameAudio) -> GameAudio:
	return audio if audio != null else GameAudio.shared()
