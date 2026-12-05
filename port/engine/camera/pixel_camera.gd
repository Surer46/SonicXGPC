class_name PixelCamera
extends Camera2D
## Cámara que sigue a un target asignable (regla 6e), en píxeles enteros.
## Sin bordes ni retraso estilo Sonic 2 todavía (llegan después).

## Cualquier Node2D: jugador, Tails, un objeto de cinemática...
@export var target: Node2D = null


func _ready() -> void:
	position_smoothing_enabled = false
	snap_to_target()


func _process(_delta: float) -> void:
	snap_to_target()


## Pone la cámara en la posición entera (piso) del target.
func snap_to_target() -> void:
	if target == null or not is_instance_valid(target):
		return
	global_position = target.global_position.floor()
