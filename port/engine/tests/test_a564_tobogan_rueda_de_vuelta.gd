extends RefCounted
## A564: en los tubos curvos de Wood Works Acto 2, quien pierde velocidad
## subiendo y se despega sin saltar sigue viendo el tubo sólido para rodar de
## vuelta por la madera (wood-works-objetos.md §11).

const C := preload("res://engine/physics_constants.gd")
const T := preload("res://engine/tests/test_a445_tubos.gd")
const START := Vector2i(2560, 1275)
const FLOOR_Y := 1245
const MAX_TICKS := 400


func test_gsp_baja_retoca_tubo_y_llega_al_suelo() -> Variant:
	var errors := ""
	for character: String in T.CHARACTERS:
		for gsp: int in [3000, 3150, 3300, 3480]:
			var scene := T._open(T.ACT_2, character)
			errors += _check_rollback(scene.level, scene.player, gsp, character)
			T._close(scene)
	return true if errors == "" else errors


static func _check_rollback(level: Level, p: Player, gsp: int, character: String) -> String:
	var label := "%s gsp %d" % [character, gsp]
	var tube: ZoneObject = T._objects(level, T.TUBE)[0]
	T._place(level, p, START.x, START.y - p.height_radius - 8)
	p.rings = 50
	for i in 30:
		level.tick()
	PlayerRoll.start_rolling_on_surface(p)
	p.gsp = gsp
	var min_y := p.pixel_y()
	var left_wood := false
	var saw_reverse := false
	var floor_tick := -1
	for i in MAX_TICKS:
		level.tick()
		min_y = mini(min_y, p.pixel_y())
		if not p.grounded:
			left_wood = true
		if p.gsp < 0 and p.pixel_y() < 1200:
			saw_reverse = true
		if p.hurt:
			return "%s: recibió daño en t=%d (%d,%d); " % [label, i, p.pixel_x(), p.pixel_y()]
		if i > 60 and min_y < 1200 and p.grounded and p.pixel_y() >= FLOOR_Y and p.move_lock == 0:
			floor_tick = i
			break
	if min_y >= 700:
		return "%s: no subió al tobogán (min_y=%d); " % [label, min_y]
	if left_wood:
		return "%s: se soltó al aire en vez de rodar de vuelta; " % label
	if not saw_reverse:
		return "%s: no invirtió la marcha dentro del tubo; " % label
	if floor_tick < 0:
		return "%s: no llegó al suelo con control en %d ticks (%d,%d lock %d); " % [
			label, MAX_TICKS, p.pixel_x(), p.pixel_y(), p.move_lock]
	if tube.is_through(p):
		return "%s: el tubo quedó atravesable; " % label
	return ""


func test_saltar_dano_muerte_y_salir_apagan_la_marca() -> Variant:
	var scene := T._open(T.ACT_2, "sonic")
	var level: Level = scene.level
	var p: Player = scene.player
	var tube: ZoneObject = T._objects(level, T.TUBE)[0]
	var errors := ""
	# SlopeRepel dentro del tubo lo devuelve al suelo en dirección contraria.
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.move_lock = 30
	tube.step(level)
	if not p.grounded or p.ground_angle != 240 or p.gsp != -C.SLOPE_REPEL_MIN_SPEED \
			or p.move_lock != 0 or tube.is_through(p) or not tube.is_solid():
		errors += "no revirtió SlopeRepel: g=%s ang=%d gsp=%d lock=%d thr=%s; " % [
			p.grounded, p.ground_angle, p.gsp, p.move_lock, tube.is_through(p)]
	# Saltar apaga la marca y atraviesa el tubo, aunque luego jumping vuelva a false.
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.jumping = true
	p.move_lock = 30
	tube.step(level)
	if p.grounded or not tube.is_through(p) or tube.is_solid():
		errors += "saltar no atraviesa; "
	p.jumping = false
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "tras saltar volvió a pegarse; "
	# Sin move_lock en el aire se atraviesa (sale por la boca u otra razón).
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.move_lock = 0
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "sin move_lock no atravesó; "
	# Daño y muerte apagan la marca.
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.hurt = true
	p.move_lock = 30
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "daño no atravesó; "
	p.hurt = false
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "tras daño volvió a pegarse; "
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.dead = true
	p.move_lock = 30
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "muerte no atravesó; "
	p.dead = false
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "tras muerte volvió a pegarse; "
	# Pisar suelo ajeno al tubo apaga la marca.
	errors += _enter_tube(level, p, tube)
	p.set_pixel_position(2400, 1255)
	p.grounded = true
	tube.step(level)
	p.grounded = false
	p.move_lock = 30
	p.set_pixel_position(2660, 800)
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "suelo ajeno no apagó la marca; "
	# En llano y despacio se cuela y apaga la marca.
	errors += _enter_tube(level, p, tube)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = C.CURVED_TUBE_ROLL_SPEED
	tube.step(level)
	if not tube.is_through(p):
		errors += "lento en llano no se coló; "
	p.grounded = false
	p.move_lock = 30
	tube.step(level)
	if p.grounded or not tube.is_through(p):
		errors += "lento en llano se pegó al caer; "
	T._close(scene)
	return true if errors == "" else errors


static func _enter_tube(level: Level, p: Player, tube: ZoneObject) -> String:
	tube.reset_spawn()
	p.dead = false
	p.hurt = false
	p.jumping = false
	p.move_lock = 0
	T._place(level, p, 2660, 1275 - p.height_radius)
	p.grounded = true
	p.ground_angle = 240
	p.gsp = 0x900
	p.xsp = 0x900
	tube.step(level)
	if tube.is_through(p) or not tube.is_solid():
		return "no entró al tubo; "
	return ""


func test_dos_jugadores_y_limpieza_al_retirar() -> Variant:
	var scene := T._open(T.ACT_2, "sonic")
	var level: Level = scene.level
	var p1: Player = scene.player
	var p2 := Player.new()
	p2.character = CharacterFactory.create(C.CHARACTER_TAILS)
	p2.collision_map = level.collision_map
	p2.input_source = InputSource.new()
	level.players.append(p2)
	var tube: ZoneObject = T._objects(level, T.TUBE)[0]
	tube.reset_spawn()
	# p1 entra al tubo; p2 está en el aire fuera con move_lock.
	T._place(level, p1, 2660, 1275 - p1.height_radius)
	p1.grounded = true
	p1.ground_angle = 240
	p1.gsp = 0x900
	p1.xsp = 0x900
	T._place(level, p2, 2660, 800)
	p2.grounded = false
	p2.jumping = false
	p2.move_lock = 30
	tube.step(level)
	var errors := ""
	if tube.is_through(p1) or not tube.is_through(p2) or not tube.is_solid():
		errors += "estado inicial cruzado: p1=%s p2=%s sol=%s; " % [
			tube.is_through(p1), tube.is_through(p2), tube.is_solid()]
	# p1 recibe SlopeRepel: p1 vuelve al suelo en reversa, p2 sigue en el aire atravesando.
	p1.grounded = false
	p1.jumping = false
	p1.move_lock = 30
	tube.step(level)
	if not p1.grounded or p1.gsp != -C.SLOPE_REPEL_MIN_SPEED or p2.grounded \
			or tube.is_through(p1) or not tube.is_through(p2) or not tube.is_solid():
		errors += "SlopeRepel cruzado: p1g=%s p1gsp=%d p2g=%s p1t=%s p2t=%s sol=%s; " % [
			p1.grounded, p1.gsp, p2.grounded, tube.is_through(p1), tube.is_through(p2), tube.is_solid()]
	# Volver a registrar a p1 y retirarlo del nivel libera su marca y deja el tubo no sólido.
	tube.step(level)
	level.players.erase(p1)
	tube.step(level)
	if not tube._inside.is_empty() or tube.is_solid():
		errors += "no liberó al jugador retirado: inside=%d sol=%s; " % [
			tube._inside.size(), tube.is_solid()]
	level.players.erase(p2)
	p2.free()
	T._close(scene)
	return true if errors == "" else errors


func test_salir_por_la_boca_rapido() -> Variant:
	var errors := ""
	for character: String in T.CHARACTERS:
		for gsp: int in [3840, 4096]:
			var scene := T._open(T.ACT_2, character)
			var level: Level = scene.level
			var p: Player = scene.player
			T._place(level, p, START.x, START.y - p.height_radius - 8)
			for i in 30:
				level.tick()
			PlayerRoll.start_rolling_on_surface(p)
			p.gsp = gsp
			var exited := false
			for i in 180:
				level.tick()
				if p.pixel_x() > 2900 and p.pixel_y() < 700:
					exited = true
					break
			if not exited:
				errors += "%s gsp %d: no salió por la boca (%d,%d); " % [
					character, gsp, p.pixel_x(), p.pixel_y()]
			T._close(scene)
	return true if errors == "" else errors
