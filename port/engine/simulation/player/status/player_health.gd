class_name PlayerHealth
extends RefCounted
## Daño, muerte, vidas y timers de estado del jugador (A7).
##
## Sonic 2: HurtCharacter, KillCharacter, Obj01_Hurt (rutina 4), Obj01_Dead
## (rutina 6, CheckGameOver), Obj01_Gone (rutina 8) y Obj01_Display
## (invulnerable_time, invincibility_time, speedshoes_time). Funciones
## estáticas sobre un Player: el estado vive en el jugador, aquí solo la lógica.
##
## Diferencias con S2 (ver entrega A7):
## - Cada jugador tiene sus anillos, vidas, escudo y timers (como el modo 2P de
##   S2). En S2 1P, Tails herido no suelta anillos ni rompe monitores.
## - Al terminar la cuenta de Obj01_Gone S2 reinicia el nivel; aquí solo el
##   jugador reaparece en el inicio (respawn), el resto del nivel sigue.
## - Los escudos de fuego, rayo y agua (no existen en S2) protegen de un golpe
##   como el normal; sus habilidades están en player_shield_moves.gd.
## - El tipo de golpe (pinchos o no) solo cambia el sonido en S2: no se guarda.

const C = preload("res://engine/physics_constants.gd")

const SHIELD_NONE := 0
const SHIELD_NORMAL := 1
const SHIELD_FIRE := 2
const SHIELD_LIGHTNING := 3
const SHIELD_AQUA := 4


## Touch_ChkHurt / Touch_ChkHurt2: el golpe no cuenta con invencibilidad, en
## forma Super, invulnerable_time != 0 o rutina >= 4 (herido, muerto o fuera).
## Tampoco con el nivel en presentación (A513).
static func can_be_hurt(p: Player) -> bool:
	var crossed := CosmicQuick.can_be_hurt(p)
	if crossed != CosmicQuick.NONE:
		return crossed != 0
	return not (p.hurt or p.dead or p.invincible or p.super_form.active \
			or p.invulnerable_time != 0 or _presenting(p))


static func _presenting(p: Player) -> bool:
	var level := p.get_parent() as Level
	return level != null and level.presenting


## HurtCharacter. src_x = x del objeto que hace daño (a2). level (puede ser
## null en pruebas sin nivel) recibe los anillos perdidos (Obj37). Con escudo
## se pierde el escudo y no los anillos; sin anillos ni escudo, KillCharacter.
static func hurt(p: Player, src_x: int, level: Level) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.HIERE, src_x, 0, level) != CosmicOrders.NONE:
		return
	if p.dead or p.hurt or p.super_form.active or _presenting(p):
		return
	if p.frozen:
		PlayerFreeze.knock_back(p)
		return
	if p.shield != SHIELD_NONE:
		p.shield = SHIELD_NONE
	elif p.rings == 0:
		kill(p)
		return
	else:
		# Obj37 copia x_pos/y_pos del jugador antes de Sonic_ResetOnFloor_Part2.
		var count := mini(p.rings, C.LOST_RINGS_MAX)
		p.rings = 0
		if level != null:
			level.spill_rings(p.pixel_x(), p.pixel_y(), count)
	p.hurt = true
	_reset_in_air(p)
	if p.underwater:
		p.ysp = C.UW_HURT_Y_VEL
		p.xsp = -C.UW_HURT_X_VEL
	else:
		p.ysp = C.HURT_Y_VEL
		p.xsp = -C.HURT_X_VEL
	# Hurt_Reverse: "cmp.w x_pos(a2),d0 / blo" (a la izquierda: sin negar).
	if p.pixel_x() >= src_x:
		p.xsp = -p.xsp
	p.gsp = 0
	p.invulnerable_time = C.INVULNERABLE_TIME


## Touch_ChkHurt2 (pinchos, Obj36): si el golpe cuenta, deshace el último
## paso vertical ("y_pos -= y_vel << 8") y llama a HurtCharacter. Devuelve
## true si hubo golpe.
static func touch_chk_hurt2(p: Player, src_x: int, level: Level) -> bool:
	var crossed := CosmicOrders.run(p, CosmicOrders.Kind.TOCA_HIERE2, src_x, 0, level)
	if crossed != CosmicOrders.NONE:
		return crossed != 0
	if not can_be_hurt(p):
		return false
	p.y_sub -= p.ysp
	hurt(p, src_x, level)
	return true


## Touch_ChkHurt (monitor de Eggman): como touch_chk_hurt2 sin deshacer el
## paso vertical. Sin verificar contra s2.asm (ver entrega A7).
static func touch_chk_hurt(p: Player, src_x: int, level: Level) -> bool:
	# Los objetos preguntan en cada contacto: sin golpe posible, no se cruza.
	if not can_be_hurt(p):
		return false
	var crossed := CosmicOrders.run(p, CosmicOrders.Kind.TOCA_HIERE, src_x, 0, level)
	if crossed != CosmicOrders.NONE:
		return crossed != 0
	hurt(p, src_x, level)
	return true


## KillCharacter: limpia status_secondary (escudo, invencible, zapatillas),
## rutina 6, Sonic_ResetOnFloor_Part2, en el aire, y_vel = -$700, x_vel = 0,
## inertia = 0. El resto del modo del jugador sigue corriendo ese frame.
static func kill(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.MATA) != CosmicOrders.NONE:
		return
	if p.dead or _presenting(p):
		return
	p.shield = SHIELD_NONE
	p.invincible = false
	p.speed_shoes = false
	p.feather = false
	p.hurt = false
	p.dead = true
	p.super_form.revert()
	_reset_in_air(p)
	p.ysp = C.DEATH_Y_VEL
	p.xsp = 0
	p.gsp = 0


## Rutinas 4, 6 y 8 (Player.step las llama en lugar de los modos).
static func step_routine(p: Player) -> void:
	if p.gone:
		step_gone(p)
	elif p.dead:
		_dead_step(p)
	else:
		_hurt_step(p)


## Obj01_Display: invulnerable_time baja 1 por frame; al acabar
## invincibility_time o speedshoes_time se quitan la invencibilidad o las
## zapatillas. Solo en la rutina 2 (herido no descuenta).
static func display_timers(p: Player) -> void:
	if p.invulnerable_time > 0:
		p.invulnerable_time -= 1
	if p.invincible and p.invincibility_time > 0:
		p.invincibility_time -= 1
		if p.invincibility_time == 0:
			p.invincible = false
	if p.speed_shoes and p.speedshoes_time > 0:
		p.speedshoes_time -= 1
		if p.speedshoes_time == 0:
			p.speed_shoes = false
	if p.feather and p.feather_time > 0:
		p.feather_time -= 1
		if p.feather_time == 0:
			p.feather = false


## Obj2E (invencibilidad): invencible 20 s.
static func give_invincibility(p: Player) -> void:
	p.invincible = true
	p.invincibility_time = C.INVINCIBILITY_TIME


## Obj2E (zapatillas): 20 s con SHOES_* (ver Player._top_speed).
static func give_speed_shoes(p: Player) -> void:
	p.speed_shoes = true
	p.speedshoes_time = C.SPEEDSHOES_TIME


## Monitor Feather (frame 9, G233 #2280-#2284): gravedad reducida durante
## FEATHER_TIME (lo que dura su música, 22 s).
static func give_feather(p: Player) -> void:
	p.feather = true
	p.feather_time = C.FEATHER_TIME


## Reaparece en (x, y) tras Obj01_Gone, como un jugador recién creado: sin
## anillos, escudo, timers ni velocidad. Conserva las vidas.
static func respawn(p: Player, x: int, y: int) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.REAPARECE, x, y) != CosmicOrders.NONE:
		# Lo que no es cálculo: la marca de Time Over, el dibujo y la cámara.
		p.time_over = false
		p.float_spin = false
		p.held_still = false
		p.board.pose = PlayerBoard.POSE_NONE
		p.reset_pos_record()
		p.sync_position()
		return
	p.dead = false
	p.gone = false
	p.hurt = false
	p.drowning = false
	p.fell_out = false
	p.time_over = false
	p.restart_countdown = 0
	p.rings = 0
	p.shield = SHIELD_NONE
	p.invulnerable_time = 0
	p.invincible = false
	p.invincibility_time = 0
	p.speed_shoes = false
	p.speedshoes_time = 0
	p.feather = false
	p.feather_time = 0
	p.underwater = false
	p.air_left = C.AIR_START
	p.on_object = false
	p.standing_on = null
	if p.rolling:
		p.rolling = false
		p.set_stand_radii()
	p.grounded = true
	p.jumping = false
	p.rolljumping = false
	p.pushing = false
	p.ducking = false
	p.spindash = false
	p.spindash_counter = 0
	p.reset_abilities()
	p.move_lock = 0
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.set_pixel_position(x, y)


## HurtCharacter / KillCharacter: Sonic_ResetOnFloor_Part2 y "bset #1,status".
static func _reset_in_air(p: Player) -> void:
	p.reset_on_floor()
	p.grounded = false


## Obj01_Hurt: ObjectMove, gravedad de herido, Obj01_HurtStop (fuera por
## abajo -> KillCharacter; si no, Sonic_DoLevelCollision y al tocar suelo
## vuelve a la rutina 2 con invulnerable_time = $78), Sonic_LevelBound y
## Sonic_RecordPos. Sin Sonic_Water ni TouchResponse.
static func _hurt_step(p: Player) -> void:
	p.x_sub += p.xsp
	p.y_sub += p.ysp
	p.ysp += C.UW_HURT_GRAVITY if p.underwater else C.HURT_GRAVITY
	if p.below_bottom(C.LEVEL_BOUND_BOTTOM_MARGIN):
		kill(p)
	else:
		PlayerAir.do_level_collision(p)
		if p.grounded:
			p.xsp = 0
			p.ysp = 0
			p.gsp = 0
			p.hurt = false
			# El retroceso del hielo no da invulnerabilidad al aterrizar.
			p.invulnerable_time = 0 if p.ice_knocked else C.INVULNERABLE_TIME
			p.ice_knocked = false
			p.spindash = false
	p.level_bound()
	PlayerLook.record_pos(p)


## CheckGameOver: marca gone, resta una vida y arranca restart_countdown (o
## game_over con cuenta 0 si las vidas llegan a 0). Compartido entre Player y
## FlightPlayer.
static func consume_life(p: Object) -> void:
	p.gone = true
	p.restart_countdown = C.RESTART_COUNTDOWN
	p.lives -= 1
	if p.lives <= 0:
		p.lives = 0
		p.game_over = true
		p.restart_countdown = 0


## Obj01_Dead: CheckGameOver (rutina 8, restart_countdown 60, vidas - 1; sin vidas,
## game over con cuenta 0) al salir por debajo de la vista (A275, S3 sub_123C2:
## Camera_Y_pos + $100) o del nivel, lo que quede más arriba; y ObjectMoveAndFall
## (mueve con la velocidad vieja y suma $38).
static func _dead_step(p: Player) -> void:
	if p.below_bottom(C.DEATH_GONE_MARGIN) or p.below_view(C.DEATH_GONE_MARGIN):
		consume_life(p)
	p.x_sub += p.xsp
	p.y_sub += p.ysp
	p.ysp += C.DEATH_GRAVITY
	PlayerLook.record_pos(p)


## Obj01_Gone: "subq.w #1,restart_countdown"; al llegar a 0 S2 reinicia el
## nivel. Aquí queda en 0 y el nivel llama a respawn / reinicio (needs_respawn).
static func step_gone(p: Object) -> void:
	if p.restart_countdown > 0:
		p.restart_countdown -= 1


## Cuenta de Obj01_Gone terminada y con vidas: el nivel lo hace reaparecer o reinicia.
static func needs_respawn(p: Object) -> bool:
	return p.gone and not p.game_over and p.restart_countdown == 0
