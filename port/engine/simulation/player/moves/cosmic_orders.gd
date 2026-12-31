class_name CosmicOrders
extends RefCounted
## Las funciones sueltas del jugador que llaman los objetos, en Cosmic Engine: un
## cruce por llamada con el mismo estado que el tick (CosmicTick).

## Orden de cosmic::Orden (personajes/paso.h).
enum Kind {
	HIERE,
	TOCA_HIERE,
	TOCA_HIERE2,
	MATA,
	REAPARECE,
	REINICIA,
	CONGELA,
	RESPIRA,
	AGARRA,
	MONTA,
	CAE_TABLA,
	TRUCO,
	POSA,
	SALTA,
	ATERRIZA,
	RUEDA,
	RUEDA_EN_SUPERFICIE,
	ENTRA_TUNEL,
	SALE_TUNEL,
	TRACCION,
	SITIO_PARED,
	CANCELA,
}
## run() no cruzó: quien llama sigue con el GDScript. Ningún resultado vale esto.
const NONE := -0x80000000

## Llamadas que han seguido por el GDScript (como CosmicTick.script_ticks).
static var script_calls := 0


## Ejecuta kind sobre p con los argumentos a y b. Devuelve su resultado, o NONE
## sin tocar nada. spill: el nivel que recibe los anillos perdidos.
static func run(p: Player, kind: Kind, a := 0, b := 0, spill: Level = null) -> int:
	var own := CosmicTick.prepare(p)
	if own == null:
		script_calls += 1
		return NONE
	var who := p.character
	var level := CosmicLevelData.ramp_level(p)
	var input := p.last_input
	# Vacía para el estado propio: ninguna orden consulta el borde de cámara.
	CosmicTick.pack(p, who, own, InputState.new(), who.native_state, level)
	var out: PackedInt64Array = who.native_tick.orden(p.collision_map.native_terrain(),
			CosmicBody.pack_moves(p), who.native_state, CosmicMoves.bits(input), CosmicMoves.settings(p),
			kind, a, b)
	# Una consulta: no mueve nada.
	if kind == Kind.SITIO_PARED:
		CosmicBody.write_crossed(p, out)
	else:
		CosmicTick.apply(p, who, own, input, out, level, spill)
	return out[CosmicBody.Field.CORTE]
