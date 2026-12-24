extends RefCounted
## A202: la cápsula de Final Fall 2 es sólida, sin rectángulos rojos, y Tails va delante del
## Tornado. Escena real con el jefe vencido.

const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const C = preload("res://engine/physics_constants.gd")
const SCREEN := Vector2i(426, 240)
const TAILS_IMAGES := ["8900.png", "8907.png", "9606.png", "9607.png"]
const TORNADO_IMAGE := "4176.png"
const MASK_IMAGES := ["1812.png", "1817.png"]
const CAPSULE_IMAGES := ["1924.png", "1705.png", "1931.png"]


class Pad extends InputSource:
	var state := InputState.new()

	func poll() -> InputState:
		return state.duplicate_state()


static func _scene() -> Node:
	var s: Node = SCENE_2.instantiate()
	s.setup(SCREEN, true, ReplayInput.new())
	s.level.act_end.boss_defeated()
	return s


static func _floor_y(lv: Level, x: int) -> int:
	for y in range(1450, lv.collision_map.height_px):
		if Signpost.solid_at(lv.collision_map, x, y):
			return y
	return -1


## Sonic quieto de pie en x (o en el aire a height px sobre el suelo), con la vista en la cápsula.
static func _place(s: Node, x: int, height := 0) -> Pad:
	var lv: Level = s.level
	var p: Player = s.player
	var cap := lv.act_end.capsule
	var pad := Pad.new()
	p.input_source = pad
	p.invulnerable_time = 100
	p.set_pixel_position(x, _floor_y(lv, x) - p.height_radius - 1 - height)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.rolling = false
	p.jumping = false
	p.grounded = height == 0
	p.on_object = false
	p.standing_on = null
	cap.body.set_standing(p, false)
	cap.knob.set_standing(p, false)
	lv.act_end.camera_m = cap.x
	lv.camera.reset_to_target()
	return pad


## Distancia mínima, en px, entre los centros de Sonic y la cápsula al chocar de lado.
static func _side() -> int:
	return C.CAPSULE_BODY_HALF_WIDTH + C.CAPSULE_SOLID_SIDE_MARGIN


## Corre ticks y devuelve cuánto se acercó Sonic al centro por el lado side (-1 o 1).
static func _closest(s: Node, side: int, ticks: int) -> int:
	var cap: Capsule = s.level.act_end.capsule
	var closest := 100000
	for i in ticks:
		s.level.tick()
		closest = mini(closest, (s.player.pixel_x() - cap.x) * side)
	return closest


static func _visible_images(view: LevelObjectsView) -> Dictionary:
	var found := {}
	for child: Node in view.get_children():
		var sprite := child as Sprite2D
		if sprite != null and sprite.visible and sprite.texture != null:
			found[sprite.texture.resource_path.get_file()] = sprite.get_index()
	return found


static func _check_view(s: Node, when: String, errors: Array) -> void:
	var found := _visible_images(s.objects_view)
	for mask: String in MASK_IMAGES:
		if found.has(mask):
			errors.append("%s: se dibuja la máscara %s" % [when, mask])
	if not CAPSULE_IMAGES.any(func(n: String) -> bool: return found.has(n)):
		errors.append("%s: no se ve la cápsula" % when)
	var tails := -1
	for n: String in TAILS_IMAGES:
		tails = maxi(tails, int(found.get(n, -1)))
	if tails < 0 or not found.has(TORNADO_IMAGE) or tails < int(found[TORNADO_IMAGE]):
		errors.append("%s: Tails en %d, Tornado en %d" % [when, tails, found.get(TORNADO_IMAGE, -1)])


func test_capsula_solida_en_la_escena_real() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var p: Player = s.player
	var cap := lv.act_end.capsule
	var errors: Array = []
	var top := cap.y + C.CAPSULE_KNOB_TOP

	for side: int in [-1, 1]:
		# Andando contra la cápsula.
		var pad := _place(s, cap.x + side * 90)
		pad.state = InputState.make(side > 0, side < 0)
		var closest := _closest(s, side, 150)
		if closest < _side() or closest > _side() + 1 or (p.pixel_x() - cap.x) * side > _side() + 1:
			errors.append("andando desde %d: se acercó a %d, acabó en %d" % [side, closest, p.pixel_x() - cap.x])
		_check_view(s, "cerrada", errors)
		# Rodando a 16 px por tick.
		_place(s, cap.x + side * 100)
		PlayerRoll.start_rolling(p)
		p.gsp = -side * 16 * 256
		p.xsp = p.gsp
		closest = _closest(s, side, 40)
		if closest < _side():
			errors.append("rodando desde %d: llegó a %d" % [side, closest])
	if cap.pressed:
		errors.append("el botón se pisó sin saltar encima")

	# Saltar encima desde cada lado: se queda arriba, la abre y baja con el botón. Con L != 0
	# (#2064) el acto no termina entre los dos saltos y Sonic conserva el control.
	cap.animal_l = 1
	for side: int in [-1, 1]:
		var pad := _place(s, cap.x + side * 70)
		var landed := false
		var lowest := -100000
		for i in 300:
			var over := (p.pixel_x() - cap.x) * side <= 4
			var left := side > 0 and not over
			var right := side < 0 and not over
			var jump := not landed and i < 40
			pad.state = InputState.make(left, right, false, false, jump and i == 1, jump and i >= 1)
			if landed or (over and p.on_object):
				pad.state = InputState.new()
			s.level.tick()
			if not landed and p.on_object and p.standing_on == cap.knob:
				landed = true
				# Frenar en seco: la inercia del salto lo sacaría del botón.
				p.gsp = 0
				p.xsp = 0
			if (p.pixel_x() - cap.x) * side < _side():
				lowest = maxi(lowest, p.pixel_y() + p.height_radius)
		var want := top + C.CAPSULE_KNOB_SINK - 1
		if not landed or not p.grounded or p.standing_on != cap.knob \
				or p.pixel_y() + p.height_radius != want:
			errors.append("salto desde %d: arriba=%s suelo=%s pies=%d (quería %d) x=%d" % [side, landed,
				p.grounded, p.pixel_y() + p.height_radius, want, p.pixel_x() - cap.x])
		if lowest > top + C.CAPSULE_KNOB_SINK:
			errors.append("salto desde %d: los pies bajaron a %d" % [side, lowest - cap.y])
		if not cap.pressed or cap.anim != C.CAPSULE_OPEN_ANIM:
			errors.append("salto desde %d: no se abrió" % side)
		_check_view(s, "abierta", errors)
	cap.animal_l = 0
	cap.button_a = 0
	for i in C.CAPSULE_BUTTON_TICKS:
		lv.tick()
	if lv.act_end.finished != 1:
		errors.append("el acto no terminó")

	# Abierta sigue siendo sólida: por los lados y de pie sobre el cuerpo.
	lv.act_end.finished = 0
	p.control_locked = false
	for side: int in [-1, 1]:
		var pad := _place(s, cap.x + side * 90)
		p.victory_pose = false
		pad.state = InputState.make(side > 0, side < 0)
		var closest := _closest(s, side, 150)
		lv.act_end.finished = 0
		p.control_locked = false
		if closest < _side():
			errors.append("abierta, desde %d: se acercó a %d" % [side, closest])
	s.free()
	return true if errors.is_empty() else "; ".join(errors)
