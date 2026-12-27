class_name FinalFallActCard
extends RefCounted
## Tarjeta de acto de Final Fall (A70): sus datos y su montaje en la escena.
##
## ActCard es general y no nombra zonas; esta clase le entrega los textos del
## título («FINAL» y «FALL», dos imágenes superpuestas en la misma posición) y
## la imagen «ZONE n» del acto. Compartida por los dos actos para no duplicar
## código. Mientras la tarjeta está, el nivel queda pausado (sin ticks) y al
## emitir finished vuelve a avanzar.

const DIR := "res://assets/ui/tarjeta/"
## Las dos mitades del título miden 99 x 124 y encajan en (101, 43).
const TITULO := [
	{"imagen": DIR + "titulo/final_fall_1.png", "posicion": Vector2(101, 43)},
	{"imagen": DIR + "titulo/final_fall_2.png", "posicion": Vector2(101, 43)},
]


## Imagen «ZONE n» del acto (1 o 2).
static func zona_imagen(act: int) -> String:
	return DIR + "zona_%d.png" % act


## Monta la tarjeta en la escena del acto y pausa el nivel hasta que termina.
## Devuelve null si falta la escena o el nivel. Solo lo llama la escena que se
## juega sola: los replays y las pruebas usan setup() y no la muestran.
static func start(parent: Node, level: Level, act: int) -> ActCard:
	var starter: GDScript = load("res://levels/shared/act_card_start.gd")
	var inst: RefCounted = starter.new()
	return inst.call("start", parent, level, TITULO, zona_imagen(act)) as ActCard
