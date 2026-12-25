class_name CharacterBarrier
extends LevelObject
## Muro sólido que solo existe con un personaje ("Great! A WALL!"; el cargador
## decide con cuál, A129). Lo quita que un jugador toque su disparador de
## apertura ("cutscebe 4", frame 9 #2330); sin ese disparador se queda. Vuelve
## al reaparecer. No es escalable (calificador 14, sin 33) como objeto, y el
## agarre del port es solo de terreno.

const C = preload("res://engine/physics_constants.gd")

var half_height := 0


static func create(p_id: int, p_name: String, px: int, py: int, w: int, h: int) -> CharacterBarrier:
	var b := CharacterBarrier.new()
	b.id = p_id
	b.object_name = p_name
	b.kind = "platform"
	b.x = px
	b.y = py
	b.spawn_x = px
	b.spawn_y = py
	b.width_pixels = w / 2
	b.half_height = h / 2
	return b


func reset_spawn() -> void:
	super.reset_spawn()
	active = true


func step(level: Node) -> void:
	if not loaded or not active:
		return
	var gate: Rect2i = level.triggers.rect_of(C.TRIGGER_BARRIER_OPEN_TYPE)
	if gate.has_area():
		for p: Player in level.players:
			if not p.dead and gate.intersects(LevelTriggers.character_sensor_box(p)):
				_open(level)
				return
	for p: Player in level.players:
		SolidObject.solid_always(self, p, width_pixels + C.BARRIER_SOLID_EXTRA_W,
				half_height, half_height + C.BARRIER_SOLID_EXTRA_D3)


func _open(level: Node) -> void:
	for p: Player in level.players:
		if is_standing(p) and p.standing_on == self:
			p.on_object = false
			p.standing_on = null
			p.grounded = false
		if is_pushing(p):
			p.pushing = false
	_standing.clear()
	_pushing.clear()
	active = false
