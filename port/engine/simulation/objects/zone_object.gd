class_name ZoneObject
extends LevelObject
## Objeto propio de una zona. Lo crean sus reglas (ZoneRules.create_objects) y el
## motor lo avanza y lo dibuja solo por lo que se declara aquí, sin preguntar por
## clase ni por nombre. Avanza junto a las plataformas y sigue sus mismas normas:
## se descarga lejos de la cámara (mark_obj_gone) y vuelve a su estado inicial al
## reaparecer el jugador (reset_spawn).

const C = preload("res://engine/physics_constants.gd")

## Direcciones de Fusion de las piezas que se dibujan.
const DIR_RIGHT := 0
const DIR_LEFT := 16

## Efecto visual de Fusion en (x, y); los nombres son los de LevelEffects.EVENT_EFFECTS.
signal effect_requested(effect_name: String, pos: Vector2i)
## Música que pide el objeto, con la forma de BossActor.music_requested:
## "replace" (pista y volumen en lugar de la del nivel), "channel_volume" (volumen
## de esa pista) y "restore" (vuelve la del nivel). Jefes, Super, invencibilidad y
## demás estados siguen mandando sobre ella.
signal music_requested(action: String, sample_name: String, value: int)


## Si alguna pieza visible está cerca de la cámara. Separado de loaded para que
## los objetos cuya simulación nunca se descarga no gasten dibujo lejos.
var near_view := true


## La mayoría de ZoneObject solo dependen de spawn_x y la ventana de cámara;
## las subclases con mark_obj_gone o draw_range_x dinámicos devuelven false.
func gone_is_static() -> bool:
	return true


## Actualiza loaded y near_view con la cámara del nivel.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	super.mark_obj_gone(camera_x, view_width)
	update_near_view(camera_x, view_width)


## Descarga y recarga sin restablecer el estado propio del objeto.
func mark_gone_keeping_state(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true
	update_near_view(camera_x, view_width)


## Actualiza near_view usando el tramo horizontal [left_x, right_x] donde se
## dibuja el objeto.
func update_near_view(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var span := draw_range_x()
	near_view = not span_out_of_range(span.x, span.y, camera_x, view_width)


## true si el tramo horizontal [left_x, right_x] queda entero fuera del rango
## de out_of_range para camera_x y view_width.
static func span_out_of_range(left_x: int, right_x: int, camera_x: int,
		view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> bool:
	var coarse := (camera_x - C_OBJ.OBJ_GONE_CAMERA_OFFSET) & ~(C_OBJ.OBJ_GONE_STEP - 1)
	var range_end := coarse + gone_range(view_width) + C_OBJ.OBJ_GONE_STEP - 1
	return right_x < coarse or left_x > range_end


## Tramo horizontal [izquierda, derecha] de referencia para near_view. Las
## subclases anchas o dibujadas lejos de spawn_x deben sobrescribirlo.
func draw_range_x() -> Vector2i:
	return Vector2i(spawn_x, spawn_x)


## Avisa a cada objeto de que el nivel acaba de colocar a player.
static func announce_placed(objects: Array, level: Node, player: Node) -> void:
	for o: ZoneObject in objects:
		o.on_player_placed(level, player)


## El nivel acaba de colocar a player (carga o reaparición), antes de avanzar.
func on_player_placed(_level: Node, _player: Node) -> void:
	pass


## Pista que puede llegar a pedir, para precargarla ("" = ninguna).
func preload_track() -> String:
	return ""


## Vuelve a emitir la música que tiene pedida: quien escucha se conectó después.
func announce_music() -> void:
	pass


## Ids del layout que hay que tener cargados al montar la vista.
func layout_ids() -> Array:
	return [id]


## object_handle de las piezas creadas en juego (sin id en el layout), para
## cargar su dibujo al montar la vista.
func extra_handles() -> Array:
	return []


## Lo que se dibuja, de atrás hacia delante, con el mismo formato que
## BossActor.visible_parts(). La clave de cada pieza tiene que ser única en el nivel.
## Una pieza creada en juego lleva handle y layer (índice de capa del layout) en
## vez de id. Lo que deje de salir en la lista se oculta.
func visible_parts() -> Array:
	if not near_view:
		return []
	return [{"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": active}]
