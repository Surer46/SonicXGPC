extends RefCounted
## Monta la tarjeta de acto en la escena. El nivel espera parado a
## level_started y queda «en presentación» hasta que la tarjeta termina.
static func start(parent: Node, level: Level, title: Array, zone_image: String) -> ActCard:
	if parent == null or level == null:
		return null
	var card := ActCard.new()
	card.name = "ActCard"
	var screen := level.camera.screen_size() if level.camera != null else Vector2i.ZERO
	card.setup(title, zone_image, screen)
	# PROCESS_MODE_DISABLED detiene los ticks del nivel, sus jugadores y sus
	# animadores; la tarjeta es hermana suya y sigue avanzando.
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
