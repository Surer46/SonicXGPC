class_name CosmicSonic
extends RefCounted
## El tick de Sonic en Cosmic Engine: todo lo que hace Player.step() después de
## leer la entrada, en un solo cruce (cosmic/nucleo/personajes/paso.h). El estado
## sigue en Player y en SonicMoves: va y vuelve en cada tick. Aquí quedan lo que
## el núcleo no conoce (objetos, rampas), las señales y lo que solo es dibujo.
##
## Siguen por el GDScript los ticks colgado o en una rampa, los mapas con
## cambiadores de capa propios y los otros personajes.

const C = preload("res://engine/physics_constants.gd")
const PLAYER_CLASS := &"CosmicPlayer"

## Orden de enum CampoJugador (cosmic/godot/registro_jugador.h). Desde
## PRESENTANDO solo se leen.
enum Field {
	PEEL_ACTIVO = 0,
	PEEL_CONTADOR,
	CHAOS_CONTADOR,
	CHAOS_DISPARADO,
	PARED_PEGADO,
	PARED_CONTADOR,
	PARED_LADO,
	PARED_HUECO,
	ESCUDO_MOVIMIENTO,
	ESCUDO_USADO,
	ESCUDO_REBOTE,
	RASTRO_X,
	RASTRO_Y,
	HERIDO,
	MUERTO,
	FUERA,
	SIN_VIDAS,
	VIDAS,
	CUENTA_REINICIO,
	ANILLOS,
	ESCUDO,
	INVULNERABLE,
	INVENCIBLE,
	TIEMPO_INVENCIBLE,
	ZAPATILLAS_PUESTAS,
	TIEMPO_ZAPATILLAS,
	PLUMA_PUESTA,
	TIEMPO_PLUMA,
	SUPER,
	SUPER_TRANSFORMA,
	SUPER_ANILLO,
	BAJO_EL_AGUA,
	AHOGANDOSE,
	AIRE,
	RELOJ_AIRE,
	RELOJ_NUMERO,
	RELOJ_AHOGO,
	CONGELADO,
	HIELO_RETROCEDE,
	SESGO_CAMARA,
	RETRASO_MIRAR,
	MIRAR_MUEVE,
	GIRA_BARRA,
	ARRASTRADO,
	RESPIRANDO,
	PARPADEO,
	DESDE_X,
	DESDE_Y,
	PRESENTANDO,
	BORDE_VISTA,
	SUPER_PERMITIDO,
	CONTROL_QUITADO,
	TICKS_TRANSFORMA,
	BOTON_SUPER,
	HAY_AGUA,
	NIVEL_AGUA,
	HAY_OBJETO,
	OBJETO_X,
	OBJETO_ANCHO,
	BORDE_IZQUIERDO_CAMARA,
	BORDE_DERECHO_CAMARA,
	CAMARA_ARRIBA,
	TICK,
	TOTAL,
}
## cosmic::Entrar.
enum Enter { INICIO, SIN_RAMPA, EN_RAMPA }
## cosmic::Salir.
enum Leave { FIN = 1, RAMPA = 3, RUTINA = 5 }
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
}
## cosmic::SUCESO_MOVIMIENTO: lo que se suma a los avisos de movimiento.
const MOVE_EVENT := 100
## Donde empieza el bloque del jugador en la vuelta: detrás de los 16 avisos y de
## los 9 campos del tramo.
const BLOCK: int = CosmicBody.Field.AVISOS + 16 + 9
## Detrás del bloque: registra, x, y y cuántos sucesos.
const RECORD: int = BLOCK + Field.TOTAL
const EVENTS: int = RECORD + 4
const EVENT_SIZE := 5


## Avanza el tick desde que Player.step() ya tiene la entrada. false, sin tocar
## nada: sigue el GDScript.
static func step(p: Player, input: InputState) -> bool:
	if p.character.get_script() != SonicMoves or p.ramp != null or p.is_hanging() or p.collision_map == null:
		return false
	if p.use_map_switchers and p.collision_map.switcher_count() > 0:
		return false
	var terrain := p.collision_map.native_terrain()
	if terrain == null or not ClassDB.class_exists(PLAYER_CLASS):
		return false
	var who := p.character as SonicMoves
	if who.native_tick == null:
		who.native_tick = ClassDB.instantiate(PLAYER_CLASS)
	var state := _pack(p, who, input)
	var out := PackedInt64Array()
	var enter := Enter.INICIO
	while true:
		out = who.native_tick.paso_sonic(terrain, CosmicBody.pack_moves(p), state, CosmicMoves.bits(input),
				CosmicMoves.settings(p), enter, out)
		_apply(p, who, input, out)
		if out[CosmicBody.Field.CORTE] != Leave.RAMPA:
			break
		enter = Enter.EN_RAMPA if PlayerRamps.try_ramp(p) else Enter.SIN_RAMPA
		state = _pack(p, who, input)
		state[Field.DESDE_X] = out[BLOCK + Field.DESDE_X]
		state[Field.DESDE_Y] = out[BLOCK + Field.DESDE_Y]
	# Solo dibujo.
	if out[CosmicBody.Field.CORTE] != Leave.RUTINA:
		p.board.update_pose(p)
	p._drop_float_spin()
	p.sync_position()
	p.frame_count += 1
	return true


static func _pack(p: Player, who: SonicMoves, input: InputState) -> PackedInt64Array:
	var b := PackedInt64Array()
	b.resize(Field.TOTAL)
	b[Field.PEEL_ACTIVO] = int(who.peelout.active)
	b[Field.PEEL_CONTADOR] = who.peelout.counter
	b[Field.CHAOS_CONTADOR] = who.chaos_dash.counter
	b[Field.CHAOS_DISPARADO] = int(who.chaos_dash.fired)
	b[Field.PARED_PEGADO] = int(who.wall_jump.stuck)
	b[Field.PARED_CONTADOR] = who.wall_jump.counter
	b[Field.PARED_LADO] = who.wall_jump.side
	b[Field.PARED_HUECO] = who.wall_jump.gap
	b[Field.ESCUDO_MOVIMIENTO] = who.shield_moves.move
	b[Field.ESCUDO_USADO] = int(who.shield_moves.used)
	b[Field.ESCUDO_REBOTE] = int(who.shield_moves.bounce_pending)
	b[Field.HERIDO] = int(p.hurt)
	b[Field.MUERTO] = int(p.dead)
	b[Field.FUERA] = int(p.gone)
	b[Field.SIN_VIDAS] = int(p.game_over)
	b[Field.VIDAS] = p.lives
	b[Field.CUENTA_REINICIO] = p.restart_countdown
	b[Field.ANILLOS] = p.rings
	b[Field.ESCUDO] = p.shield
	b[Field.INVULNERABLE] = p.invulnerable_time
	b[Field.INVENCIBLE] = int(p.invincible)
	b[Field.TIEMPO_INVENCIBLE] = p.invincibility_time
	b[Field.ZAPATILLAS_PUESTAS] = int(p.speed_shoes)
	b[Field.TIEMPO_ZAPATILLAS] = p.speedshoes_time
	b[Field.PLUMA_PUESTA] = int(p.feather)
	b[Field.TIEMPO_PLUMA] = p.feather_time
	b[Field.SUPER] = int(p.super_form.active)
	b[Field.SUPER_TRANSFORMA] = p.super_form.transform_ticks
	b[Field.SUPER_ANILLO] = p.super_form.ring_ticks
	b[Field.BAJO_EL_AGUA] = int(p.underwater)
	b[Field.AHOGANDOSE] = int(p.drowning)
	b[Field.AIRE] = p.air_left
	b[Field.RELOJ_AIRE] = p._air_timer
	b[Field.RELOJ_NUMERO] = p._air_number_timer
	b[Field.RELOJ_AHOGO] = p._drown_timer
	b[Field.CONGELADO] = int(p.frozen)
	b[Field.HIELO_RETROCEDE] = int(p.ice_knocked)
	b[Field.SESGO_CAMARA] = p.camera_bias_offset
	b[Field.RETRASO_MIRAR] = p.look_delay_counter
	b[Field.MIRAR_MUEVE] = int(p.look_moves_camera)
	b[Field.GIRA_BARRA] = int(p.bar_spin)
	b[Field.ARRASTRADO] = int(p.sliding)
	b[Field.RESPIRANDO] = p.breathing_ticks
	b[Field.PARPADEO] = p.blink_time
	var level := p.get_parent() as Level
	b[Field.PRESENTANDO] = int(level != null and level.presenting)
	b[Field.BORDE_VISTA] = p.death_view_bottom
	b[Field.SUPER_PERMITIDO] = int(p.super_allowed)
	b[Field.CONTROL_QUITADO] = int(p.control_locked)
	b[Field.TICKS_TRANSFORMA] = who.super_transform_ticks
	b[Field.BOTON_SUPER] = int(input.super_pressed)
	if p.water_level != null:
		b[Field.HAY_AGUA] = 1
		b[Field.NIVEL_AGUA] = p.water_level.level_y
	var obj := p.standing_on as LevelObject
	if obj != null:
		b[Field.HAY_OBJETO] = 1
		b[Field.OBJETO_X] = obj.x
		b[Field.OBJETO_ANCHO] = obj.width_pixels
	# El borde de cámara solo se consulta si este tick puede pegarse a una pared.
	if input.jump_pressed and not who.wall_jump.stuck and p.wall_edge_query.is_valid():
		b[Field.BORDE_IZQUIERDO_CAMARA] = int(bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, -1))))
		b[Field.BORDE_DERECHO_CAMARA] = int(bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, 1))))
	b[Field.CAMARA_ARRIBA] = p.camera_top
	b[Field.TICK] = p.frame_count
	return b


## Copia la vuelta, luego emite los sucesos en orden y apunta el registro.
static func _apply(p: Player, who: SonicMoves, input: InputState, out: PackedInt64Array) -> void:
	CosmicBody.write_moves(p, out)
	p.on_object = out[CosmicBody.Field.ON_OBJECT] != 0
	_write(p, who, out)
	var count := out[RECORD + 3]
	for i in count:
		_event(p, input, out, EVENTS + i * EVENT_SIZE)
	if out[RECORD] != 0:
		PlayerLook.record_at(p, out[RECORD + 1], out[RECORD + 2])


static func _write(p: Player, who: SonicMoves, out: PackedInt64Array) -> void:
	var at := BLOCK
	who.peelout.active = out[at + Field.PEEL_ACTIVO] != 0
	who.peelout.counter = out[at + Field.PEEL_CONTADOR]
	who.chaos_dash.counter = out[at + Field.CHAOS_CONTADOR]
	who.chaos_dash.fired = out[at + Field.CHAOS_DISPARADO] != 0
	who.wall_jump.stuck = out[at + Field.PARED_PEGADO] != 0
	who.wall_jump.counter = out[at + Field.PARED_CONTADOR]
	who.wall_jump.side = out[at + Field.PARED_LADO]
	who.wall_jump.gap = out[at + Field.PARED_HUECO]
	who.shield_moves.move = out[at + Field.ESCUDO_MOVIMIENTO] as PlayerShieldMoves.Move
	who.shield_moves.used = out[at + Field.ESCUDO_USADO] != 0
	who.shield_moves.bounce_pending = out[at + Field.ESCUDO_REBOTE] != 0
	p.mirroring_state = true
	p.drowning = out[at + Field.AHOGANDOSE] != 0
	p.hurt = out[at + Field.HERIDO] != 0
	p.dead = out[at + Field.MUERTO] != 0
	p.shield = out[at + Field.ESCUDO]
	p.mirroring_state = false
	p.gone = out[at + Field.FUERA] != 0
	p.game_over = out[at + Field.SIN_VIDAS] != 0
	p.lives = out[at + Field.VIDAS]
	p.restart_countdown = out[at + Field.CUENTA_REINICIO]
	p.rings = out[at + Field.ANILLOS]
	p.invulnerable_time = out[at + Field.INVULNERABLE]
	p.invincible = out[at + Field.INVENCIBLE] != 0
	p.invincibility_time = out[at + Field.TIEMPO_INVENCIBLE]
	p.speed_shoes = out[at + Field.ZAPATILLAS_PUESTAS] != 0
	p.speedshoes_time = out[at + Field.TIEMPO_ZAPATILLAS]
	p.feather = out[at + Field.PLUMA_PUESTA] != 0
	p.feather_time = out[at + Field.TIEMPO_PLUMA]
	p.super_form.active = out[at + Field.SUPER] != 0
	p.super_form.transform_ticks = out[at + Field.SUPER_TRANSFORMA]
	p.super_form.ring_ticks = out[at + Field.SUPER_ANILLO]
	p.underwater = out[at + Field.BAJO_EL_AGUA] != 0
	p.air_left = out[at + Field.AIRE]
	p._air_timer = out[at + Field.RELOJ_AIRE]
	p._air_number_timer = out[at + Field.RELOJ_NUMERO]
	p._drown_timer = out[at + Field.RELOJ_AHOGO]
	p.frozen = out[at + Field.CONGELADO] != 0
	p.ice_knocked = out[at + Field.HIELO_RETROCEDE] != 0
	p.camera_bias_offset = out[at + Field.SESGO_CAMARA]
	p.look_delay_counter = out[at + Field.RETRASO_MIRAR]
	p.bar_spin = out[at + Field.GIRA_BARRA] != 0
	p.sliding = out[at + Field.ARRASTRADO] != 0
	p.breathing_ticks = out[at + Field.RESPIRANDO]
	p.blink_time = out[at + Field.PARPADEO]


static func _event(p: Player, input: InputState, out: PackedInt64Array, at: int) -> void:
	var code := out[at]
	var left := out[at + 4] != 0
	# Quien oye un efecto o una salpicadura lee la posición: la de ese momento.
	var x := p.x_sub
	var y := p.y_sub
	p.x_sub = out[at + 2]
	p.y_sub = out[at + 3]
	if code >= MOVE_EVENT:
		_move_event(p, input, code - MOVE_EVENT, left, out)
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
			PlayerLook.fill_pos_record(p, out[BLOCK + Field.RASTRO_X], out[BLOCK + Field.RASTRO_Y])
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
