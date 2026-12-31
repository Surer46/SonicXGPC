class_name CharacterMoves
extends RefCounted
## Puntos del tick donde interviene el personaje del jugador (A282) y sus datos
## de medidas, salto e identidad (A283). La base no añade habilidades: con ella
## solo quedan los movimientos comunes. Cada jugador tiene su propia instancia
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")

## El CosmicPlayer con el que este jugador cruza (CosmicTick) y lo que le manda,
## que se reutiliza; null sin librería o hasta el primer tick.
var native_tick: RefCounted = null
var native_state := PackedInt64Array()

## Identificador del personaje (C.CHARACTER_*).
var id := C.CHARACTER_SONIC
## Radios de colisión de pie.
var width_radius := C.SONIC_WIDTH_RADIUS
var height_radius := C.SONIC_HEIGHT_RADIUS
## Radios de colisión rodando.
var roll_width_radius := C.SONIC_ROLL_WIDTH_RADIUS
var roll_height_radius := C.SONIC_ROLL_HEIGHT_RADIUS
## Fuerza de salto fuera y dentro del agua.
var jump_force := C.JUMP_FORCE
var uw_jump_force := C.UW_JUMP_FORCE
## Forma Super (A467): velocidades y espera al transformarse. Aquí las de Tails y
## Knuckles; Sonic pone las suyas.
var super_top_speed := C.SUPER_TOP_SPEED
var super_accel := C.SUPER_ACCEL
var super_decel := C.SUPER_DECEL
var super_uw_top_speed := C.SUPER_UW_TOP_SPEED
var super_uw_accel := C.SUPER_UW_ACCEL
var super_uw_decel := C.SUPER_UW_DECEL
var super_transform_ticks := C.SUPER_TRANSFORM_TICKS

## Resultado de air_begin(): TAKEN se queda con el tick; LEAPT sigue con el aire
## normal, pero sin acción del personaje en este tick. POWERED: el personaje ya
## puso la velocidad vertical; el aire sigue sin altura de salto, acción ni
## gravedad.
enum AirStep { CONTINUE, TAKEN, LEAPT, POWERED }

## Estado propio en el que está el personaje, para quien lo dibuja: pose().
## FLY y SWIM (A299): vuelo y nado, con _TIRED sin fuerza; rising() dice si sube.
## GLIDE (A303): planeo, con glide_angle(); GLIDE_FALL, SLIDE, y las
## recuperaciones LAND (tras caer) y GET_UP (tras deslizarse). En la pared
## (A304): CLIMB_HOLD (agarrado), CLIMB_UP, CLIMB_DOWN y CLIMB_LEDGE (subiendo
## al borde), con pose_frame() y wall_side().
enum Pose { NONE, WALL_GRAB, PEELOUT_CHARGE, FLY, FLY_TIRED, SWIM, SWIM_TIRED,
		GLIDE, GLIDE_FALL, SLIDE, LAND, GET_UP,
		CLIMB_HOLD, CLIMB_UP, CLIMB_DOWN, CLIMB_LEDGE }


## Fuerza de salto en forma Super fuera del agua: la normal.
func super_jump_force() -> int:
	return jump_force


## Al empezar el paso en el suelo. true si el personaje se queda con el tick.
func ground_action(_p: Player, _input: InputState) -> bool:
	return false


## Al empezar el paso en el aire, antes de la altura del salto.
func air_begin(_p: Player, _input: InputState) -> AirStep:
	return AirStep.CONTINUE


## Pulsación nueva de la acción en el aire, tras la altura del salto.
func air_action(_p: Player, _input: InputState) -> void:
	pass


## Para qué sirve ahora el botón de cambio; el dibujo elige el icono con esto.
enum SwapUse { NONE, FLIGHT_CANCEL }


## true si este personaje usa el botón de cambio en algún momento.
func has_swap_use() -> bool:
	return false


## Uso del botón de cambio en el estado actual.
func swap_use() -> SwapUse:
	return SwapUse.NONE


## Pulsación nueva del botón de cambio en el aire, al empezar el paso.
func swap_action(_p: Player) -> void:
	pass


## Sonic_ResetOnFloor: el jugador aterriza.
func land(_p: Player) -> void:
	pass


## Antes de moverse: rebote pendiente desde fuera del step() anterior.
func rebound_before_move(_p: Player) -> void:
	pass


## Tras moverse: rebote sobre el terreno en el mismo tick.
func rebound_after_move(_p: Player) -> void:
	pass


## Último paso del movimiento: cambios de velocidad propios.
func speed_after_move(_p: Player) -> void:
	pass


## Antes de cualquier movimiento: cancela lo que el estado ya no permite.
func cancel_lost_states(_p: Player) -> void:
	pass


## Corta la carga en el suelo en curso (túneles).
func cancel_charge() -> void:
	pass


## Termina la habilidad en curso (resortes, ahogo).
func cancel() -> void:
	pass


## Cambia el escudo: por defecto termina la habilidad en curso, que es suya.
func shield_changed() -> void:
	cancel()


## Como un personaje recién creado (recarga del nivel y reaparición).
func reset(_p: Player) -> void:
	pass


## Habilidad de escudo en curso (PlayerShieldMoves.Move); 0 = ninguna.
func shield_move() -> int:
	return 0


## true mientras un impulso propio destruye badniks por contacto y deja estela.
func is_boosting(_p: Player) -> bool:
	return false


## true si toca a un enemigo con centro en at golpeándolo sin ir en bola (las
## colas en vuelo, el planeo y el deslizamiento). Lo consultan los badniks y los
## jefes.
func hits_from_below(_p: Player, _at: Vector2i) -> bool:
	return false


## true si rompe monitores sin ir en bola (A304; S3K: Touch_Monitor y
## SolidObject_Monitor_SonicKnux): no son sólidos para él y los rompe al tocarlos.
func breaks_monitors() -> bool:
	return false


func pose() -> Pose:
	return Pose.NONE


## Ángulo de giro de la pose GLIDE (byte: 0 derecha, $80 izquierda).
func glide_angle() -> int:
	return 0


## true si la pose de vuelo o nado va subiendo.
func rising() -> bool:
	return false


## Cuadro de la pose de pared: fase de escalada (0..7) o paso del borde (0..3).
func pose_frame() -> int:
	return 0


## Lo que la pose aún va a mover al jugador, en px, hasta acabar (subida al
## borde).
func pose_offset() -> Vector2i:
	return Vector2i.ZERO


## Ticks que lleva la pose (carga del peel-out).
func pose_ticks() -> int:
	return 0


## Pared agarrada: -1 izquierda, 1 derecha, 0 ninguna.
func wall_side() -> int:
	return 0


## Distancia en px del sensor lateral a la pared agarrada.
func wall_gap() -> int:
	return 0
