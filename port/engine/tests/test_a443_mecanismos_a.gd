extends RefCounted
## A443: cintas, ruedas y suelo que se atraviesa por ángulo de Wood Works, sobre
## los dos actos de verdad (docs/eventos/wood-works-objetos.md §1-§3).

const Helpers := preload("res://engine/tests/helpers.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const BELT := preload("res://levels/wood_works/common/objects/conveyor.gd")
const WHEEL := preload("res://levels/wood_works/common/objects/spin_wheel.gd")
const GROUND := preload("res://levels/wood_works/common/objects/angle_ground.gd")
const CHARACTERS := ["sonic", "tails", "knuckles"]
const PX := 256


static func _open(path: String, character := "sonic", input: InputSource = null) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(Vector2i(427, 240), false, input if input != null else InputSource.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _objects(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == script)


static func _named(level: Level, script: Script, name: String, at_x: int) -> ZoneObject:
	for o: ZoneObject in _objects(level, script):
		var px: int = o.hotspot.x if script == BELT else o.x
		if o.object_name == name and px == at_x:
			return o
	return null


static func _place(level: Level, p: Player, x: int, y: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = false
	p.set_stand_radii()
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.ground_angle = 0
	level.camera.reset_to_target()


func test_cada_acto_toma_sus_objetos() -> Variant:
	# Dentro del mapa según la guía; en el 2, además, el 'Active 69' sin eventos.
	var want := {ACT_1: [24, 12, 6], ACT_2: [24, 8, 6]}
	var errors := ""
	for path: String in want:
		var scene := _open(path)
		var level: Level = scene.level
		var got: Array = []
		for script: Script in [BELT, WHEEL, GROUND]:
			var inside := _objects(level, script).filter(func(o: ZoneObject) -> bool:
				return o.spawn_x >= 0 and o.spawn_y >= 0 and o.spawn_y < level.collision_map.height_px)
			got.append(inside.size())
			for o: ZoneObject in _objects(level, script):
				for e: Dictionary in level.inert_objects:
					if int(e["id"]) == o.id:
						errors += "%s sigue inerte; " % o.object_name
		if got != want[path]:
			errors += "%s: %s (se espera %s); " % [path.get_file(), got, want[path]]
		_close(scene)
	return true if errors == "" else errors


func test_las_cintas_llevan_al_jugador_sin_cambiar_su_velocidad() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_1, character)
		var level: Level = scene.level
		var p: Player = scene.player
		# [nombre, x del hotspot, y, x donde cae, paso por tick, ticks]
		for case: Array in [["ConveyerLeft", 5694, 489, 5920, -2, 80],
				["ConveyerRight", 4996, 343, 5100, 2, 100]]:
			_place(level, p, case[3], case[2] - p.height_radius - 4)
			for i in 30:
				level.tick()
			if not p.on_object:
				errors += "%s: %s no queda de pie; " % [character, case[0]]
				continue
			var y := p.pixel_y()
			# Cruza las uniones entre cintas sin soltarse ni cambiar de altura.
			for i in case[5]:
				var x := p.pixel_x()
				level.tick()
				if p.pixel_x() - x != case[4] or p.xsp != 0 or p.ysp != 0 \
						or not p.on_object or p.pixel_y() != y:
					errors += "%s: %s tick %d avanza %d, xsp %d, apoyado %s, en (%d, %d) herido %s; " % [
							character, case[0], i, p.pixel_x() - x, p.xsp, p.on_object,
							p.pixel_x(), p.pixel_y(), p.hurt]
					break
		_close(scene)
	return true if errors == "" else errors


func test_la_cinta_inferior_del_acto_2_no_empuja() -> Variant:
	var scene := _open(ACT_2)
	var level: Level = scene.level
	var p: Player = scene.player
	_place(level, p, 13544, 2384 - 6 - p.height_radius - 4)
	for i in 30:
		level.tick()
	var x := p.pixel_x()
	for i in 10:
		level.tick()
	var result: Variant = true if p.on_object and p.pixel_x() == x \
			else "apoyado %s, se movió %d" % [p.on_object, p.pixel_x() - x]
	_close(scene)
	return result


## Primera posición alrededor de la rueda en la que tocan justo esos sensores.
static func _find_contact(wheel: ZoneObject, p: Player, wanted: Array) -> bool:
	for dy in range(-90, 91):
		for dx in range(-90, 91):
			p.set_pixel_position(wheel.x + dx, wheel.y + dy)
			var ok := true
			for sensor: String in ["bottom", "left_edge", "right_edge", "left", "right", "top"]:
				# Los sensores que la fila no nombra pueden tocar solo si no
				# hacen ganar a una fila anterior.
				if wanted.has(sensor) != wheel.touches(p, sensor):
					ok = false
					break
			if ok:
				return true
	return false


func test_cada_rueda_lanza_con_la_velocidad_de_su_sensor() -> Variant:
	# [sensores que tocan, vx, vy]: tablas de la guía §2.
	var tables := {
		"spinwheelleft": [[["bottom", "right_edge"], -7, 5], [["bottom", "left_edge"], -5, -8],
				[["bottom"], -8, -2], [["left"], -2, -11], [["top", "right"], 3, 5],
				[["top"], 7, 0]],
		"spinwheelright": [[["bottom", "right_edge"], 5, -8], [["bottom", "left_edge"], 7, 5],
				[["bottom"], 8, -2], [["right"], 2, -11], [["top"], -7, 0]],
	}
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_1, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var wheels := {"spinwheelleft": _named(level, WHEEL, "spinwheelleft", 11232),
				"spinwheelright": _named(level, WHEEL, "spinwheelright", 12069)}
		for name: String in tables:
			var wheel: ZoneObject = wheels[name]
			wheel.loaded = true
			for row: Array in tables[name]:
				wheel.reset_spawn()
				_place(level, p, wheel.x, wheel.y - 200)
				if not _find_contact(wheel, p, row[0]):
					# Con LeftBig o RightBig el cuerpo puede tocar otro sensor más.
					errors += "%s %s: sin contacto %s; " % [character, name, row[0]]
					continue
				p.jumping = true
				wheel.step(level)
				if p.xsp != row[1] * PX or p.ysp != row[2] * PX or p.grounded \
						or p.jumping or not p.rolling:
					errors += "%s %s %s: (%d, %d) bola %s; " % [character, name, row[0],
							p.xsp / PX, p.ysp / PX, p.rolling]
		_close(scene)
	return true if errors == "" else errors


func test_la_rueda_espera_20_ticks_suena_y_se_reinicia() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var wheel := _named(level, WHEEL, "spinwheelright", 12069)
	wheel.loaded = true
	var sounds: Array = []
	level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var launches: Array = []
	for i in 41:
		_place(level, p, wheel.x, wheel.y - 58 - p.height_radius + 1)
		wheel.step(level)
		if p.xsp != 0:
			launches.append(i)
	var errors := ""
	if launches != [0, 20, 40]:
		errors += "lanza en los ticks %s; " % str(launches)
	if sounds != ["Launched", "Launched", "Launched"]:
		errors += "sonidos %s; " % str(sounds)
	level._respawn(p)
	if wheel.call("cooldown_of", p) != 0:
		errors += "el enfriamiento sobrevive a la reaparición; "
	_close(scene)
	return true if errors == "" else errors


func test_la_rueda_de_suelo_acelera_una_vez_por_contacto() -> Variant:
	var scene := _open(ACT_2)
	var level: Level = scene.level
	var p: Player = scene.player
	var wheel := _named(level, WHEEL, "spinwheelright 2", 3258)
	wheel.loaded = true
	var errors := ""
	_place(level, p, wheel.x, wheel.y - 58 - p.height_radius + 1)
	p.grounded = true
	p.gsp = 2 * PX
	var speeds: Array = []
	for i in 3:
		wheel.step(level)
		speeds.append(p.gsp / PX)
	if speeds != [14, 14, 14] or p.xsp != p.gsp:
		errors += "velocidades %s; " % str(speeds)
	# En pendiente no actúa.
	p.gsp = 2 * PX
	p.ground_angle = 0xF0
	wheel.step(level)
	if p.gsp != 2 * PX:
		errors += "acelera en pendiente; "
	_close(scene)
	return true if errors == "" else errors


func test_el_suelo_por_angulo_se_anda_sin_despegarse() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var input := Helpers.hold(false, false, 40)
		var scene := _open(ACT_1, character, input)
		var level: Level = scene.level
		var p: Player = scene.player
		var shared: LevelCollisionMap = level.collision_map
		_place(level, p, 6056, 448 - p.height_radius - 4)
		for i in 40:
			level.tick()
		p.input_source = Helpers.hold(true, false, 200)
		var airborne := 0
		var on_board := 0
		for i in 200:
			level.tick()
			if not p.grounded:
				airborne += 1
			if p.pixel_x() > 6090 and p.pixel_x() < 6180 and p.grounded:
				var board: ZoneObject = _named(level, GROUND, "anglethroughground", 6160)
				var gap: int = p.pixel_y() + p.height_radius - int(board.call("surface_y", p.pixel_x()))
				if absi(gap) <= 6:
					on_board += 1
			if p.pixel_x() > 6230:
				break
		if airborne > 0 or on_board == 0 or p.pixel_x() <= 6230:
			errors += "%s: %d ticks en el aire, %d sobre el tablón, x %d; " % [character,
					airborne, on_board, p.pixel_x()]
		if level.collision_map == shared or shared.get_cell(0, 6128 >> 4, 432 >> 4) != null:
			errors += "%s: modifica el mapa compartido; " % character
		_close(scene)
	return true if errors == "" else errors


static func _solid_at(level: Level, x: int, y: int) -> bool:
	return level.collision_map.get_cell_at(0, x, y) != null


func test_el_suelo_se_atraviesa_segun_el_angulo() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var board := _named(level, GROUND, "anglethroughground", 6160)
	var slope := _named(level, GROUND, "Active 69", 4267)
	var errors := ""
	var run := func(grounded: bool, angle: int, ysp: int, at: Vector2i) -> Array:
		p.set_pixel_position(at.x, at.y)
		p.grounded = grounded
		p.ground_angle = angle
		p.ysp = ysp
		for o: ZoneObject in _objects(level, GROUND):
			o.step(level)
		return [_solid_at(level, 6128, 445), _solid_at(level, 4300, 1060)]
	var far := Vector2i(100, 100)
	var inside := Vector2i(6128, 440)
	# [suelo, ángulo, ysp, posición, tablón sólido, Active 69 sólido]
	var steps := [
		[true, 0, 0, far, true, true],
		[true, 0xF0, 0, far, true, false],
		[true, 0, 0, far, true, false],
		[false, 0, -1, far, true, false],
		[false, 0, 0, far, true, true],
		[true, 0xC0, 0, far, false, false],
		[false, 0, -1, far, false, false],
		[false, 0, 0x100, inside, false, true],
		[false, 0, 0x100, far, true, true],
		[true, 0x40, 0, far, true, false],
		[true, 0xC0, 0, far, false, false],
		[true, 0, 0, far, true, false],
	]
	for i in steps.size():
		var s: Array = steps[i]
		var got: Array = run.call(s[0], s[1], s[2], s[3])
		if got != [s[4], s[5]]:
			errors += "paso %d: %s; " % [i, got]
	run.call(true, 0xC0, 0, far)
	level._respawn(p)
	if board.call("is_through", p) or slope.call("is_through", p):
		errors += "la bandera sobrevive a la reaparición; "
	# Con dos jugadores el suelo sigue mientras uno lo necesite.
	var other := level.add_player(InputSource.new(), far.x, far.y)
	other.grounded = true
	other.ground_angle = 0
	var both: Array = run.call(true, 0xC0, 0, far)
	if not both[0] or not board.call("is_through", p) or board.call("is_through", other):
		errors += "dos jugadores: %s; " % str(both)
	_close(scene)
	return true if errors == "" else errors


func test_en_el_acto_2_active_69_no_hace_nada() -> Variant:
	var scene := _open(ACT_2)
	var level: Level = scene.level
	var shared: LevelCollisionMap = level.collision_map
	var slope := _named(level, GROUND, "Active 69", 6918)
	slope.step(level)
	var result: Variant = true if level.collision_map == shared else "cambia el terreno"
	_close(scene)
	return result
