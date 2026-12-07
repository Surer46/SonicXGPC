class_name LevelTriggers
extends RefCounted
## Disparadores del layout de un acto (kind == "trigger", bloque A16).
##
## Estado y paso de los disparadores de Final Fall (frames 9 y 10):
## - Estado de fondo para A17 (parallax): bg_outside, bg_inside, bg_inside_2,
##   bg_outside_2 (frame 9 G225 #2203/#2211-#2213/#2331; frame 10 G222
##   #2186-#2190). Emite background_changed(state) cuando cambia el valor del
##   contador `background`.
## - Caída de entrada de Final Fall Act 1: fall_intro_lock (Active 5, #2390,
##   #2214) y fall_intro_unlock (FlagAllowXto1, #2391, #2214). Bloquea la
##   entrada del jugador (regla 6d: sustituye input_source por una fuente vacía
##   y la restaura al desbloquear o reaparecer) y emite fall_intro_changed(p, locked).
## - Secreto de zona: zone_secret (Secret Sensor, frame 9 G219 #2131; frame 10
##   G215 #2058). Disparo de una sola vez (zonesecret 0 -> 1); emite
##   zone_secret_found(p, trigger_id) y sound_requested(sample).
## - Filtro de resortes para Knuckles: knuckles_spring_filter (knuckles destroy,
##   frame 9 G225 #2206; frame 10 G222 #2173). Con Knuckles (character_id == 2),
##   retira los RedSpring_Up 2 que solapen la caja del disparador y emite
##   spring_filtered(spring, trigger_id).

const C = preload("res://engine/physics_constants.gd")

signal background_changed(state: int)
signal fall_intro_changed(player: Player, locked: bool)
signal zone_secret_found(player: Player, trigger_id: int)
signal sound_requested(sample_name: String)
signal spring_filtered(spring: Spring, trigger_id: int)

const BG_TYPES := ["bg_outside", "bg_inside", "bg_inside_2", "bg_outside_2"]
const GAMEPLAY_TYPES := [
	"fall_intro_lock",
	"fall_intro_unlock",
	"zone_secret",
	"knuckles_spring_filter",
]
const SUPPORTED_TYPES := [
	"bg_outside",
	"bg_inside",
	"bg_inside_2",
	"bg_outside_2",
	"fall_intro_lock",
	"fall_intro_unlock",
	"zone_secret",
	"knuckles_spring_filter",
	"fang_boss_start",
	"fang_boss_stop",
	"fang_limit_left",
	"fang_limit_right",
	"fang_boss_floor",
	"fang_hitbox",
]
## Los fang_* (A19a) solo se guardan aquí: los evalúa FangBoss con rect_of().


class Trigger:
	extends RefCounted
	var id := 0
	var object_name := ""
	var trigger_type := ""
	## Rectángulo de activación AABB en píxeles enteros: (x - hx, y - hy, w, h).
	var rect := Rect2i()
	var active := true

	static func create(p_id: int, p_name: String, p_type: String, p_rect: Rect2i) -> Trigger:
		var t := Trigger.new()
		t.id = p_id
		t.object_name = p_name
		t.trigger_type = p_type
		t.rect = p_rect
		return t


## Fuente de entrada neutra durante fall_intro_lock: cumple el contrato de
## InputSource llamando poll() exactamente una vez por tick sobre inner,
## descartando su estado y devolviendo entrada vacía.
class _LockedInput:
	extends InputSource
	var inner: InputSource

	func _init(p_inner: InputSource = null) -> void:
		inner = p_inner

	func poll() -> InputState:
		if inner != null:
			inner.poll()
		return InputState.new()


var triggers: Array = []
var frame_index := -1
## Valor actual del contador `background` de Fusion (para A17).
var background_state := C.BG_STATE_DEFAULT
## Contador `zonesecret` (0 = no encontrado, true = 1).
var secret_discovered := false
var _initialized := false
## Ticks transcurridos desde la carga del acto o el último respawn (Timer de Fusion para #2190).
var _bg_timer_ticks := 0
## Jugadores con la entrada bloqueada por fall_intro_lock (instance_id -> {player, input}).
var _locked_inputs := {}
## Jugadores que ya completaron fall_intro_unlock (instance_id -> true).
var _fall_intro_done := {}


## Tipos de disparador soportados por este módulo.
static func supports(trigger_type: String) -> bool:
	return trigger_type in SUPPORTED_TYPES


## Caja del objeto `Player` de Fusion (28x28 con hotspot (14, 14), igual que LayerSwitcher).
static func player_box(p: Player) -> Rect2i:
	return Rect2i(
		p.pixel_x() - C.FUSION_PLAYER_BOX_HALF,
		p.pixel_y() - C.FUSION_PLAYER_BOX_HALF,
		C.FUSION_PLAYER_BOX_SIZE,
		C.FUSION_PLAYER_BOX_SIZE
	)


## Caja de `Player_CharacterSensor` (imagen 400: 27x34, hotspot (13, 20)), con
## borde inferior extendido a max(14, y_radius + 1) para compensar Sonic Worlds
## (y_radius 14) frente a Sonic 2 (y_radius 19).
static func character_sensor_box(p: Player) -> Rect2i:
	var yr := C.SONIC_ROLL_HEIGHT_RADIUS if p.rolling else C.SONIC_HEIGHT_RADIUS
	var bottom := maxi(C.FUSION_CHAR_SENSOR_BOTTOM, yr + C.FUSION_CHAR_SENSOR_FLOOR_MARGIN)
	return Rect2i(
		p.pixel_x() - C.FUSION_CHAR_SENSOR_LEFT,
		p.pixel_y() - C.FUSION_CHAR_SENSOR_TOP,
		C.FUSION_CHAR_SENSOR_WIDTH,
		C.FUSION_CHAR_SENSOR_TOP + bottom
	)


## Caja de `RedSpring_Up 2` (imagen 334: 32x15) alrededor de su centro (s.x, s.y).
static func spring_box(s: Spring) -> Rect2i:
	return Rect2i(
		s.x - C.TRIGGER_KNUX_SPRING_HALF_W,
		s.y - C.TRIGGER_KNUX_SPRING_HALF_H,
		C.TRIGGER_KNUX_SPRING_W,
		C.TRIGGER_KNUX_SPRING_H
	)


## Valor del contador `background` que asigna un trigger bg_* según el frame.
## Devuelve -1 si el tipo no aplica.
static func bg_state_for(trigger_type: String, p_frame_index: int) -> int:
	if p_frame_index == C.FRAME_FINAL_FALL_2:
		match trigger_type:
			"bg_outside_2":
				return C.BG_STATE_FF2_OUTSIDE_2
			"bg_outside":
				return C.BG_STATE_FF2_OUTSIDE
			"bg_inside", "bg_inside_2":
				return C.BG_STATE_FF2_INSIDE
	else:
		match trigger_type:
			"bg_outside":
				return C.BG_STATE_FF1_OUTSIDE
			"bg_inside", "bg_inside_2":
				return C.BG_STATE_FF1_INSIDE
	return -1


## Orden de evaluación de los tipos bg_* en Fusion dentro de cada tick:
## Frame 9: #2211 outside -> #2212 inside -> #2213 inside 2.
## Frame 10: #2186 outside -> #2187 inside -> #2188 outside 2 -> #2189 inside 2.
static func _bg_order(p_frame_index: int) -> Array[String]:
	if p_frame_index == C.FRAME_FINAL_FALL_2:
		return ["bg_outside", "bg_inside", "bg_outside_2", "bg_inside_2"]
	return ["bg_outside", "bg_inside", "bg_inside_2"]


func setup(p_triggers: Array, p_frame_index: int = -1) -> void:
	_restore_all_inputs()
	triggers = p_triggers
	frame_index = p_frame_index
	background_state = C.BG_STATE_DEFAULT
	secret_discovered = false
	_initialized = false
	_bg_timer_ticks = 0
	_fall_intro_done = {}
	for t: Trigger in triggers:
		t.active = true


func clear() -> void:
	_restore_all_inputs()
	triggers = []
	frame_index = -1
	background_state = C.BG_STATE_DEFAULT
	secret_discovered = false
	_initialized = false
	_bg_timer_ticks = 0
	_fall_intro_done = {}


## Limpieza al reaparecer en Level._respawn(p): restaura la fuente de entrada si
## estaba bloqueada, limpia _fall_intro_done, reinicia el contador de #2190 y
## restablece background_state reevaluando los eventos de inicio de frame (#2203).
func on_player_respawn(p: Player) -> void:
	if p == null:
		return
	var pid := p.get_instance_id()
	if _locked_inputs.has(pid):
		var entry: Dictionary = _locked_inputs[pid]
		p.input_source = entry["input"]
		_locked_inputs.erase(pid)
		fall_intro_changed.emit(p, false)
	_fall_intro_done.erase(pid)
	_bg_timer_ticks = 0
	_initialized = false
	var initial_bg := C.BG_STATE_DEFAULT
	if frame_index == C.FRAME_FINAL_FALL_1 and p.pixel_y() > C.BG_FF1_START_INSIDE_Y:
		initial_bg = C.BG_STATE_FF1_INSIDE
	_set_background_state(initial_bg)


## Limpieza al quitar un jugador en Level.remove_player(p): restaura la fuente
## de entrada original si estaba bloqueada por fall_intro_lock.
func on_player_removed(p: Player) -> void:
	if p == null:
		return
	var pid := p.get_instance_id()
	if _locked_inputs.has(pid):
		var entry: Dictionary = _locked_inputs[pid]
		p.input_source = entry["input"]
		_locked_inputs.erase(pid)
		fall_intro_changed.emit(p, false)
	_fall_intro_done.erase(pid)


## Desactiva los disparadores cuyo object_name o trigger_type coincida con nombre
## (p. ej. Frame 10 #2160: cuando cutscebe.A > 340, desactiva "outside 2" e
## "inside 2"). Devuelve la cantidad de disparadores desactivados.
func disable_trigger(nombre: String) -> int:
	var count := 0
	for t: Trigger in triggers:
		if t.active and (t.object_name == nombre or t.trigger_type == nombre):
			t.active = false
			count += 1
	return count


## Rectángulo del primer disparador activo de ese tipo (Rect2i() si no hay).
func rect_of(trigger_type: String) -> Rect2i:
	for t: Trigger in triggers:
		if t.active and t.trigger_type == trigger_type:
			return t.rect
	return Rect2i()


## true si el jugador p tiene la entrada bloqueada por fall_intro_lock.
func is_player_intro_locked(p: Player) -> bool:
	if p == null:
		return false
	return _locked_inputs.has(p.get_instance_id())


func step(level: Node) -> void:
	var players: Array = level.players
	if not _initialized:
		_initialized = true
		_apply_start_of_frame_bg(players)
	_step_knuckles_spring_filter(level, players)
	_step_zone_secret(players)
	_step_bg(players)
	_step_fall_intro(players)
	_bg_timer_ticks += 1


func _apply_start_of_frame_bg(players: Array) -> void:
	# Frame 9 G225 #2203: Start of frame, si Player_MovementValues.Y > 2814 -> background = 1.
	if frame_index == C.FRAME_FINAL_FALL_1:
		for p: Player in players:
			if p.pixel_y() > C.BG_FF1_START_INSIDE_Y:
				_set_background_state(C.BG_STATE_FF1_INSIDE)


func _step_bg(players: Array) -> void:
	var order := _bg_order(frame_index)
	for p: Player in players:
		var box := player_box(p)
		for tt: String in order:
			for t: Trigger in triggers:
				if not t.active or t.trigger_type != tt:
					continue
				if t.rect.intersects(box):
					var st := bg_state_for(tt, frame_index)
					if st >= 0:
						_set_background_state(st)
		# Frame 10 G222 #2190: X > 1500 y Timer < 500 ms (0..29 ticks desde carga/respawn) -> background = 1.
		if frame_index == C.FRAME_FINAL_FALL_2 and _bg_timer_ticks < C.BG_FF2_CHECKPOINT_TICKS and p.pixel_x() > C.BG_FF2_CHECKPOINT_X:
			_set_background_state(C.BG_STATE_FF2_OUTSIDE)


func _step_zone_secret(players: Array) -> void:
	if secret_discovered:
		return
	for p: Player in players:
		var box := player_box(p)
		for t: Trigger in triggers:
			if not t.active or t.trigger_type != "zone_secret":
				continue
			if t.rect.intersects(box):
				secret_discovered = true
				zone_secret_found.emit(p, t.id)
				var sample := C.TRIGGER_SECRET_SOUND_FF2 if frame_index == C.FRAME_FINAL_FALL_2 else C.TRIGGER_SECRET_SOUND_FF1
				sound_requested.emit(sample)
				return


func _step_knuckles_spring_filter(level: Node, players: Array) -> void:
	var has_knuckles := false
	for p: Player in players:
		if KnuxRock.is_knuckles(p):
			has_knuckles = true
			break
	if not has_knuckles:
		return
	var springs: Array = level.springs
	if springs.is_empty():
		return
	for t: Trigger in triggers:
		if not t.active or t.trigger_type != "knuckles_spring_filter":
			continue
		var kept: Array = []
		var changed := false
		for s: Spring in springs:
			if s.object_name == C.TRIGGER_KNUX_SPRING_NAME and t.rect.intersects(spring_box(s)):
				changed = true
				spring_filtered.emit(s, t.id)
			else:
				kept.append(s)
		if changed:
			springs = kept
	level.springs = springs


func _step_fall_intro(players: Array) -> void:
	for p: Player in players:
		# #2214: con Knuckles (GlobalVal(1) == 2), fall_intro no aplica.
		if KnuxRock.is_knuckles(p):
			continue
		var pid := p.get_instance_id()
		if _fall_intro_done.has(pid):
			continue
		var sbox := character_sensor_box(p)
		# #2390: Player_CharacterSensor solapa Active 5 -> Ignore Control y anim Y = 9.
		for t: Trigger in triggers:
			if not t.active or t.trigger_type != "fall_intro_lock":
				continue
			if t.rect.intersects(sbox):
				if not _locked_inputs.has(pid):
					_locked_inputs[pid] = {"player": p, "input": p.input_source}
					p.input_source = _LockedInput.new(p.input_source)
					fall_intro_changed.emit(p, true)
				break
		# #2391: Player_CharacterSensor solapa FlagAllowXto1 -> Restore Control y
		# destruye ambos disparadores para este jugador.
		for t: Trigger in triggers:
			if not t.active or t.trigger_type != "fall_intro_unlock":
				continue
			if t.rect.intersects(sbox):
				_fall_intro_done[pid] = true
				if _locked_inputs.has(pid):
					var entry: Dictionary = _locked_inputs[pid]
					p.input_source = entry["input"]
					_locked_inputs.erase(pid)
					fall_intro_changed.emit(p, false)
				break


func _restore_all_inputs() -> void:
	for pid: int in _locked_inputs:
		var entry: Dictionary = _locked_inputs[pid]
		var p: Player = entry["player"]
		if is_instance_valid(p):
			p.input_source = entry["input"]
	_locked_inputs = {}


func _set_background_state(new_state: int) -> void:
	if new_state == background_state:
		return
	background_state = new_state
	background_changed.emit(background_state)
