extends RefCounted
## Tarjeta de acto de Peak Panic: sus imágenes y su montaje en la escena.
## Los textos «PEAK» y «PANIC» son los objetos "Active 50" y "Active 51" del
## original, dos imágenes superpuestas en la misma posición.

const TITLE_DIR := "res://assets/peak_panic/images/"
const TITLE := [
	{"imagen": TITLE_DIR + "569.png", "posicion": Vector2(101, 43)},
	{"imagen": TITLE_DIR + "1431.png", "posicion": Vector2(101, 43)},
]


## Imagen «ZONE n» del acto (1 o 2), común a todas las zonas.
static func zone_image(act: int) -> String:
	return ActCard.DIR + "zona_%d.png" % act


## Monta la tarjeta y pausa el nivel hasta que termina.
static func start(parent: Node, level: Level, act: int) -> ActCard:
	var starter: GDScript = load("res://levels/shared/act_card_start.gd")
	var inst: RefCounted = starter.new()
	return inst.call("start", parent, level, TITLE, zone_image(act)) as ActCard
