extends RefCounted
## A445: tubos, plataforma inclinable y piezas que se mecen de Wood Works, sobre
## los dos actos de verdad (docs/eventos/wood-works-objetos.md §9, §11, §13).

const Helpers := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const TUBE := preload("res://levels/wood_works/act_2/objects/curved_tube.gd")
const TILT := preload("res://levels/wood_works/act_2/objects/tilting_platform.gd")
const BOB := preload("res://levels/wood_works/common/objects/bobbing_pieces.gd")
const WATER := preload("res://levels/wood_works/common/objects/water_triggers.gd")
const CHARACTERS := ["sonic", "tails", "knuckles"]


static func _open(path: String, character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _objects(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == script)


static func _by_id(level: Level, script: Script, id: int) -> ZoneObject:
	for o: ZoneObject in _objects(level, script):
		if o.id == id:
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
	var want := {ACT_1: [17, 0, 0], ACT_2: [8, 18, 1]}
	var errors := ""
	for path: String in want:
		var scene := _open(path)
		var level: Level = scene.level
		var got := [_objects(level, BOB).size(), _objects(level, TILT).size(),
			_objects(level, TUBE).size()]
		if got != want[path]:
			errors += "%s: %s (se espera %s); " % [path.get_file(), got, want[path]]
		for e: Dictionary in level.inert_objects:
			var name := str(e["object"])
			# El `Active 86` de encima del mapa se queda también en la lista.
			if name == "specialplatform" or name.begins_with("tubeupleft") \
					or (name == "Active 86" and int(e["y"]) >= 0) or C.BOB_SIGNS.has(name):
				errors += "%s %d sigue inerte; " % [name, int(e["id"])]
		for tube: ZoneObject in _objects(level, TUBE):
			if tube.pieces.size() != 5 or not tube.visible_parts().is_empty():
				errors += "tubos: %d piezas; " % tube.pieces.size()
		_close(scene)
	return true if errors == "" else errors


func test_las_piezas_oscilan_un_grado_por_tick() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	# id, Y central del layout y amplitud con signo (Active 14, 60 y 88).
	var cases := [[530, 1335, 30], [531, 1335, -30], [232, 498, 50]]
	var errors := ""
	for tick in range(1, 361):
		level.tick()
		for case: Array in cases:
			var o := _by_id(level, BOB, case[0])
			var y: int = case[1] + roundi(cos(deg_to_rad(float(tick % 360))) * case[2])
			if o.y != y:
				errors = "tick %d, id %d: y %d (se espera %d)" % [tick, case[0], o.y, y]
		if errors != "":
			break
	var saw := _by_id(level, BOB, 232)
	level.tick()
	saw.reset_spawn()
	if errors == "" and (saw.y != 498 or saw.phase != 0):
		errors = "al reaparecer queda en y %d, fase %d" % [saw.y, saw.phase]
	_close(scene)
	return true if errors == "" else errors


func test_la_plataforma_movil_lleva_al_jugador() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_1, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var o := _by_id(level, BOB, 530)
		_place(level, p, o.x, o.y - C.BOB_PLATFORM_HALF_H - p.height_radius - 2)
		p.ysp = 0x200
		for i in 120:
			level.tick()
		var want := o.y - C.BOB_PLATFORM_HALF_H - C.PLATFORM_SOLID_EXTRA_D3 - p.height_radius
		if p.standing_on != o or absi(p.pixel_y() - want) > 1:
			errors += "%s: apoyado %s en y %d (se espera %d); " % [character,
				p.standing_on == o, p.pixel_y(), want]
		_close(scene)
	return true if errors == "" else errors


func test_las_sierras_hieren_y_las_barras_no() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		# [acto, id, hiere]
		for case: Array in [[ACT_1, 232, true], [ACT_1, 190, false], [ACT_2, 361, true]]:
			var scene := _open(case[0], character)
			var level: Level = scene.level
			var p: Player = scene.player
			var o := _by_id(level, BOB, case[1])
			o.step(level)
			_place(level, p, o.x, o.y + (80 if not case[2] else 0))
			o.step(level)
			if (p.hurt or p.dead) != case[2]:
				errors += "%s, id %d: herido %s; " % [character, case[1], p.hurt or p.dead]
			_close(scene)
	return true if errors == "" else errors


func test_el_muro_aparece_al_subir_el_agua() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var walls := _objects(level, BOB).filter(func(o: ZoneObject) -> bool:
		return o.is_wall() and not o.wall.is_empty())
	var errors := "" if walls.size() == 1 else "%d cajas de muro; " % walls.size()
	var wall: ZoneObject = walls[0]
	if wall.wall != PackedInt32Array([-215, 960]):
		errors += "muro de %s; " % [wall.wall]
	var water: ZoneObject = _objects(level, WATER)[0]
	# 4 px dentro del borde izquierdo de la caja (medio ancho 33 + 11).
	var x := wall.x - 33 - C.PLATFORM_SOLID_EXTRA_W + 4
	_place(level, p, x, 500)
	wall.step(level)
	if p.pixel_x() != x or wall.visible_parts()[0]["shown"]:
		errors += "antes del agua: x %d; " % p.pixel_x()
	water.touched = true
	_place(level, p, x, 500)
	wall.step(level)
	if p.pixel_x() >= x or not wall.visible_parts()[0]["shown"]:
		errors += "con el agua no frena: x %d; " % p.pixel_x()
	water.reset_spawn()
	wall.reset_spawn()
	wall.step(level)
	if wall.shown:
		errors += "sigue visible al reaparecer; "
	_close(scene)
	return true if errors == "" else errors


## Cae sobre la plataforma 153 con dx = plataforma - jugador.
static func _drop(level: Level, p: Player, plat: ZoneObject, dx: int) -> void:
	plat.reset_spawn()
	_place(level, p, plat.x - dx, plat.y - C.TILT_HALF_H - p.height_radius + 2)
	p.ysp = 0x200
	plat.step(level)


func test_la_plataforma_recibe_el_impulso_y_el_peso() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_2, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var plat := _by_id(level, TILT, 153)
		# dx, B y A (en veinteavos) tras el tick de caída y el siguiente.
		for case: Array in [[30, 99, 99, 99, 198], [-30, -100, -100, -100, -200],
				[10, 59, 59, 60, 119], [0, -1, -1, 0, 0]]:
			_drop(level, p, plat, case[0])
			var got := [plat.spin, plat.tilt]
			plat.step(level)
			got.append_array([plat.spin, plat.tilt])
			if not plat.is_standing(p) or got != case.slice(1):
				errors += "%s dx %d: %s (se espera %s); " % [character, case[0], got, case.slice(1)]
		_drop(level, p, plat, 30)
		plat.step(level)
		# Con A = 9,9 grados el suelo bajo dx = 30 queda 5 px más abajo.
		plat.step(level)
		var y := plat.y + 5 - C.TILT_HALF_H - p.height_radius
		if p.pixel_y() != y:
			errors += "%s: y %d sobre la pendiente (se espera %d); " % [character, p.pixel_y(), y]
		# De canto no hay donde apoyarse.
		plat.tilt = C.TILT_MAX_ANGLE
		plat.step(level)
		if plat.is_standing(p):
			errors += "%s: sigue de pie a 90 grados; " % character
		_close(scene)
	return true if errors == "" else errors


func test_la_plataforma_vuelve_sola_y_se_reinicia() -> Variant:
	var scene := _open(ACT_2)
	var level: Level = scene.level
	var p: Player = scene.player
	var plat := _by_id(level, TILT, 153)
	_drop(level, p, plat, 30)
	plat.step(level)
	_place(level, p, plat.x - 500, plat.y)
	var errors := ""
	plat.step(level)
	if plat.spin != 97 or plat.tilt != 295:
		errors += "primer tick sin peso: B %d, A %d; " % [plat.spin, plat.tilt]
	for i in 600:
		plat.step(level)
		if absi(plat.tilt) > C.TILT_MAX_ANGLE:
			errors += "A %d pasa del tope; " % plat.tilt
			break
	if plat.tilt != 0 or plat.spin != 0:
		errors += "no se equilibra: A %d, B %d; " % [plat.tilt, plat.spin]
	plat.tilt = 200
	if not is_equal_approx(plat.visible_parts()[0]["angle"], 10.0):
		errors += "no dibuja el ángulo; "
	plat.reset_spawn()
	if plat.tilt != 0 or plat.spin != 0:
		errors += "no se reinicia; "
	_close(scene)
	return true if errors == "" else errors


func test_el_tubo_hace_rodar_o_se_atraviesa() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_2, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var tube: ZoneObject = _objects(level, TUBE)[0]
		# [en suelo, ángulo, vx, rueda, se atraviesa]
		for case: Array in [[false, 0, 0x900, false, true], [true, 0, 0x300, true, false],
				[true, 0, 0x200, false, true], [true, 0, -0x900, false, true],
				[true, 240, 0, true, false]]:
			tube.reset_spawn()
			_place(level, p, 2660, 1275 - p.height_radius)
			p.grounded = case[0]
			p.ground_angle = case[1]
			p.xsp = case[2]
			tube.step(level)
			if p.rolling != case[3] or tube.is_through(p) != case[4] \
					or tube.is_solid() == case[4]:
				errors += "%s %s: rueda %s, atraviesa %s, sólido %s; " % [character, case,
					p.rolling, tube.is_through(p), tube.is_solid()]
		tube.reset_spawn()
		if tube.is_through(p):
			errors += "%s: la bandera no se reinicia; " % character
		_close(scene)
	return true if errors == "" else errors


func test_se_sube_por_el_tubo_corriendo() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_2, character)
		var level: Level = scene.level
		var p: Player = scene.player
		_place(level, p, 2560, 1275 - p.height_radius - 8)
		for i in 30:
			level.tick()
		p.gsp = 0x900
		var top := p.pixel_y()
		for i in 60:
			level.tick()
			if p.grounded:
				top = mini(top, p.pixel_y())
		if top > 1050:
			errors += "%s: solo sube hasta y %d; " % [character, top]
		_close(scene)
	return true if errors == "" else errors
