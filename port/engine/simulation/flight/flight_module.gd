class_name FlightModule
extends Node
## Interfaz mínima para módulos de un nivel de vuelo (peligros, jefe, etc.).
##
## Permite que FlightLevel y LevelAudio coordinen los módulos de una zona sin
## conocer sus clases concretas.

signal sound_requested(sample: String)
signal sound_stopped(sample: String)
signal victory_triggered(x_px: float, y_px: float)

var enabled: bool = true


func reset(_level: FlightLevel, _view_size: Vector2i) -> void:
	pass


func tick(_level: FlightLevel, _view_size: Vector2i, _players: Array[FlightPlayer]) -> void:
	pass


func resize(_old_view_size: Vector2i, _new_view_size: Vector2i) -> void:
	pass


func set_spawning_enabled(_enabled: bool) -> void:
	pass


func blocks_player_entry() -> bool:
	return false
