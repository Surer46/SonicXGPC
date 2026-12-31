class_name CosmicTails
extends RefCounted
## El estado propio de Tails en el tick de Cosmic Engine (CosmicTick): su vuelo,
## en el orden de enum CampoTails (registro_jugador.h).

enum Field {
	VUELO_ACTIVO = 0,
	VUELO_TICKS,
	VUELO_ALETEO,
	VUELO_LANZADO,
	VUELO_MUESTRA,
	TOTAL,
}
const SIZE: int = Field.TOTAL
## Muestra en bucle que suena, en el orden de cosmic::Vuelo::Muestra.
const SAMPLES: Array[String] = ["", TailsFlight.SOUND_FLY, TailsFlight.SOUND_TIRED]


static func prepare(_native: RefCounted) -> void:
	pass


static func pack(_p: Player, who: TailsMoves, _input: InputState, b: PackedInt64Array, at: int) -> void:
	var flight := who.flight
	b[at + Field.VUELO_ACTIVO] = int(flight.active)
	b[at + Field.VUELO_TICKS] = flight.ticks_left
	b[at + Field.VUELO_ALETEO] = flight.flap_ticks
	b[at + Field.VUELO_LANZADO] = int(flight.launched)
	b[at + Field.VUELO_MUESTRA] = SAMPLES.find(flight._sound)


static func write(p: Player, who: TailsMoves, out: PackedInt64Array, at: int) -> void:
	var flight := who.flight
	flight.active = out[at + Field.VUELO_ACTIVO] != 0
	flight.ticks_left = out[at + Field.VUELO_TICKS]
	flight.flap_ticks = out[at + Field.VUELO_ALETEO]
	flight.launched = out[at + Field.VUELO_LANZADO] != 0
	flight._sound = SAMPLES[out[at + Field.VUELO_MUESTRA]]
	# cancel(), la pose y el sonido no reciben jugador.
	if flight.active:
		flight._player = p
