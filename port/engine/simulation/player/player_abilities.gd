class_name PlayerAbilities
extends RefCounted
## Lo que solo hace Sonic en este juego (A17, A30, A253): peel-out, salto de
## pared, agarre a un Rotate Block y chaos dash.
##
## Funciones estáticas sobre un Player: todo el estado permanece en el jugador
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")


# --- Peel-out (A17; G3 #37-#48 de Final Fall, docs/eventos/final-fall-a17.txt) -----

## Estado de las tres habilidades como en un jugador recién creado (recarga del
## nivel y reaparición). No toca wall_edge_query: es el enlace con el Level.
static func reset_abilities(p: Player) -> void:
	p.peelout = false
	p.peelout_counter = 0
	p.wall_stuck = false
	p.walljump_counter = 0
	p.wall_side = 0
	p.wall_gap = 0
	p.chaos_dash_counter = 0
	p.chaos_dash_fired = false
	p.ramp = null
	p.ramp_pos = 0
	p.in_roll_tunnel = false
	p._shield_moves.reset()
	release_hang(p)


## Mirando arriba (M == 2): como PlayerGround, quieto en suelo plano, sin move_lock,
## sin equilibrio, con arriba (y sin abajo, izquierda ni derecha).
static func _looking_up(p: Player, input: InputState) -> bool:
	if input.left or input.right:
		return false
	if not p.grounded or p.rolling or p.spindash or p.ducking or p.move_lock != 0 or p.gsp != 0 or p.balance != 0:
		return false
	if ((p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) != 0:
		return false
	return input.up and not input.down


## #37: salto pulsado mirando arriba en el suelo -> carga (M = 199) y suena.
## Va antes del spindash: abajo + salto (ducking) sigue siendo el spindash.
static func try_peelout(p: Player, input: InputState) -> bool:
	if not input.jump_pressed or not _looking_up(p, input):
		return false
	p.peelout = true
	p.peelout_counter = 0
	p._restart_sound(C.PEELOUT_CHARGE_SOUND)
	return true


## #38-#48. Cada tick de carga: CS.G += 1, B = 0 (sin caminar). Con el contador
## ya sumado: al pasar de PEELOUT_CHARGE_TICKS suena "dash" y sale "Peel Out
## Boom" (#45, una vez); al soltar arriba, > 80 sale con B = Q * 12 (#39) y si
## no se cancela (#40; el hueco de G == 80 se cancela, ver DECISIONES.md).
## El tick de inicio ya cuenta (#37 y #38 corren en el mismo tick).
## Como el spindash, el tick termina en Sonic_LevelBound y AnglePos.
static func peelout_step(p: Player, input: InputState) -> void:
	p.peelout_counter += 1
	p.gsp = 0
	p.xsp = 0
	if p.peelout_counter == C.PEELOUT_CHARGE_TICKS + 1:
		p.sound_requested.emit(C.PEELOUT_DASH_SOUND)
		p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, p.facing_left)
	if not input.up:
		var launch := p.peelout_counter > C.PEELOUT_CHARGE_TICKS
		p.peelout = false
		p.peelout_counter = 0
		if launch:
			p.gsp = -C.PEELOUT_SPEED if p.facing_left else C.PEELOUT_SPEED
	elif p.peelout_counter > C.PEELOUT_DUST_MIN_TICKS:
		p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), p.facing_left)
	# Cargando no se mira arriba (M == 199, no 2): el bias vuelve, como en el
	# spindash.
	PlayerLook.reset_scr_part2(p)
	p.level_bound()
	PlayerTerrain.angle_pos(p)


## Cancela la carga sin velocidad (se perdió el suelo, daño, muerte...).
static func cancel_peelout(p: Player) -> void:
	p.peelout = false
	p.peelout_counter = 0


# --- Salto de pared (A17; G75 #595/#596 y G85 #707-#714) ---------------------------

## El sensor del lado side toca el borde izquierdo o derecho de la cámara, donde
## el original recorta los sensores (#365, #375) y está el marco "Active 27".
static func _at_camera_edge(p: Player, side: int) -> bool:
	return p.wall_edge_query.is_valid() and bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, side)))


## #595/#596 (decisión de Zuy, 2026-12-08, A32): en el aire, en salto, con una
## pulsación nueva del salto (jump_pressed) y un sensor lateral tocando una
## pared fuera del borde de cámara (!overlapping Active 27): se pega
## (B = G = 0, M = 49) y el contador "walljump" = 30. El original no filtra el
## ángulo de la pared.
static func try_wall_stick(p: Player, input: InputState) -> bool:
	if not p.jumping or not input.jump_pressed:
		return false
	var dl := PlayerTerrain.wall_dist(p, -1)
	var dr := PlayerTerrain.wall_dist(p, 1)
	var left := dl <= C.WALLJUMP_SENSOR_MARGIN and not _at_camera_edge(p, -1)
	var right := dr <= C.WALLJUMP_SENSOR_MARGIN and not _at_camera_edge(p, 1)
	if not (left or right):
		return false
	# Mira a la pared desde este tick (#708/#709; con las dos, gana la derecha).
	p.wall_side = 1 if right else -1
	p.wall_gap = dr if right else dl
	p.facing_left = not right
	p.wall_stuck = true
	p.walljump_counter = C.WALLJUMP_STICK_TICKS
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.sound_requested.emit(C.WALLJUMP_STICK_SOUND)
	return true


## #707-#714, un tick pegado. Devuelve true si el tick termina aquí (sigue pegado
## sin gravedad, o resbaló hasta el suelo y aterrizó); false si saltó o se soltó
## en el aire (el resto del tick es el aire normal). Orden del original:
## B = G = 0; Q según el lado (#708/#709); salto con el contador en 1..28 (#710
## derecha, #711 izquierda); contador - 1 y resbala 1 px (#712); contador 0 ->
## cae (#713); sin pared en ningún lado -> cae (#714).
static func wall_stuck_step(p: Player, input: InputState) -> bool:
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	var dl := PlayerTerrain.wall_dist(p, -1)
	var dr := PlayerTerrain.wall_dist(p, 1)
	var left := dl <= C.WALLJUMP_SENSOR_MARGIN
	var right := dr <= C.WALLJUMP_SENSOR_MARGIN
	if left:
		p.wall_side = -1
		p.wall_gap = dl
		p.facing_left = true
	if right:
		p.wall_side = 1
		p.wall_gap = dr
		p.facing_left = false
	var c := p.walljump_counter
	if c >= 1 and c <= C.WALLJUMP_LEAP_MAX_COUNTER and input.jump_pressed and (left or right):
		_wall_leap(p, -1 if right else 1)
		return false
	if c > 0:
		p.walljump_counter -= 1
		p.y_sub += C.WALLJUMP_SLIDE_SPEED
		var f := p._sensors.check_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
		if f.x < 0:
			release_wall(p)
			PlayerAir.land(p, f.x, f.z)
			return true
	if p.walljump_counter == 0 or (not left and not right):
		release_wall(p)
		return false
	PlayerLook.reset_scr_part2(p)
	return true


## #710/#711: G = -5, B = ±3 alejándose de la pared, estado de salto (rodando,
## sin rolljump), Sound_Jump.
static func _wall_leap(p: Player, away: int) -> void:
	release_wall(p)
	p.xsp = away * C.WALLJUMP_LEAP_XSP
	p.ysp = C.WALLJUMP_LEAP_YSP
	p.jumping = true
	p.rolljumping = false
	if not p.rolling:
		p.rolling = true
		p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
		p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
		p.y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	p.sound_requested.emit(C.WALLJUMP_LEAP_SOUND)


## Deja de estar pegado (cae con gravedad normal: M = 39, #713/#714). Como
## M deja de ser 1 (salto), no puede volver a pegarse (#595/#596) hasta tocar
## el suelo y saltar de nuevo. _wall_leap() vuelve a marcar el salto.
static func release_wall(p: Player) -> void:
	p.jumping = false
	p.wall_stuck = false
	p.walljump_counter = 0
	p.wall_side = 0
	p.wall_gap = 0


# --- Colgado de un Rotate Block (A30; G96 #801-#808) --------------------------

## #1398: queda colgado del brazo arm de wheel.
static func grab_hang(p: Player, wheel: RotateWheel, arm: int) -> void:
	reset_abilities(p)
	p.hang_wheel = wheel
	p.hang_arm = arm
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.pushing = false
	p.jumping = false
	p.rolling = false
	p.rolljumping = false
	p.ducking = false
	p.spindash = false
	p.spring_launched = false
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	p.ground_angle = 0
	p.width_radius = C.SONIC_WIDTH_RADIUS
	p.height_radius = C.SONIC_HEIGHT_RADIUS
	p.sound_requested.emit(C.ROTATE_GRAB_SOUND)


## Deja la barra sin tocar las velocidades.
static func release_hang(p: Player) -> void:
	p.hang_wheel = null
	p.hang_arm = -1


## #804, #807, #808: xsp sigue a la dirección pulsada (izquierda gana). #805:
## saltar suelta en bola con ysp = -6 px/tick; el movimiento empieza en el tick
## siguiente.
static func hang_step(p: Player, input: InputState) -> void:
	p.xsp = 0
	if input.right:
		p.xsp = C.ROTATE_JUMP_XSP
		p.facing_left = false
	if input.left:
		p.xsp = -C.ROTATE_JUMP_XSP
		p.facing_left = true
	if not input.jump_pressed:
		return
	release_hang(p)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.spring_launched = false
	p.ysp = C.ROTATE_JUMP_YSP
	p.sound_requested.emit(SampleNames.JUMP)
	p.jumping = true
	p.rolling = true
	p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS


# --- Chaos dash (A17; G86 #717-#722) ----------------------------------------------

## B del original: gsp en el suelo, xsp en el aire.
static func _chaos_speed(p: Player) -> int:
	return p.gsp if p.grounded else p.xsp


## true mientras dura el boost (chaos dash) y el jugador sigue activo.
## Lo usan el dibujo (estela) y los badniks (destrucción por contacto).
static func is_boosting(p: Player) -> bool:
	return p.chaos_dash_fired and not (p.dead or p.hurt or p.drowning)


## Cuenta ticks con |B| >= 5 px/frame (#717-#718; sin condición de suelo ni de
## rodar) y vuelve a 0 por debajo (#719). Al pasar de CHAOS_DASH_TICKS, una vez
## por racha (Special -7): "dash", "Peel Out Boom" y B * 6/5 con un mínimo de
## CHAOS_DASH_SPEED (PROVISIONAL, adaptación de Zuy). Cada
## CHAOS_DASH_STAR_INTERVAL_TICKS ticks con el contador > 100 pide "starl 4".
static func chaos_dash(p: Player) -> void:
	var b := _chaos_speed(p)
	if absi(b) >= C.CHAOS_DASH_MIN_SPEED:
		p.chaos_dash_counter += 1
	else:
		p.chaos_dash_counter = 0
		p.chaos_dash_fired = false
	if p.chaos_dash_counter <= C.CHAOS_DASH_TICKS:
		return
	if not p.chaos_dash_fired:
		p.chaos_dash_fired = true
		var boosted := maxi(absi(b) * C.CHAOS_DASH_MULT_NUM / C.CHAOS_DASH_MULT_DEN, C.CHAOS_DASH_SPEED)
		var boosted_b := boosted if b >= 0 else -boosted
		if p.grounded:
			p.gsp = boosted_b
			PlayerGround.traction(p)
			if p.rolling:
				p.xsp = clampi(p.xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
		else:
			p.xsp = boosted_b
		p.sound_requested.emit(C.PEELOUT_DASH_SOUND)
		p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, p.facing_left)
	if p.frame_count % C.CHAOS_DASH_STAR_INTERVAL_TICKS == 0:
		# Desfase cero: el reparto aleatorio de #723 (CHAOS_DASH_STAR_SPREAD y
		# _OFFSET) le toca al sistema de efectos, no a la simulación.
		p.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, p.facing_left)
