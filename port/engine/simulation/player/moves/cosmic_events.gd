class_name CosmicEvents
extends RefCounted
## Los sucesos que devuelve el tick de Cosmic Engine (CosmicTick), atendidos en
## su orden: sonidos, efectos, señales y lo que el núcleo no conoce (la mirada,
## el rastro, el objeto que se pisa).

const C = preload("res://engine/physics_constants.gd")

## cosmic::estado::AvisoEstado. Los que faltan los atiende el núcleo (ganchos del
## personaje) o no salen del tick.
enum Status {
	SUENA_SKID,
	SUENA_JUMP,
	SUENA_SPIN,
	PARA_SPIN,
	SUENA_SPINDASH,
	PARA_SPINDASH,
	SUENA_SPINDASH_RELEASE,
	SUENA_DASH,
	SUENA_HURT,
	SUENA_HURT_AGUA,
	SUENA_SALPICADURA,
	SUENA_ESCUDO_APAGADO,
	SUENA_AIRE_CAMPANAS,
	SUENA_AHOGO,
	SUENA_RESPIRAR,
	SUENA_TABLA_CAIDA,
	SUENA_BARRA_AGARRE,
	EFECTO_ESCUDO_APAGADO,
	SALPICADURA_ENTRA,
	SALPICADURA_SALE,
	AVISO_AIRE,
	CUENTA_AIRE,
	AHOGADO,
	SUPER_INICIO,
	SUPER_FIN,
	SUPER_REVIERTE,
	PIERDE_ANILLOS,
	CANCELA_CARGA,
	CANCELA_PERSONAJE,
	REINICIA_PERSONAJE,
	CANCELA_HABILIDAD_ESCUDO,
	REINICIA_HABILIDADES,
	SUELTA_OBJETO,
	ATERRIZA,
	REINICIA_TABLA,
	CAMBIA_ESCUDO,
}
## cosmic::SUCESO_MOVIMIENTO: lo que se suma a los avisos de movimiento.
const MOVE_EVENT := 100
## Enteros por suceso: código, valor, x_sub, y_sub, izquierda.
const SIZE := 5


## Atiende el suceso que empieza en out[at]. spill: el nivel que recibe los
## anillos perdidos.
static func dispatch(p: Player, input: InputState, out: PackedInt64Array, at: int, spill: Level = null) -> void:
	var code := out[at]
	var left := out[at + 4] != 0
	# Quien oye un efecto o una salpicadura lee la posición: la de ese momento.
	var x := p.x_sub
	var y := p.y_sub
	p.x_sub = out[at + 2]
	p.y_sub = out[at + 3]
	if code >= MOVE_EVENT:
		_move_event(p, input, code - MOVE_EVENT, left, out)
	elif code == Status.PIERDE_ANILLOS:
		if spill != null:
			spill.spill_rings(p.pixel_x(), p.pixel_y(), out[at + 1])
	else:
		_status_event(p, code, out[at + 1], left)
	p.x_sub = x
	p.y_sub = y


static func _move_event(p: Player, input: InputState, code: int, left: bool, out: PackedInt64Array) -> void:
	match code:
		CosmicMoves.Notice.SUENA_PEELOUT:
			p.sound_requested.emit(C.PEELOUT_CHARGE_SOUND)
		CosmicMoves.Notice.PARA_PEELOUT:
			p.sound_stopped.emit(C.PEELOUT_CHARGE_SOUND)
		CosmicMoves.Notice.SUENA_PARED:
			p.sound_requested.emit(C.WALLJUMP_STICK_SOUND)
		CosmicMoves.Notice.SUENA_VUELO:
			p.sound_requested.emit(TailsFlight.SOUND_FLY)
		CosmicMoves.Notice.PARA_VUELO:
			p.sound_stopped.emit(TailsFlight.SOUND_FLY)
		CosmicMoves.Notice.SUENA_CANSADO:
			p.sound_requested.emit(TailsFlight.SOUND_TIRED)
		CosmicMoves.Notice.PARA_CANSADO:
			p.sound_stopped.emit(TailsFlight.SOUND_TIRED)
		CosmicMoves.Notice.SUENA_AGARRE:
			p.sound_requested.emit(C.CLIMB_GRAB_SOUND)
		CosmicMoves.Notice.SUENA_ESCUDO_FUEGO:
			p.sound_requested.emit(SampleNames.SHIELD_FIRE_DASH)
		CosmicMoves.Notice.SUENA_ESCUDO_RAYO:
			p.sound_requested.emit(SampleNames.SHIELD_LIGHTNING_JUMP)
		CosmicMoves.Notice.SUENA_ESCUDO_BURBUJA:
			p.sound_requested.emit(SampleNames.SHIELD_BUBBLE_BOUNCE)
		CosmicMoves.Notice.EFECTO_ESTALLIDO:
			p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, left)
		CosmicMoves.Notice.EFECTO_POLVO:
			p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), left)
		CosmicMoves.Notice.EFECTO_ESTRELLA:
			p.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, left)
		CosmicMoves.Notice.EFECTO_FUEGO:
			p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, left)
		CosmicMoves.Notice.EFECTO_RAYO:
			p.effect_requested.emit(PlayerShieldMoves.LIGHTNING_EFFECT, Vector2i.ZERO, left)
		CosmicMoves.Notice.EFECTO_BURBUJA:
			p.effect_requested.emit(PlayerShieldMoves.BUBBLE_EFFECT, Vector2i.ZERO, left)
		CosmicMoves.Notice.REINICIA_RASTRO:
			# Sin tocar horiz_scroll_delay: el núcleo ya lo dejó como queda.
			PlayerLook.fill_pos_record(p, out[CosmicSonic.TRAIL_X], out[CosmicSonic.TRAIL_X + 1])
		CosmicMoves.Notice.SUELTA_OBJETO:
			p.standing_on = null
		_:
			CosmicMoves.notice(p, input, code)


static func _status_event(p: Player, code: int, value: int, left: bool) -> void:
	match code:
		Status.SUENA_SKID:
			p.sound_requested.emit(SampleNames.SKID)
		Status.SUENA_JUMP:
			p.sound_requested.emit(SampleNames.JUMP)
		Status.SUENA_SPIN:
			p.sound_requested.emit(SampleNames.SPIN)
		Status.PARA_SPIN:
			p.sound_stopped.emit(SampleNames.SPIN)
		Status.SUENA_SPINDASH:
			p.sound_requested.emit(SampleNames.SPINDASH)
		Status.PARA_SPINDASH:
			p.sound_stopped.emit(SampleNames.SPINDASH)
		Status.SUENA_SPINDASH_RELEASE:
			p.sound_requested.emit(SampleNames.SPINDASH_RELEASE)
		Status.SUENA_DASH:
			p.sound_requested.emit(SampleNames.DASH)
		Status.SUENA_HURT:
			p.sound_requested.emit(SampleNames.HURT)
		Status.SUENA_HURT_AGUA:
			p.sound_requested.emit(SampleNames.HURT_UNDERWATER)
		Status.SUENA_SALPICADURA:
			p.sound_requested.emit(SampleNames.WATER_SPLASH)
		Status.SUENA_ESCUDO_APAGADO:
			p.sound_requested.emit(SampleNames.SHIELD_EXTINGUISH)
		Status.SUENA_AIRE_CAMPANAS:
			p.sound_requested.emit(SampleNames.AIR_BELLS)
		Status.SUENA_AHOGO:
			p.sound_requested.emit(SampleNames.DROWN)
		Status.SUENA_RESPIRAR:
			p.sound_requested.emit(PlayerWater.BREATHE_SOUND)
		Status.SUENA_BARRA_AGARRE:
			p.sound_requested.emit(C.ROTATE_GRAB_SOUND)
		Status.EFECTO_ESCUDO_APAGADO:
			p.effect_requested.emit(PlayerWater.EXTINGUISH_EFFECT, Vector2i.ZERO, left)
		Status.SALPICADURA_ENTRA:
			p.water_splash.emit(true)
		Status.SALPICADURA_SALE:
			p.water_splash.emit(false)
		Status.AVISO_AIRE:
			p.air_warning.emit()
		Status.CUENTA_AIRE:
			p.air_countdown.emit(value)
		Status.AHOGADO:
			p.drowned.emit()
		Status.SUPER_INICIO:
			p.super_form.transform_started.emit()
		Status.SUPER_FIN:
			p.super_form.transform_finished.emit()
		Status.SUPER_REVIERTE:
			p.super_form.reverted.emit()
		Status.SUELTA_OBJETO:
			p.standing_on = null
