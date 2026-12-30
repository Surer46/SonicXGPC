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
		# 3300 y 3480 se sueltan hacia la pared curva y retocan el tubo arriba.
		# 3000 se suelta moviéndose a la izquierda en el hueco abierto y cae
		# al suelo de abajo (rebota antes en flybot 364 en el Acto 2 real).
		for gsp: int in [3000, 3300, 3480]:
			var scene := T._open(T.ACT_2, character)
			errors += _check_rollback(scene.level, scene.player, gsp, character, gsp >= 3300)
			T._close(scene)
	return true if errors == "" else errors


static func _check_rollback(level: Level, p: Player, gsp: int, character: String,
		must_retouch_slope: bool) -> String:
	var label := "%s gsp %d" % [character, gsp]
	var tube: ZoneObject = T._objects(level, T.TUBE)[0]
	T._place(level, p, START.x, START.y - p.height_radius - 8)
	for i in 30:
		level.tick()
	PlayerRoll.start_rolling_on_surface(p)
	p.gsp = gsp
	var went_air := false
	var retouched := false
	var solid_in_air := false
	var floor_tick := -1
	for i in MAX_TICKS:
		level.tick()
		if not went_air and not p.grounded:
			went_air = true
		if went_air and not p.grounded and not tube.is_through(p):
			solid_in_air = true
		if went_air and not retouched and p.grounded \
				and tube._sensor.touches(RollTunnel.sensor_rect(p)) and p.pixel_y() < 1230:
			retouched = true
		if went_air and p.grounded and p.pixel_y() >= FLOOR_Y and p.move_lock == 0:
			floor_tick = i
			break
	if not went_air:
		return "%s: no se despegó; " % label
	if not solid_in_air:
		return "%s: el tubo dejó de ser sólido en el aire; " % label
	if must_retouch_slope and not retouched:
		return "%s: no retocó el tubo antes del fondo; " % label
	if floor_tick < 0:
		return "%s: no llegó al suelo con control en %d ticks (%d,%d lock %d); " % [
			label, MAX_TICKS, p.pixel_x(), p.pixel_y(), p.move_lock]
	return ""


func test_saltar_dano_muerte_y_salir_apagan_la_marca() -> Variant:
	var scene := T._open(T.ACT_2, "sonic")
	var level: Level = scene.level
	var p: Player = scene.player
	var tube: ZoneObject = T._objects(level, T.TUBE)[0]
	var errors := ""
	# Saltar apaga la marca y atraviesa el tubo, aunque luego jumping vuelva a false.
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.jumping = true
	tube.step(level)
	if not tube.is_through(p) or tube.is_solid():
		errors += "saltar no atraviesa; "
	p.jumping = false
	tube.step(level)
	if not tube.is_through(p):
		errors += "tras saltar volvió a sólido en el aire; "
	# En el aire sin saltar sigue sólido mientras esté dentro de las piezas.
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.jumping = false
	tube.step(level)
	if tube.is_through(p) or not tube.is_solid():
		errors += "sin saltar no siguió sólido; "
	# Daño y muerte apagan la marca.
	p.hurt = true
	tube.step(level)
	p.hurt = false
	tube.step(level)
	if not tube.is_through(p):
		errors += "daño no apagó la marca; "
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.dead = true
	tube.step(level)
	p.dead = false
	tube.step(level)
	if not tube.is_through(p):
		errors += "muerte no apagó la marca; "
	# Salir del rectángulo de las piezas apaga la marca.
	errors += _enter_tube(level, p, tube)
	p.grounded = false
	p.set_pixel_position(2500, 300)
	tube.step(level)
	p.set_pixel_position(2660, 800)
	tube.step(level)
	if not tube.is_through(p):
		errors += "salir de las piezas no apagó la marca; "
	# Pisar suelo ajeno al tubo apaga la marca.
	errors += _enter_tube(level, p, tube)
	p.set_pixel_position(2400, 1255)
	p.grounded = true
	tube.step(level)
	p.grounded = false
	p.set_pixel_position(2660, 800)
	tube.step(level)
	if not tube.is_through(p):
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
	tube.step(level)
	if not tube.is_through(p):
		errors += "lento en llano siguió sólido al caer; "
	T._close(scene)
	return true if errors == "" else errors


static func _enter_tube(level: Level, p: Player, tube: ZoneObject) -> String:
	tube.reset_spawn()
	p.dead = false
	p.hurt = false
	p.jumping = false
	T._place(level, p, 2660, 1275 - p.height_radius)
	p.grounded = true
	p.ground_angle = 240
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
	# p1 entra al tubo; p2 está en el aire fuera.
	T._place(level, p1, 2660, 1275 - p1.height_radius)
	p1.grounded = true
	p1.ground_angle = 240
	p1.xsp = 0x900
	T._place(level, p2, 2660, 800)
	p2.grounded = false
	p2.jumping = false
	tube.step(level)
	var errors := ""
	if tube.is_through(p1) or not tube.is_through(p2) or not tube.is_solid():
		errors += "estado inicial cruzado: p1=%s p2=%s sol=%s; " % [
			tube.is_through(p1), tube.is_through(p2), tube.is_solid()]
	# p1 se suelta sin saltar: sigue sólido para p1, atravesable para p2.
	p1.grounded = false
	p1.jumping = false
	tube.step(level)
	if tube.is_through(p1) or not tube.is_through(p2) or not tube.is_solid():
		errors += "en el aire cruzado: p1=%s p2=%s sol=%s; " % [
			tube.is_through(p1), tube.is_through(p2), tube.is_solid()]
	# Retirar a p1 del nivel libera su marca y deja el tubo no sólido.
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
