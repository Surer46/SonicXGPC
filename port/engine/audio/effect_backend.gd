class_name EffectBackend
extends RefCounted
## Salida de efectos aparte de los reproductores de Godot (A177). Esta base no
## reproduce nada: con play() = 0, GameAudio usa sus reproductores de siempre.


## Ganancias por canal (0..1) sin contar el volumen de los ajustes.
## Devuelve el identificador de la voz, o 0 si no la reproduce. interface: voz
## de interfaz, ajena a la pausa del juego.
func play(_id: String, _left: float, _right: float, _loop: bool, _interface := false) -> int:
	return 0


func stop_sample(_id: String) -> void:
	pass


## Las voces de interfaz solo se paran si include_interface.
func stop_all(_include_interface := false) -> void:
	pass


## Pausa del juego.
func set_paused(_paused: bool) -> void:
	pass


## La app en segundo plano; independiente de la pausa del juego.
func set_app_paused(_paused: bool) -> void:
	pass


## Volumen de efectos de los ajustes (0..1), también para lo que ya suena.
func set_volume(_volume: float) -> void:
	pass


## Voces vivas de una muestra; con "" cuenta todas.
func count(_id: String = "") -> int:
	return 0


func has_loop(_id: String) -> bool:
	return false


func is_playing(_voice: int) -> bool:
	return false


## Segundos sonados de una voz, sin contar las pausas.
func position(_voice: int) -> float:
	return 0.0


## Trabajo pendiente del hilo principal; una vez por fotograma.
func update() -> void:
	pass


func release() -> void:
	pass
