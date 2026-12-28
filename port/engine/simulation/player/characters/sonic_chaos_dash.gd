class_name SonicChaosDash
extends RefCounted
## Chaos dash de Sonic (A17; G86 #717-#722). El original lo exige con
## GlobalVal(1:B) == 0 (#717 y #718): solo lo tiene Sonic.
##
## Estado de una instancia por SonicMoves (regla 6c).

const C = preload("res://engine/physics_constants.gd")

## Contador "chaos dash" y bandera de "una vez por racha" (Special -7).
var counter := 0
var fired := false


## B del original: gsp en el suelo, xsp en el aire.
static func _chaos_speed(p: Player) -> int:
	return p.gsp if p.grounded else p.xsp


## true mientras dura el boost (chaos dash) y el jugador sigue activo.
## Lo usan el dibujo (estela) y los badniks (destrucción por contacto).
func is_boosting(p: Player) -> bool:
	return fired and not (p.dead or p.hurt or p.drowning)


## Cuenta ticks con |B| >= 5 px/frame (#717-#718; sin condición de suelo ni de
## rodar) y vuelve a 0 por debajo (#719). Al pasar de CHAOS_DASH_TICKS, una vez
## por racha (Special -7): "dash", "Peel Out Boom" y B * 6/5 con un mínimo de
## CHAOS_DASH_SPEED (PROVISIONAL, adaptación de Zuy). Cada
## CHAOS_DASH_STAR_INTERVAL_TICKS ticks con el contador > 100 pide "starl 4".
func step(p: Player) -> void:
	# Peak Panic 2, evento #928: SnowValues A == 0 mientras va en la tabla.
	if p.board.riding:
		reset()
		return
	var b := _chaos_speed(p)
	if absi(b) >= C.CHAOS_DASH_MIN_SPEED:
		counter += 1
	else:
		reset()
	if counter <= C.CHAOS_DASH_TICKS:
		return
	if not fired:
		fired = true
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


func reset() -> void:
	counter = 0
	fired = false
