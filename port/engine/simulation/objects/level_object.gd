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

const C_OBJ = preload("res://engine/physics_constants.gd")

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
## Posición del layout (A7): MarkObjGone recarga el objeto aquí.
var spawn_x := 0
var spawn_y := 0
## false = descargado por MarkObjGone (fuera de la cámara): no hace nada
## hasta que la cámara vuelva a acercarse (A7).
var loaded := true

var _standing := {}
var _pushing := {}


## Avanza un tick del objeto. Por defecto no hace nada.
func step(_level: Node) -> void:
	pass


## MarkObjGone (A7): fuera de rango si ((x & $FF80) - coarse) sin signo >
## $280, con coarse = (Camera_X_pos - $80) & $FF80. Usa spawn_x, que es la
## x del layout (en S2 la x actual; los objetos de A7 no se mueven en x).
static func out_of_range(obj_x: int, camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> bool:
	var coarse := (camera_x - C_OBJ.OBJ_GONE_CAMERA_OFFSET) & C_OBJ.OBJ_GONE_MASK
	return (((obj_x & C_OBJ.OBJ_GONE_MASK) - coarse) & 0xFFFF) > gone_range(view_width)


## $280 de S2 ampliado con lo que la vista pase de 320 (A24), en bloques de $80.
static func gone_range(view_width: int) -> int:
	var extra := maxi(view_width - C_OBJ.OBJ_GONE_BASE_WIDTH, 0)
	return C_OBJ.OBJ_GONE_RANGE + (extra + C_OBJ.OBJ_GONE_STEP - 1) / C_OBJ.OBJ_GONE_STEP * C_OBJ.OBJ_GONE_STEP


## true si mark_obj_gone() solo depende de la ventana de cámara (escalón de
## OBJ_GONE_STEP y view_width) y del spawn_x fijo. Por defecto false: los
## objetos cuyo resultado depende de posición o estado propio se revisan en
## cada tick.
func gone_is_static() -> bool:
	return false


## MarkObjGone con la cámara del nivel (camera_x = Camera_X_pos). Al salir de
## rango el objeto se descarga (reset_spawn + loaded = false); al volver a
## entrar se recarga. S2 recarga desde ObjectsManager con otra ventana (un
## poco más ancha); aquí la misma, diferencia anotada en la entrega A7.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		reset_spawn()
	elif not loaded and not out:
		loaded = true


## Estado recién cargado del layout. Por defecto: posición de spawn y sin
## jugadores encima ni empujando.
func reset_spawn() -> void:
	x = spawn_x
	y = spawn_y
	_standing.clear()
	_pushing.clear()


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


## A143: pide una muestra al nivel. El único camino del sonido es su señal
## sound_requested (LevelAudio la reproduce): el objeto no conoce el audio.
func request_sound(level: Node, sample: String) -> void:
	if level is Level:
		(level as Level).sound_requested.emit(sample)
