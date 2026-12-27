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
	if parent == null or level == null:
		return null
	var card := ActCard.new()
	card.name = "ActCard"
	var screen := level.camera.screen_size() if level.camera != null else Vector2i.ZERO
	card.setup(TITLE, zone_image(act), screen)
	var previous_mode := level.process_mode
	level.process_mode = Node.PROCESS_MODE_DISABLED
	card.finished.connect(func() -> void:
		if is_instance_valid(level):
			level.process_mode = previous_mode)
	parent.add_child(card)
	return card
