extends RefCounted
const ActCardStart := preload("res://levels/shared/act_card_start.gd")
## Tarjeta de acto de Wood Works: sus imágenes y su montaje en la escena.
## Los textos «WOOD» y «WORKS» son los objetos "Active 50" y "Active 51" del
## original, dos imágenes superpuestas en la misma posición.

const TITLE_DIR := "res://assets/wood_works/images/"
const TITLE := [
	{"imagen": TITLE_DIR + "10121.png", "posicion": Vector2(101, 43)},
	{"imagen": TITLE_DIR + "662.png", "posicion": Vector2(101, 43)},
]


## Imagen «ZONE n» del acto (1 o 2), común a todas las zonas.
static func zone_image(act: int) -> String:
	return ActCard.DIR + "zona_%d.png" % act


## Monta la tarjeta y pausa el nivel hasta que termina.
static func start(parent: Node, level: Level, act: int) -> ActCard:
	return ActCardStart.start(parent, level, TITLE, zone_image(act)) as ActCard
