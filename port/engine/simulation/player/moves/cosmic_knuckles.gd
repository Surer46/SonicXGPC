class_name CosmicKnuckles
extends RefCounted
## El estado propio de Knuckles en el tick de Cosmic Engine (CosmicTick): su
## planeo y su pared, en el orden de enum CampoKnuckles (registro_jugador.h).
## Los enum de estado y de pose van en el mismo orden que en el núcleo.

const C = preload("res://engine/physics_constants.gd")

enum Field {
	PLANEO_ESTADO = 0,
	PLANEO_GIRO,
	PLANEO_RECUPERA,
	TREPA_ESTADO,
	TREPA_LADO,
	TREPA_CUADRO,
	TREPA_SENTIDO,
	TREPA_PASO_BORDE,
	TREPA_X_AGARRE,
	TREPA_RELOJ_CUADRO,
	TREPA_TICKS_BORDE,
	TREPA_ARREGLO_BORDE,
	TOTAL,
}
const SIZE: int = Field.TOTAL


## Los pasos de la subida al borde no son constantes del núcleo: se le pasan.
static func prepare(native: RefCounted) -> void:
	var pairs := PackedInt64Array()
	for step: Vector2i in C.CLIMB_LEDGE_STEPS:
		pairs.append(step.x)
		pairs.append(step.y)
	native.pon_pasos_borde(pairs)


static func pack(_p: Player, who: KnucklesMoves, _input: InputState, b: PackedInt64Array, at: int) -> void:
	var glide := who.glide
	var climb := who.climb
	b[at + Field.PLANEO_ESTADO] = glide.state
	b[at + Field.PLANEO_GIRO] = glide.turn
	b[at + Field.PLANEO_RECUPERA] = glide.recover
	b[at + Field.TREPA_ESTADO] = climb.state
	b[at + Field.TREPA_LADO] = climb.side
	b[at + Field.TREPA_CUADRO] = climb.frame
	b[at + Field.TREPA_SENTIDO] = climb.moving
	b[at + Field.TREPA_PASO_BORDE] = climb.ledge_step
	b[at + Field.TREPA_X_AGARRE] = climb._latch_x
	b[at + Field.TREPA_RELOJ_CUADRO] = climb._anim_timer
	b[at + Field.TREPA_TICKS_BORDE] = climb._ledge_ticks
	b[at + Field.TREPA_ARREGLO_BORDE] = climb._ledge_fix


static func write(p: Player, who: KnucklesMoves, out: PackedInt64Array, at: int) -> void:
	var glide := who.glide
	var climb := who.climb
	glide.state = out[at + Field.PLANEO_ESTADO] as KnucklesGlide.State
	glide.turn = out[at + Field.PLANEO_GIRO]
	glide.recover = out[at + Field.PLANEO_RECUPERA] as CharacterMoves.Pose
	climb.state = out[at + Field.TREPA_ESTADO] as KnucklesClimb.State
	climb.side = out[at + Field.TREPA_LADO]
	climb.frame = out[at + Field.TREPA_CUADRO]
	climb.moving = out[at + Field.TREPA_SENTIDO]
	climb.ledge_step = out[at + Field.TREPA_PASO_BORDE]
	climb._latch_x = out[at + Field.TREPA_X_AGARRE]
	climb._anim_timer = out[at + Field.TREPA_RELOJ_CUADRO]
	climb._ledge_ticks = out[at + Field.TREPA_TICKS_BORDE]
	climb._ledge_fix = out[at + Field.TREPA_ARREGLO_BORDE]
	# cancel() no recibe jugador.
	if glide.state != KnucklesGlide.State.NONE:
		glide._player = p
	if climb.state != KnucklesClimb.State.NONE:
		climb._player = p
