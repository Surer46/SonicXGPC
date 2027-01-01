class_name PlayerWater
extends RefCounted
## Agua del jugador (Sonic_Water, Obj0A; A4, A252).
##
## water_level es del nivel (WaterLevel, o null si el acto no tiene agua).
## Sonic_Water corre al final del frame (Obj01_Control, tras el modo): cambia
## el bit underwater y aplica las velocidades de entrada/salida. Con
## underwater, cada rutina usa los valores de Sonic 2 bajo el agua (en S2 son
## la RAM Sonic_top_speed/acceleration/deceleration; aquí se eligen por el
## bit, por jugador). Después corre la cuenta de aire (Obj0A, subtipo $81) y,
## al ahogarse, Obj0A_PlayerHasDrowned. Señales sin sonido ni gráficos.
##
## Funciones estáticas sobre un Player: el estado (underwater, air_left,
## drowning y los temporizadores de Obj0A) permanece en el jugador (regla 6c).

const C = preload("res://engine/physics_constants.gd")

## Aviso a la presentación (Player.effect_requested): el agua apagó el escudo.
const EXTINGUISH_EFFECT := "shield_extinguished"
## Muestra de audio al tomar una burbuja de aire (F12 #2199).
const BREATHE_SOUND := "Breathe"


## Sonic_Water (al final de Obj01_Control, después del modo):
##   move.w (Water_Level_1).w,d0 / cmp.w y_pos(a0),d0 / bge.s Obj01_OutWater
## Bajo el agua solo si y_pos > Water_Level_1 (píxeles enteros). El .mfa usa
## Player.Y >= nivel; se sigue S2 (ver la entrega A4).
## Obj01_InWater: bset #6 (si ya estaba, rts), ResumeMusic (air_left = 30),
##   velocidades bajo el agua, "asr.w x_vel", "asr.w y_vel" dos veces; con
##   y_vel != 0, salpicadura. inertia (gsp) no se toca.
## Obj01_OutWater: bclr #6 (si no estaba, rts), ResumeMusic, velocidades
##   normales; salvo herido (rutina 4, todavía no existe en el port) "asl
##   y_vel"; con y_vel != 0, salpicadura y tope "cmpi.w #-$1000,y_vel / bgt /
##   move.w #-$1000,y_vel". inertia no se toca.
static func water(p: Player) -> void:
	if p.water_level == null:
		return
	if p.water_level.level_y >= p.pixel_y():
		if not p.underwater:
			return
		p.underwater = false
		p.air_left = C.AIR_START
		p.ysp <<= C.UW_EXIT_YSP_SHIFT
		if p.ysp != 0:
			if p.ysp <= -C.UW_EXIT_YSP_CAP:
				p.ysp = -C.UW_EXIT_YSP_CAP
			p.water_splash.emit(false)
			p.sound_requested.emit(SampleNames.WATER_SPLASH)
		return
	if p.underwater:
		return
	p.underwater = true
	# Zuy: el fuego y el eléctrico se apagan al entrar al agua; el normal y el de burbuja se conservan.
	if p.shield == PlayerHealth.SHIELD_FIRE or p.shield == PlayerHealth.SHIELD_LIGHTNING:
		var extinguished_shield := p.shield
		p.shield = PlayerHealth.SHIELD_NONE
		# F10 #937 y #944.
		p.sound_requested.emit(SampleNames.SHIELD_EXTINGUISH)
		# A diferencia del original, solo el escudo eléctrico destella al apagarse bajo el agua (decisión de Zuy).
		if extinguished_shield == PlayerHealth.SHIELD_LIGHTNING:
			p.effect_requested.emit(EXTINGUISH_EFFECT, Vector2i.ZERO, p.facing_left)
	p.air_left = C.AIR_START
	p.xsp >>= C.UW_ENTRY_XSP_SHIFT
	p.ysp >>= C.UW_ENTRY_YSP_SHIFT
	if p.ysp != 0:
		p.water_splash.emit(true)
		p.sound_requested.emit(SampleNames.WATER_SPLASH)


## Obj0A_Countdown (subtipo $81, un objeto por jugador; corre después del
## jugador en el mismo frame, así que el primer segundo se descuenta el frame
## de entrar):
## - obj0a_time_until_freeze != 0 -> Obj0A_PlayerHasDrowned.
## - Nada si el jugador está muerto (rutina >= 6) o fuera del agua.
## - "subq.w #1,obj0a_timer / bpl": solo cada 60 frames (recarga #59).
## - air_left 25, 20, 15: aviso (sonido solo del jugador 1 en S2).
## - air_left > 12: solo ReduceAir. air_left 12: música de ahogo (Fase 3).
## - air_left <= 12: "subq.b #1,seconds_between_numbers_timer / bpl"; al
##   pasar de 0 se recarga con 1 y toca número (cada 2 segundos).
## - ReduceAir: "subq.b #1,air_left / bcc": con préstamo (0 -> $FF) se ahoga.
##   El número es air_left >> 1, ya descontado, si air_left < 12.
static func air_countdown(p: Player) -> void:
	if p.breathing_ticks > 0:
		if p.dead or p.hurt or p.drowning or p.frozen or not p.underwater:
			p.breathing_ticks = 0
		else:
			p.breathing_ticks -= 1
	if p._drown_timer != 0:
		_drowned_motion(p)
		return
	if p.dead or not p.underwater:
		return
	if p.shield == PlayerHealth.SHIELD_AQUA:
		p.air_left = C.AIR_START
		p._air_timer = C.AIR_SECOND_RELOAD
		p._air_number_timer = 0
		return
	p._air_timer -= 1
	if p._air_timer >= 0:
		return
	p._air_timer = C.AIR_SECOND_RELOAD
	var a := p.air_left
	var number := false
	if a == C.AIR_WARNING_1 or a == C.AIR_WARNING_2 or a == C.AIR_WARNING_3:
		p.air_warning.emit()
		p.sound_requested.emit(SampleNames.AIR_BELLS)
	elif a <= C.AIR_COUNTDOWN_START:
		p._air_number_timer -= 1
		if p._air_number_timer < 0:
			p._air_number_timer = C.AIR_NUMBER_INTERVAL
			number = true
	p.air_left = a - 1
	if p.air_left < 0:
		drown(p)
		return
	if number and p.air_left < C.AIR_COUNTDOWN_START:
		p.air_countdown.emit(p.air_left >> 1)


## Rama del ahogo de Obj0A_Countdown: obj_control = $81 (sin input ni modos),
## obj0a_time_until_freeze = 120, ResumeMusic (air_left = 30),
## Sonic_ResetOnFloor_Part2 (limpia pushing, rolljump y jumping; NO cambia
## radios ni rolling), bset in_air, y_vel = x_vel = inertia = 0. El jugador 1
## además pone Deform_lock (el agua deja de moverse: WaterLevel.update).
static func drown(p: Player) -> void:
	p.drowning = true
	p.cancel_shield_move()
	p._drown_timer = C.DROWN_FREEZE_FRAMES
	p.air_left = C.AIR_START
	p.pushing = false
	p.rolljumping = false
	p.jumping = false
	p.grounded = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.drowned.emit()
	p.sound_requested.emit(SampleNames.DROWN)


## Obj0A_PlayerHasDrowned (frames siguientes): "subq.w #1,time_until_freeze";
## al llegar a 0, rutina 6 (muerto). Si no, ObjectMove sobre el jugador (sin
## colisión) y "addi.w #$10,y_vel".
static func _drowned_motion(p: Player) -> void:
	p._drown_timer -= 1
	if p._drown_timer == 0:
		p.dead = true
		return
	p.x_sub += p.xsp
	p.y_sub += p.ysp
	p.ysp += C.DROWN_GRAVITY


## Si el jugador puede tomar aire de una burbuja grande (F12 #2199).
static func can_breathe(p: Player) -> bool:
	var crossed := CosmicQuick.can_breathe(p)
	if crossed != CosmicQuick.NONE:
		return crossed != 0
	return not p.dead and not p.drowning and not p.hurt and not p.frozen \
			and p.shield != PlayerHealth.SHIELD_AQUA


## Toma aire de una burbuja grande (F12 #2199, #1106).
static func breathe(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.RESPIRA) != CosmicOrders.NONE:
		return
	p.air_left = C.AIR_START
	p._air_timer = C.AIR_SECOND_RELOAD
	p._air_number_timer = 0
	p.breathing_ticks = C.BREATHE_POSE_TICKS
	p.character.cancel()
	p.cancel_shield_move()
	p.rolling = false
	p.jumping = false
	p.rolljumping = false
	p.spindash = false
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.set_stand_radii()
	p.xsp = (p.xsp * C.BREATHE_XSP_NUM) / C.BREATHE_XSP_DEN
	p.ysp = C.BREATHE_YSP
	p.sound_requested.emit(BREATHE_SOUND)
