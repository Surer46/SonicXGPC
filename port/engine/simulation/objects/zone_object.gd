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


## Ids del layout que hay que tener cargados al montar la vista.
func layout_ids() -> Array:
	return [id]


## Lo que se dibuja, de atrás hacia delante, con el mismo formato que
## BossActor.visible_parts(). La clave de cada pieza tiene que ser única en el nivel.
func visible_parts() -> Array:
	return [{"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": active}]
