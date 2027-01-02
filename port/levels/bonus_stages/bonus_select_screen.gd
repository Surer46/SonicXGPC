class_name BonusSelectScreen
extends Node2D
## Pantalla del selector de fases de bonus (bonus_select_screen.tscn): une las
## reglas (BonusSelect) con la vista, la entrada, el sonido y el fundido de
## salida. No cambia de escena: avisa con 'chosen'. Guía:
## docs/eventos/bonus-stages.md, §1.2.

## Al terminar la salida (C #17 a #23), una sola vez. 'phase' va de 1 a 7.
signal chosen(phase: int)

const DATA_PATH := "res://assets/bonus_stages/select/select.json"
const MUSIC := "Bonus Stage Select"
const SND_MOVE := "Blip"
const SND_ENTER := "EnterSS"
## Ticks del fundido a blanco de salida.
const EXIT_TICKS := 25

@export var auto_step := true

var select: BonusSelect
var view: BonusSelectView
var audio: GameAudio
var view_size := Vector2i.ZERO
## Lo pedido a GameAudio, en orden (para pruebas).
var played: Array[String] = []

var _gesture := TouchGesture.new()
var _fade := ColorRect.new()
var _exit_phase := 0
var _exit_tick := 0


## Antes de entrar al árbol. 'emeralds' y 'records' van por casilla (ver
## BonusSelect); 'character' es PhysicsConstants.CHARACTER_*.
func setup(character: int, emeralds: Array, records: Array, p_view_size: Vector2i,
		p_audio: GameAudio = null) -> void:
	view_size = p_view_size
	select = BonusSelect.new(emeralds, records)
	select.moved.connect(_play.bind(SND_MOVE))
	select.denied.connect(_on_denied)
	select.chosen.connect(_on_chosen)
	view = BonusSelectView.new()
	add_child(view)
	view.setup(select, JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)),
			character, view_size)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.size = Vector2(view_size)
	add_child(_fade)
	MenuScreenSetup.show_fade(_fade, false, 0, EXIT_TICKS)
	_gesture.tapped.connect(_tap)
	audio = p_audio if p_audio != null else GameAudio.shared()
	audio.play_music(MUSIC, true, true)
	played.append(MUSIC)
	_sync_cursor()


func _ready() -> void:
	if select != null:
		return
	# La del viaje desde un acto; sin él (abierta sola), las siete con Sonic.
	var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	if not BonusTrip.enter_select(self, size):
		var all: Array[bool] = [true, true, true, true, true, true, true]
		setup(PhysicsConstants.CHARACTER_SONIC, all, [], size)
	ScreenMode.apply(get_window(), view_size)


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _process(_delta: float) -> void:
	var next_view := ScreenMode.follow_window(get_window(), view_size)
	if next_view != Vector2i.ZERO:
		resize_view(next_view)


func _input(event: InputEvent) -> void:
	MenuScreenSetup.route_input(self, event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_gesture.cancel()
		_stop_music()


func resize_view(p_size: Vector2i) -> void:
	view_size = p_size
	_gesture.cancel()
	view.resize(p_size)
	_fade.size = Vector2(p_size)


## Un tick fijo.
func step() -> void:
	if select == null:
		return
	_gesture.advance(1.0 / Engine.physics_ticks_per_second)
	view.step()
	_sync_cursor()
	# El fundido espera a que termine el parpadeo del toque.
	if _exit_phase == 0 or _exit_tick >= EXIT_TICKS or view.is_blinking():
		return
	_exit_tick += 1
	MenuScreenSetup.show_fade(_fade, true, _exit_tick, EXIT_TICKS)
	if _exit_tick == EXIT_TICKS:
		chosen.emit(_exit_phase)


func handle_input(event: InputEvent) -> bool:
	if select == null or select.locked or event == null:
		return false
	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false
	TouchAvailability.observe_input(event)
	_sync_cursor()
	event = TouchAvailability.as_pointer(event)
	if TouchAvailability.is_real_touch_event(event):
		return _gesture.handle_event(event)
	var click: Variant = UiInput.pointer_press(event)
	if click != null:
		_tap(click)
	elif UiInput.is_left(event):
		select.move(-1)
	elif UiInput.is_right(event):
		select.move(1)
	elif UiInput.is_accept(event):
		select.confirm()
	else:
		return false
	view.queue_redraw()
	return true


func fade_rect() -> ColorRect:
	return _fade


func _tap(pos: Vector2) -> void:
	var slot := view.slot_at(pos)
	if slot < 0:
		return
	select.choose(slot)
	if select.locked:
		view.blink(slot)


func _sync_cursor() -> void:
	view.cursor_visible = not TouchAvailability.use_touch_view() or TouchAvailability.show_cursor()


func _on_chosen(phase: int) -> void:
	_exit_phase = phase
	_stop_music()
	_play(SND_ENTER)


func _on_denied() -> void:
	MenuAudio.cursor(audio)
	played.append(MenuAudio.SND_CURSOR)


func _play(sample: String) -> void:
	audio.play_effect(sample)
	played.append(sample)


func _stop_music() -> void:
	if audio != null and audio.current_music_id() == AudioCatalog.find_id(MUSIC):
		audio.stop_music()
