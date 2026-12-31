class_name CosmicSonic
extends RefCounted
## Tick de movimiento de Sonic en Cosmic Engine (cosmic/godot/registro_jugador.h):
## suelo, rodar o aire con sus habilidades, keep_center_out y los rebotes y
## velocidades de después, en un solo cruce. El estado de las habilidades sigue
## en SonicMoves: va y vuelve en cada tick.

const C = preload("res://engine/physics_constants.gd")
const PLAYER_CLASS := &"CosmicPlayer"

## Orden de enum CampoSonic (registro_jugador.h). De DATO_MUERTO en adelante solo
## se leen.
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
	DATO_MUERTO,
	DATO_HERIDO,
	DATO_INVENCIBLE,
	DATO_BORDE_IZQUIERDO,
	DATO_BORDE_DERECHO,
	DATO_ESCUDO,
	DATO_CAMARA_ARRIBA,
	DATO_TICK,
	TOTAL,
}
## cosmic::Modo.
enum Mode { SUELO, RODAR, AIRE }
## Donde empieza el bloque de Sonic en la vuelta: detrás de los 16 avisos y de
## los 9 campos del tramo.
const BLOCK: int = CosmicBody.Field.AVISOS + 16 + 9
## AVISO_IZQUIERDA en registro_jugador.h.
const NOTICE_LEFT := 256

static var _buf: PackedInt64Array = _make_buf()


## Mueve a Sonic desde el punto en que Player.step() elegía el movimiento, con
## (from_x, from_y) de keep_center_out. false, sin tocar nada: sigue el GDScript
## (sin librería, otro personaje o en una rampa).
static func step(p: Player, input: InputState, from_x: int, from_y: int) -> bool:
	var who := p.character as SonicMoves
	if who == null or p.ramp != null or input != p.last_input or p.collision_map == null:
		return false
	var terrain := p.collision_map.native_terrain()
	if terrain == null or not ClassDB.class_exists(PLAYER_CLASS):
		return false
	if who.native_tick == null:
		who.native_tick = ClassDB.instantiate(PLAYER_CLASS)
	var mode := Mode.AIRE if not p.grounded else (Mode.RODAR if p.rolling else Mode.SUELO)
	var out := PackedInt64Array()
	while true:
		out = who.native_tick.paso_sonic(terrain, CosmicBody.pack_moves(p), _pack(p, who, input, mode),
				CosmicMoves.bits(input), CosmicMoves.settings(p), mode, from_x, from_y, out)
		_apply(p, who, input, out)
		match out[CosmicBody.Field.CORTE]:
			CosmicMoves.Cut.MATAR:
				PlayerHealth.kill(p)
			CosmicMoves.Cut.RAMPA:
				if PlayerRamps.try_ramp(p):
					who.rebound_after_move(p)
					who.speed_after_move(p)
					return true
			_:
				return true
	return true


static func _make_buf() -> PackedInt64Array:
	var b := PackedInt64Array()
	b.resize(Field.TOTAL)
	return b


static func _pack(p: Player, who: SonicMoves, input: InputState, mode: Mode) -> PackedInt64Array:
	var b := _buf
	b[Field.PEEL_ACTIVO] = 1 if who.peelout.active else 0
	b[Field.PEEL_CONTADOR] = who.peelout.counter
	b[Field.CHAOS_CONTADOR] = who.chaos_dash.counter
	b[Field.CHAOS_DISPARADO] = 1 if who.chaos_dash.fired else 0
	b[Field.PARED_PEGADO] = 1 if who.wall_jump.stuck else 0
	b[Field.PARED_CONTADOR] = who.wall_jump.counter
	b[Field.PARED_LADO] = who.wall_jump.side
	b[Field.PARED_HUECO] = who.wall_jump.gap
	b[Field.ESCUDO_MOVIMIENTO] = who.shield_moves.move
	b[Field.ESCUDO_USADO] = 1 if who.shield_moves.used else 0
	b[Field.ESCUDO_REBOTE] = 1 if who.shield_moves.bounce_pending else 0
	b[Field.RASTRO_X] = 0
	b[Field.RASTRO_Y] = 0
	b[Field.DATO_MUERTO] = 1 if p.dead else 0
	b[Field.DATO_HERIDO] = 1 if p.hurt else 0
	b[Field.DATO_INVENCIBLE] = 1 if p.invincible else 0
	# El borde de cámara solo se consulta si este tick puede pegarse a una pared.
	var may_stick := mode == Mode.AIRE and p.jumping and input.jump_pressed and not who.wall_jump.stuck \
			and p.wall_edge_query.is_valid()
	b[Field.DATO_BORDE_IZQUIERDO] = 1 if may_stick and bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, -1))) else 0
	b[Field.DATO_BORDE_DERECHO] = 1 if may_stick and bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, 1))) else 0
	b[Field.DATO_ESCUDO] = p.shield
	b[Field.DATO_CAMARA_ARRIBA] = p.camera_top
	b[Field.DATO_TICK] = p.frame_count
	return b


## Copia la vuelta y luego ejecuta los avisos en orden, con el estado ya puesto.
static func _apply(p: Player, who: SonicMoves, input: InputState, out: PackedInt64Array) -> void:
	CosmicBody.write_moves(p, out)
	p.on_object = out[CosmicBody.Field.ON_OBJECT] != 0
	who.peelout.active = out[BLOCK + Field.PEEL_ACTIVO] != 0
	who.peelout.counter = out[BLOCK + Field.PEEL_CONTADOR]
	who.chaos_dash.counter = out[BLOCK + Field.CHAOS_CONTADOR]
	who.chaos_dash.fired = out[BLOCK + Field.CHAOS_DISPARADO] != 0
	who.wall_jump.stuck = out[BLOCK + Field.PARED_PEGADO] != 0
	who.wall_jump.counter = out[BLOCK + Field.PARED_CONTADOR]
	who.wall_jump.side = out[BLOCK + Field.PARED_LADO]
	who.wall_jump.gap = out[BLOCK + Field.PARED_HUECO]
	who.shield_moves.move = out[BLOCK + Field.ESCUDO_MOVIMIENTO] as PlayerShieldMoves.Move
	who.shield_moves.used = out[BLOCK + Field.ESCUDO_USADO] != 0
	who.shield_moves.bounce_pending = out[BLOCK + Field.ESCUDO_REBOTE] != 0
	for i in out[CosmicBody.Field.CUANTOS_AVISOS]:
		var entry := out[CosmicBody.Field.AVISOS + i]
		_notice(p, input, entry % NOTICE_LEFT, entry >= NOTICE_LEFT, out)


## Los avisos de las habilidades; el resto, los de CosmicMoves.
static func _notice(p: Player, input: InputState, code: int, left: bool, out: PackedInt64Array) -> void:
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
