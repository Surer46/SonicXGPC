class_name PlayerPeelout
extends RefCounted
## Peel-out (A17; G3 #37-#48 de Final Fall, docs/eventos/final-fall-a17.txt).
## Común a todos los personajes.
##
## Funciones estáticas sobre un Player: el estado permanece en el jugador
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")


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
