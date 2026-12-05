class_name LevelObject
extends RefCounted
## Base de los objetos del nivel (bloque A6).
##
## Un objeto es DATOS + step(level): posición en píxeles enteros (como las
## palabras x_pos / y_pos de los objetos de Sonic 2; los objetos de A6 no se
## mueven, así que no llevan subpíxel), caja de contacto y estado por jugador.
## Sin nodos ni física de Godot (regla 6): el nivel los avanza en su tick
## fijo, en un orden documentado en level.gd.
##
## Los bits de status de S2 que son por jugador (p1/p2_standing_bit,
## p1/p2_pushing_bit) aquí son diccionarios por jugador (get_instance_id), así
## que no hay límite de dos jugadores (regla 6c).

## Id del objeto en el layout (orden de instancia del .mfa).
var id := 0
## Nombre del objeto de Fusion y kind del layout.
var object_name := ""
var kind := ""
## Centro del objeto en píxeles (x_pos / y_pos de S2).
var x := 0
var y := 0
## width_pixels de S2: medio ancho para SolidObject_Landed y el dibujo.
var width_pixels := 0
## false = ya no participa (un anillo recogido).
var active := true

var _standing := {}
var _pushing := {}


## Avanza un tick del objeto. Por defecto no hace nada.
func step(_level: Node) -> void:
	pass


## Bit de standing (p1/p2_standing_bit) del jugador p.
func is_standing(p: Object) -> bool:
	return _standing.has(p.get_instance_id())


func set_standing(p: Object, on: bool) -> void:
	if on:
		_standing[p.get_instance_id()] = true
	else:
		_standing.erase(p.get_instance_id())


## Bit de empuje (p1/p2_pushing_bit) del jugador p.
func is_pushing(p: Object) -> bool:
	return _pushing.has(p.get_instance_id())


func set_pushing(p: Object, on: bool) -> void:
	if on:
		_pushing[p.get_instance_id()] = true
	else:
		_pushing.erase(p.get_instance_id())
