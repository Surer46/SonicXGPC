class_name TheDoomsdayActCard
extends RefCounted
## Tarjeta de presentación de The Doomsday (A93): «THE» y «DOOMSDAY» centrados
## donde va el título de Final Fall, sin número de acto.
##
## Pausa el FlightLevel hasta level_started; queda «en presentación» hasta que
## la tarjeta termina.

const DIR := "res://assets/ui/tarjeta/"
## Las dos mitades miden 181 x 124. El título de Final Fall (99 x 124) va en
## (101, 43), con centro X = 150,5; 150,5 - 181 / 2 = 60.
const TITULO := [
	{"imagen": DIR + "titulo/the_doomsday_1.png", "posicion": Vector2(60, 43)},
	{"imagen": DIR + "titulo/the_doomsday_2.png", "posicion": Vector2(60, 43)},
]


## Monta la tarjeta en la escena y pausa el nivel hasta level_started.
static func start(parent: Node, level: FlightLevel) -> ActCard:
	if parent == null or level == null:
		return null
	var card := ActCard.new()
	card.name = "ActCard"
	# ActCard.setup() exige una ruta existente para _zona; usamos FONDO (ya
	# cargada) y ocultamos el nodo Art/Zona para mostrar la tarjeta sin número.
	card.setup(TITULO, ActCard.FONDO, level.view_size)
	var zona := card.get_node_or_null("Art/Zona") as Sprite2D
	if zona != null:
		zona.texture = null
		zona.visible = false
	var previous_mode := level.process_mode
	level.process_mode = Node.PROCESS_MODE_DISABLED
	level.presenting = true
	card.level_started.connect(func() -> void:
		if is_instance_valid(level):
			level.process_mode = previous_mode)
	card.finished.connect(func() -> void:
		if is_instance_valid(level):
			level.presenting = false)
	parent.add_child(card)
	return card
