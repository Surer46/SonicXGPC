class_name FlightPlayer
extends Node
## Simulación de jugador en nivel de vuelo sin terreno (A93).
##
## No hereda de Player ni conoce el dibujo ni el nombre de la zona. Trabaja a
## 60 ticks fijos con posiciones en subpíxeles (1/256 de px) y lee su entrada
## de una InputSource con un único poll() por tick (regla 6d). Todas las
## constantes físicas viven en PhysicsConstants.

signal control_gained
signal boost_started
signal rings_lost(x_px: float, y_px: float, count: int)
signal hit_received
signal defeated
signal fell_off_screen
signal victory_exited

enum State { ENTERING, ACTIVE, DEFEATED, VICTORY }
enum EntryPhase { DIRECT = 0, WAITING_BOSS = 1, FLYING_IN = 2, REBOUNDING = 3 }
enum PushKind { NONE = 0, MEDIUM = 1, LARGE = 2 }

var input_source: InputSource = null
var state: int = State.ENTERING
var entry_waits_for_boss: bool = false
var entry_phase: int = EntryPhase.DIRECT

## Posición base en subpíxeles (1/256 de píxel). El balanceo no modifica y_sub.
var x_sub: int = PhysicsConstants.FLIGHT_ENTRY_START_X_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
var y_sub: int = PhysicsConstants.FLIGHT_ENTRY_Y_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
## Velocidades en subpíxeles por tick.
var xsp_sub: int = 0
var ysp_sub: int = 0
## Empuje externo en X (subpíxeles/tick) para peligros y jefe (A94/A95).
## Suma a la velocidad horizontal y el límite izquierdo (x = 20) lo pone a 0.
var external_push_x_sub: int = 0
## Perfil de empuje activo (NONE / MEDIUM / LARGE) y ticks restantes.
var push_kind: int = PushKind.NONE
var push_timer: int = 0

## Contador de impulso (30 -> 0). Mientras sea > 0 no hay control horizontal.
var boost_timer: int = 0
## Ángulo entero de balanceo en grados [0..359], avanza +3 por tick.
var bob_angle_deg: int = 0
## Dirección vertical pedida en el último tick (-1 arriba, 0 nada, +1 abajo),
## leída por la presentación para inclinar el sprite sin duplicar la entrada.
var vertical_input: int = 0
## Temporizador de golpe (para A94/A95; > 0 muestra animación 1 en presentación).
var hurt_timer: int = 0
## Golpe de cohete o láser (A95): duración de animación 1 y empuje que decae 0,2 px/tick.
var hit_stun_timer: int = 0
var hit_push_x_sub: int = 0
## Contadores de salida en victoria (A95).
var victory_timer: int = 0
var victory_exited_screen: bool = false

## Contador de gasto de anillos (1 anillo/s en ACTIVE).
var ring_drain_timer: int = PhysicsConstants.FLIGHT_RING_DRAIN_INTERVAL_TICKS

## Estado de derrota y vidas (mismas reglas y constantes que Player/PlayerHealth).
var gone: bool = false
var game_over: bool = false
var restart_countdown: int = 0

## Estado de HUD (interfaz mínima compartida con LevelHud).
var score: int = 0
var act_time: int = 0
var rings: int = PhysicsConstants.FLIGHT_START_RINGS
var lives: int = PhysicsConstants.LIVES_START
var is_super: bool = true

## Último InputState leído (útil para diagnóstico y pruebas).
var last_input: InputState = InputState.new()


func reset_entry() -> void:
	score = 0
	lives = PhysicsConstants.LIVES_START
	reset_for_restart()


## Reinicia posición, anillos, estado y contadores conservando vidas y puntuación.
func reset_for_restart() -> void:
	state = State.ENTERING
	entry_phase = EntryPhase.WAITING_BOSS if entry_waits_for_boss else EntryPhase.DIRECT
	x_sub = PhysicsConstants.FLIGHT_ENTRY_START_X_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	y_sub = PhysicsConstants.FLIGHT_ENTRY_Y_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	xsp_sub = 0
	ysp_sub = 0
	external_push_x_sub = 0
	push_kind = PushKind.NONE
	push_timer = 0
	boost_timer = 0
	bob_angle_deg = 0
	vertical_input = 0
	hurt_timer = 0
	hit_stun_timer = 0
	hit_push_x_sub = 0
	victory_timer = 0
	victory_exited_screen = false
	ring_drain_timer = PhysicsConstants.FLIGHT_RING_DRAIN_INTERVAL_TICKS
	gone = false
	game_over = false
	restart_countdown = 0
	act_time = 0
	rings = PhysicsConstants.FLIGHT_START_RINGS
	is_super = true
	last_input = InputState.new()


func set_entry_waits_for_boss(waits: bool) -> void:
	entry_waits_for_boss = waits
	if state == State.ENTERING and (entry_phase == EntryPhase.DIRECT or entry_phase == EntryPhase.WAITING_BOSS):
		entry_phase = EntryPhase.WAITING_BOSS if waits else EntryPhase.DIRECT


func begin_entry_fly_in() -> void:
	if state == State.ENTERING and entry_phase == EntryPhase.WAITING_BOSS:
		entry_phase = EntryPhase.FLYING_IN
		xsp_sub = PhysicsConstants.FLIGHT_ENTRY_SPEED_SUB


func begin_entry_rebound() -> void:
	if state == State.ENTERING and entry_phase == EntryPhase.FLYING_IN:
		entry_phase = EntryPhase.REBOUNDING
		var target_x := PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB
		if x_sub > target_x:
			xsp_sub = -PhysicsConstants.FLIGHT_ENTRY_REBOUND_SPEED_SUB
		elif x_sub < target_x:
			xsp_sub = PhysicsConstants.FLIGHT_ENTRY_REBOUND_SPEED_SUB
		else:
			xsp_sub = 0


## Posición X en píxeles (punto flotante desde subpíxeles).
func x_px() -> float:
	return float(x_sub) / float(PhysicsConstants.SUBPIXELS_PER_PIXEL)


## Posición Y base en píxeles (sin balanceo).
func y_px() -> float:
	return float(y_sub) / float(PhysicsConstants.SUBPIXELS_PER_PIXEL)


## Desplazamiento vertical de balanceo en píxeles: 4 * sin(a).
func bob_offset_px() -> float:
	if state == State.DEFEATED:
		return 0.0
	return float(PhysicsConstants.FLIGHT_BOB_AMPLITUDE_PX) * sin(deg_to_rad(float(bob_angle_deg)))


## Posición Y para dibujo y colisión (base + balanceo).
func collision_y_px() -> float:
	return y_px() + bob_offset_px()


## Inicia un perfil de empuje hacia la izquierda (asteroide mediano o grande).
## Si `set_hurt` es true (choque con el cuerpo del jefe), activa también el
## temporizador de golpe para que la vista muestre la animación 1; los
## asteroides lo llaman en false: empujan, pero Sonic sigue con la de volar.
func start_push(kind: int, set_hurt: bool = true) -> void:
	if state != State.ACTIVE:
		return
	if kind == PushKind.MEDIUM:
		push_kind = PushKind.MEDIUM
		push_timer = PhysicsConstants.FLIGHT_PUSH_MEDIUM_DURATION
		external_push_x_sub = _push_step_speed(push_kind, push_timer)
		if set_hurt:
			hurt_timer = maxi(hurt_timer, push_timer)
	elif kind == PushKind.LARGE:
		push_kind = PushKind.LARGE
		push_timer = PhysicsConstants.FLIGHT_PUSH_LARGE_DURATION
		external_push_x_sub = _push_step_speed(push_kind, push_timer)
		if set_hurt:
			hurt_timer = maxi(hurt_timer, push_timer)


func clear_push() -> void:
	push_kind = PushKind.NONE
	push_timer = 0
	external_push_x_sub = 0


func is_hit_invulnerable() -> bool:
	return hit_stun_timer > 0 or hit_push_x_sub < 0


## Golpe de cohete o láser (A95): animación 1, empuje -3 px/tick mientras dura
## y luego baja 0,2 px/tick hasta 0; sin control horizontal ni nuevos golpes.
func apply_projectile_hit() -> bool:
	if state != State.ACTIVE or is_hit_invulnerable():
		return false
	hit_stun_timer = PhysicsConstants.FLIGHT_HIT_STUN_TICKS
	hit_push_x_sub = PhysicsConstants.FLIGHT_HIT_PUSH_SPEED_SUB
	hurt_timer = maxi(hurt_timer, hit_stun_timer)
	boost_timer = 0
	xsp_sub = 0
	clear_push()
	hit_received.emit()
	return true


## Pasa al estado de victoria al caer el jefe (A95).
func trigger_victory() -> void:
	if state == State.DEFEATED or state == State.VICTORY:
		return
	state = State.VICTORY
	clear_push()
	hit_stun_timer = 0
	hit_push_x_sub = 0
	boost_timer = 0
	vertical_input = 0
	hurt_timer = 0
	victory_timer = 0
	victory_exited_screen = false


## True si Sonic en este tick puede romper asteroides y recoger anillos: en
## ACTIVE y durante la entrada (salvo esperando al jefe fuera de la pantalla).
## En DEFEATED y VICTORY no toca nada.
func touches_hazards() -> bool:
	if state == State.ACTIVE:
		return true
	if state == State.ENTERING:
		return entry_phase != EntryPhase.WAITING_BOSS
	return false


func add_rings(count: int) -> void:
	if count <= 0 or not touches_hazards():
		return
	rings += count


## Quita anillos sin bajar de 0 y emite rings_lost para los anillos visuales (A95).
## Si llega a 0 dispara la derrota. Devuelve los anillos realmente restados.
func lose_rings(amount: int = PhysicsConstants.FLIGHT_LOSE_RINGS_COUNT) -> int:
	if state != State.ACTIVE or amount <= 0:
		return 0
	var lost := mini(rings, amount)
	rings = maxi(0, rings - amount)
	if lost > 0:
		rings_lost.emit(x_px(), collision_y_px(), lost)
	if rings == 0:
		trigger_defeat()
	else:
		hurt_timer = maxi(hurt_timer, PhysicsConstants.FLIGHT_HURT_RING_LOSS_TICKS)
	return lost


## Pasa al estado de derrota: deja de responder y cae desde donde estaba.
func trigger_defeat() -> void:
	if state == State.DEFEATED:
		return
	y_sub = roundi(collision_y_px() * float(PhysicsConstants.SUBPIXELS_PER_PIXEL))
	state = State.DEFEATED
	xsp_sub = 0
	ysp_sub = 0
	clear_push()
	hit_stun_timer = 0
	hit_push_x_sub = 0
	boost_timer = 0
	vertical_input = 0
	hurt_timer = 0
	is_super = false
	defeated.emit()


## Igual que PlayerHealth.needs_respawn: cayó, tiene vidas y terminó el fundido.
func needs_restart() -> bool:
	return PlayerHealth.needs_respawn(self)


## Avanza un tick de física (60 Hz) dentro de los límites de view_size.
func tick(view_size: Vector2i) -> void:
	var inp := input_source.poll() if input_source != null else InputState.new()
	last_input = inp

	if state == State.DEFEATED:
		vertical_input = 0
		_step_defeated(view_size)
		return

	bob_angle_deg = (bob_angle_deg + PhysicsConstants.FLIGHT_BOB_DEG_PER_TICK) % 360
	if hurt_timer > 0:
		hurt_timer -= 1

	if state == State.ENTERING:
		vertical_input = 0
		_step_entry()
		return

	if state == State.VICTORY:
		vertical_input = 0
		_step_victory(view_size)
		return

	act_time += 1
	_step_active(inp, view_size)
	_step_ring_drain()


func _step_entry() -> void:
	if entry_phase == EntryPhase.WAITING_BOSS:
		return
	if entry_phase == EntryPhase.FLYING_IN:
		xsp_sub = PhysicsConstants.FLIGHT_ENTRY_SPEED_SUB
		x_sub += xsp_sub
		return
	if entry_phase == EntryPhase.REBOUNDING:
		_step_entry_rebound()
		return

	var target_x := PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB
	var remaining := target_x - x_sub
	if remaining <= 0:
		x_sub = target_x
		xsp_sub = 0
		state = State.ACTIVE
		control_gained.emit()
		return

	var decel := PhysicsConstants.FLIGHT_ENTRY_DECEL_SUB
	var stop_dist := 0
	if xsp_sub > 0:
		stop_dist = int((xsp_sub * (xsp_sub + decel)) / (2 * decel))
	if xsp_sub > 0 and remaining <= stop_dist:
		xsp_sub = maxi(decel, xsp_sub - decel)
	else:
		xsp_sub = PhysicsConstants.FLIGHT_ENTRY_SPEED_SUB

	x_sub += mini(xsp_sub, remaining)
	if x_sub >= target_x:
		x_sub = target_x
		xsp_sub = 0
		state = State.ACTIVE
		control_gained.emit()


func _step_entry_rebound() -> void:
	var target_x := PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB
	var diff := target_x - x_sub
	if diff == 0:
		xsp_sub = 0
		state = State.ACTIVE
		control_gained.emit()
		return
	var dir := 1 if diff > 0 else -1
	var remaining := absi(diff)
	var decel := PhysicsConstants.FLIGHT_ENTRY_DECEL_SUB
	var speed := absi(xsp_sub)
	var stop_dist := 0
	if speed > 0:
		stop_dist = int((speed * (speed + decel)) / (2 * decel))
	if speed > 0 and remaining <= stop_dist:
		speed = maxi(decel, speed - decel)
	else:
		speed = PhysicsConstants.FLIGHT_ENTRY_REBOUND_SPEED_SUB
	var step := mini(speed, remaining)
	xsp_sub = dir * speed
	x_sub += dir * step
	if x_sub == target_x:
		xsp_sub = 0
		state = State.ACTIVE
		control_gained.emit()


func _step_victory(view_size: Vector2i) -> void:
	if victory_exited_screen:
		return
	var target_speed := 0
	if victory_timer >= PhysicsConstants.FLIGHT_VICTORY_SLOW_END_TICK:
		target_speed = PhysicsConstants.FLIGHT_VICTORY_FAST_SPEED_SUB
	elif victory_timer >= PhysicsConstants.FLIGHT_VICTORY_WAIT_TICKS:
		target_speed = PhysicsConstants.FLIGHT_VICTORY_SLOW_SPEED_SUB
	ysp_sub = _approach(ysp_sub, target_speed, PhysicsConstants.FLIGHT_ACCEL_Y)
	xsp_sub = _approach(xsp_sub, target_speed, PhysicsConstants.FLIGHT_ACCEL_X)
	y_sub += ysp_sub
	x_sub += xsp_sub
	var max_x := (view_size.x - PhysicsConstants.FLIGHT_BOUND_RIGHT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	if x_sub >= max_x:
		x_sub = max_x
		xsp_sub = 0
	victory_timer += 1
	var exit_y := (view_size.y + PhysicsConstants.FLIGHT_VICTORY_EXIT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	if y_sub > exit_y:
		victory_exited_screen = true
		victory_exited.emit()


func _step_active(inp: InputState, view_size: Vector2i) -> void:
	# 1. Vertical: arriba -2, abajo +2, nada o ambas 0; aceleración 0,1875/tick.
	var target_y := PhysicsConstants.FLIGHT_TARGET_Y_IDLE
	if inp.up and not inp.down:
		target_y = PhysicsConstants.FLIGHT_TARGET_Y_UP
		vertical_input = -1
	elif inp.down and not inp.up:
		target_y = PhysicsConstants.FLIGHT_TARGET_Y_DOWN
		vertical_input = 1
	else:
		vertical_input = 0
	ysp_sub = _approach(ysp_sub, target_y, PhysicsConstants.FLIGHT_ACCEL_Y)
	var min_y := PhysicsConstants.FLIGHT_BOUND_TOP_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var max_y := (view_size.y - PhysicsConstants.FLIGHT_BOUND_BOTTOM_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	ysp_sub = clampi(ysp_sub, -_brake_speed(y_sub - min_y), _brake_speed(max_y - y_sub))

	# 2. Golpe de proyectil o impulso o control horizontal normal.
	var move_x := 0
	if is_hit_invulnerable():
		move_x = hit_push_x_sub
		xsp_sub = 0
	else:
		if boost_timer == 0 and inp.jump_pressed and x_sub < PhysicsConstants.FLIGHT_BOOST_MAX_X_SUB:
			boost_timer = PhysicsConstants.FLIGHT_BOOST_DURATION
			xsp_sub = 0
			boost_started.emit()

		if boost_timer > 0:
			boost_timer -= 1
			move_x = _boost_step_speed(boost_timer)
			if boost_timer == 0:
				xsp_sub = 0
		else:
			var target_x := PhysicsConstants.FLIGHT_TARGET_X_IDLE
			if inp.right and not inp.left:
				target_x = PhysicsConstants.FLIGHT_TARGET_X_RIGHT
			elif inp.left and not inp.right:
				target_x = PhysicsConstants.FLIGHT_TARGET_X_LEFT
			xsp_sub = _approach(xsp_sub, target_x, PhysicsConstants.FLIGHT_ACCEL_X)
			move_x = xsp_sub

	x_sub += move_x + external_push_x_sub
	y_sub += ysp_sub

	# 3. Límites de pantalla: al llegar, la velocidad de ese eje pasa a 0.
	# El límite izquierdo (x = 20) también pone fin al empuje externo.
	var min_x := PhysicsConstants.FLIGHT_BOUND_LEFT_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var max_x := (view_size.x - PhysicsConstants.FLIGHT_BOUND_RIGHT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL

	if x_sub <= min_x:
		x_sub = min_x
		xsp_sub = 0
		clear_push()
		if hit_stun_timer == 0:
			hit_push_x_sub = 0
	elif x_sub >= max_x:
		x_sub = max_x
		xsp_sub = 0

	if hit_stun_timer > 0:
		hit_stun_timer -= 1
	elif hit_push_x_sub < 0:
		hit_push_x_sub = mini(0, hit_push_x_sub + PhysicsConstants.FLIGHT_HIT_PUSH_DECAY_SUB)

	if push_timer > 0:
		push_timer -= 1
		if push_timer == 0:
			clear_push()
		else:
			external_push_x_sub = _push_step_speed(push_kind, push_timer)

	if y_sub <= min_y:
		y_sub = min_y
		ysp_sub = 0
	elif y_sub >= max_y:
		y_sub = max_y
		ysp_sub = 0


func _step_ring_drain() -> void:
	if state != State.ACTIVE:
		return
	ring_drain_timer -= 1
	if ring_drain_timer <= 0:
		ring_drain_timer = PhysicsConstants.FLIGHT_RING_DRAIN_INTERVAL_TICKS
		rings = maxi(0, rings - 1)
		if rings == 0:
			trigger_defeat()


func _step_defeated(view_size: Vector2i) -> void:
	if gone:
		PlayerHealth.step_gone(self)
		return
	ysp_sub += PhysicsConstants.FLIGHT_DEFEAT_GRAVITY_SUB
	y_sub += ysp_sub
	var bottom_limit := (view_size.y + PhysicsConstants.FLIGHT_DEFEAT_BOTTOM_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	if y_sub > bottom_limit:
		PlayerHealth.consume_life(self)
		fell_off_screen.emit()


## Velocidad más alta con la que aún se frena sin pasar de distance_sub (A364).
static func _brake_speed(distance_sub: int) -> int:
	var brake := PhysicsConstants.FLIGHT_BOUND_BRAKE_SUB
	if distance_sub < brake:
		return maxi(distance_sub, 0)
	# n pasos de frenado recorren brake * n * (n + 1) / 2.
	var steps := int((sqrt(1.0 + 8.0 * float(distance_sub) / float(brake)) - 1.0) / 2.0)
	return steps * brake


static func _approach(current: int, target: int, step: int) -> int:
	if current < target:
		return mini(current + step, target)
	if current > target:
		return maxi(current - step, target)
	return current


static func _boost_step_speed(remaining: int) -> int:
	if remaining > PhysicsConstants.FLIGHT_BOOST_T1:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_1
	if remaining > PhysicsConstants.FLIGHT_BOOST_T2:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_2
	if remaining > PhysicsConstants.FLIGHT_BOOST_T3:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_3
	if remaining > PhysicsConstants.FLIGHT_BOOST_T4:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_4
	if remaining > PhysicsConstants.FLIGHT_BOOST_T5:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_5
	return 0


static func _push_step_speed(kind: int, remaining: int) -> int:
	if remaining <= 0:
		return 0
	if kind == PushKind.MEDIUM:
		if remaining > PhysicsConstants.FLIGHT_PUSH_MEDIUM_T1:
			return PhysicsConstants.FLIGHT_PUSH_SPEED_4_SUB
		if remaining > PhysicsConstants.FLIGHT_PUSH_MEDIUM_T2:
			return PhysicsConstants.FLIGHT_PUSH_SPEED_3_SUB
		if remaining > PhysicsConstants.FLIGHT_PUSH_MEDIUM_T3:
			return PhysicsConstants.FLIGHT_PUSH_SPEED_2_SUB
		return PhysicsConstants.FLIGHT_PUSH_SPEED_1_SUB
	if kind == PushKind.LARGE:
		if remaining > PhysicsConstants.FLIGHT_PUSH_LARGE_T1:
			return PhysicsConstants.FLIGHT_PUSH_SPEED_4_SUB
		if remaining > PhysicsConstants.FLIGHT_PUSH_LARGE_T2:
			return PhysicsConstants.FLIGHT_PUSH_SPEED_3_SUB
		return PhysicsConstants.FLIGHT_PUSH_SPEED_2_SUB
	return 0
