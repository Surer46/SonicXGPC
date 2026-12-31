class_name CosmicSonic
extends RefCounted
## El estado propio de Sonic en el tick de Cosmic Engine (CosmicTick): va detrás
## del bloque común, en el orden de enum CampoSonic (registro_jugador.h).

## Desde BORDE_IZQUIERDO_CAMARA solo se leen.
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
	BORDE_IZQUIERDO_CAMARA,
	BORDE_DERECHO_CAMARA,
	TOTAL,
}
const SIZE: int = Field.TOTAL
## Donde queda en la vuelta el punto en que se reinició el rastro (x, y).
const TRAIL_X: int = CosmicTick.BLOCK + CosmicTick.Field.TOTAL + Field.RASTRO_X


static func prepare(_native: RefCounted) -> void:
	pass


static func pack(p: Player, who: SonicMoves, input: InputState, b: PackedInt64Array, at: int) -> void:
	b[at + Field.PEEL_ACTIVO] = int(who.peelout.active)
	b[at + Field.PEEL_CONTADOR] = who.peelout.counter
	b[at + Field.CHAOS_CONTADOR] = who.chaos_dash.counter
	b[at + Field.CHAOS_DISPARADO] = int(who.chaos_dash.fired)
	b[at + Field.PARED_PEGADO] = int(who.wall_jump.stuck)
	b[at + Field.PARED_CONTADOR] = who.wall_jump.counter
	b[at + Field.PARED_LADO] = who.wall_jump.side
	b[at + Field.PARED_HUECO] = who.wall_jump.gap
	b[at + Field.ESCUDO_MOVIMIENTO] = who.shield_moves.move
	b[at + Field.ESCUDO_USADO] = int(who.shield_moves.used)
	b[at + Field.ESCUDO_REBOTE] = int(who.shield_moves.bounce_pending)
	b[at + Field.BORDE_IZQUIERDO_CAMARA] = 0
	b[at + Field.BORDE_DERECHO_CAMARA] = 0
	# El borde de cámara solo se consulta si este tick puede pegarse a una pared.
	if input.jump_pressed and not who.wall_jump.stuck and p.wall_edge_query.is_valid():
		b[at + Field.BORDE_IZQUIERDO_CAMARA] = int(bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, -1))))
		b[at + Field.BORDE_DERECHO_CAMARA] = int(bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, 1))))


static func write(_p: Player, who: SonicMoves, out: PackedInt64Array, at: int) -> void:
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
