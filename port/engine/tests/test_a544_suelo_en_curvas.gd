extends RefCounted
## A544: tres correcciones del suelo (docs/giros-360.md): un objeto que hace
## rodar en una pared, la diagonal exacta de 45° y el aterrizaje en una cuesta
## empinada. Las situaciones reales salen de tools/giros/alcanzables.gd (traza):
## el estado es el del tick anterior al fallo.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a485_giros_360.gd")
const LOOP_INTERIOR := preload("res://levels/peak_panic/act_2/loop_interior.gd")
const TUBE := preload("res://levels/wood_works/act_2/objects/curved_tube.gd")
const WW_RULES := preload("res://levels/wood_works/common/wood_works_rules.gd")
const WW2_LAYOUT :="res://assets/wood_works/layout/act2.json"
const FF1_COLLISION := "res://assets/final_fall/collision/act1.json"

const TICKS := 10
## Por debajo, Sonic ya no se agarra a una pared (como en A485).
const GRIP := 0x2D0
const LAYER_A := LevelCollisionMap.Layer.A
const LAYER_B := LevelCollisionMap.Layer.B
## Hacia los pies en cada modo del suelo.
const DOWN := {0x00: Vector2i(0, 1), 0x40: Vector2i(-1, 0), 0x80: Vector2i(0, -1),
		0xC0: Vector2i(1, 0)}


static func _character(map: LevelCollisionMap, id: int) -> Player:
	var p := H.make_player(map, InputSource.new())
	p.character = CharacterFactory.create(id)
	p.set_stand_radii()
	p.set_pixel_position(500, 500)
	return p


## Punto de la superficie: el centro más el radio hacia los pies.
static func _feet(p: Player, down: Vector2i) -> Vector2i:
	return Vector2i(p.pixel_x(), p.pixel_y()) + down * p.height_radius


func test_el_objeto_hace_rodar_pegado_a_la_superficie() -> Variant:
	var map := H.flat_floor_map()
	var errors := ""
	for id: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		for angle: int in DOWN:
			for grounded: bool in [true, false]:
				for on_surface: bool in [true, false]:
					var p := _character(map, id)
					p.ground_angle = angle
					p.grounded = grounded
					# En el aire, y con el rodar normal, el centro solo baja.
					var down: Vector2i = DOWN[angle] if on_surface and grounded else DOWN[0]
					var before := _feet(p, down)
					var center := Vector2i(p.pixel_x(), p.pixel_y())
					var shift := p.roll_y_shift()
					if on_surface:
						PlayerRoll.start_rolling_on_surface(p)
					else:
						PlayerRoll.start_rolling(p)
					var moved := Vector2i(p.pixel_x(), p.pixel_y()) - center
					if not p.rolling or _feet(p, down) != before or moved != down * shift:
						errors += "personaje %d, ángulo %d, suelo %s, objeto %s: movió %s; " % [
								id, angle, grounded, on_surface, moved]
					p.free()
	return true if errors == "" else errors


func test_el_tunel_de_rodar_usa_la_superficie() -> Variant:
	var p := _character(H.flat_floor_map(), C.CHARACTER_SONIC)
	p.ground_angle = C.ANGLE_QUADRANT_MASK
	p.grounded = true
	PlayerRoll.enter_roll_tunnel(p)
	var moved := Vector2i(p.pixel_x() - 500, p.pixel_y() - 500)
	var expected := Vector2i(p.roll_y_shift(), 0)
	p.free()
	return true if moved == expected else "movió %s (se espera %s)" % [moved, expected]


## Sigue TICKS ticks: ni se suelta ni se frena. Con landing, primero aterriza.
static func _follow(level: Level, p: Player, where: String, landing: bool) -> String:
	var landed := not landing
	for i in TICKS + 1:
		level.tick()
		landed = landed or p.grounded
		if landed and (not p.grounded or absi(p.gsp) < GRIP):
			return "%s, tick %d: suelo %s, gsp %d en %d,%d; " % [
					where, i, p.grounded, p.gsp, p.pixel_x(), p.pixel_y()]
	return "" if landed else where + ": no aterriza; "


## at, en subpíxeles.
static func _resume(level: Level, p: Player, at: Vector2i, speed: Vector2i, gsp: int,
		angle: int, layer: int) -> void:
	p.set_pixel_position(at.x >> C.SUBPIXEL_SHIFT, at.y >> C.SUBPIXEL_SHIFT)
	p.x_sub = at.x
	p.y_sub = at.y
	p.xsp = speed.x
	p.ysp = speed.y
	p.gsp = gsp
	p.ground_angle = angle
	p.collision_layer_index = layer
	p.facing_left = speed.x < 0
	level.camera.set_target(p)
	level.camera.reset_to_target()


## Wood Works 2 solo con su colisión y sus tubos curvos (montar la escena entera
## tarda casi todo lo que puede durar este archivo).
static func _level_with_tubes() -> Level:
	var level: Level = T._make_level(T.ACTS["wood_works 2"])
	level.zone = WW_RULES.new(2)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WW2_LAYOUT))
	level.zone_objects.append_array(TUBE.claim(layout["objects"], {}))
	return level


## Wood Works 2, tubo curvo sobre la pared izquierda (ángulo 86).
func test_el_tubo_no_despega_de_la_pared() -> Variant:
	var level := _level_with_tubes()
	var pilot := T.Pilot.new()
	pilot.dir = -1
	var p := level.add_player(pilot, 7023, 2059)
	p.invincible = true
	p.grounded = true
	_resume(level, p, Vector2i(1797960, 527329), Vector2i(566, -948), -1107, 86, LAYER_B)
	var errors := _follow(level, p, "WW2", false)
	if not p.rolling:
		errors += "el tubo no le hizo rodar"
	level.free()
	return true if errors == "" else errors


## Peak Panic 1, lomo con ángulo exacto de 160.
func test_la_diagonal_exacta_no_suelta() -> Variant:
	var level: Level = T._make_level(T.ACTS["peak_panic 1"])
	var pilot := T.Pilot.new()
	pilot.dir = 1
	var p := level.add_player(pilot, 7677, 1257)
	p.invincible = true
	p.grounded = true
	_resume(level, p, Vector2i(1965458, 321794), Vector2i(-750, -1461), 1640, 160, LAYER_A)
	var errors := _follow(level, p, "PP1", false)
	level.free()
	return true if errors == "" else errors


## Peak Panic 2, dos aterrizajes rápidos en la cuesta del giro.
func test_el_aterrizaje_en_la_cuesta_no_para() -> Variant:
	var level: Level = T._make_level(T.ACTS["peak_panic 2"])
	LOOP_INTERIOR.apply(level.collision_map)
	var cases := [
		[Vector2i(4515328, 1147792), Vector2i(3584, 1568), LAYER_B, false],
		[Vector2i(4520212, 1146104), Vector2i(4054, 1456), LAYER_A, true],
	]
	var errors := ""
	for case: Array in cases:
		var pilot := T.Pilot.new()
		pilot.dir = 1
		var p := level.add_player(pilot, case[0].x, case[0].y)
		p.invincible = true
		p.grounded = false
		if case[3]:
			p.rolling = true
			p.set_roll_radii()
		_resume(level, p, case[0], case[1], case[1].x, 0, case[2])
		errors += _follow(level, p, "PP2 capa %d" % case[2], true)
		level.remove_player(p)
		p.free()
	level.free()
	return true if errors == "" else errors


func test_la_punta_de_una_rampa_de_45_lanza_igual() -> Variant:
	var map := LevelCollisionMap.create(64, 16)
	H.add_ramp_45(map, 5, 14)
	var level := Level.new()
	level.load_map(map)
	var pilot := T.Pilot.new()
	pilot.dir = 1
	var p := level.add_player(pilot, 200, 116)
	p.grounded = true
	_resume(level, p, Vector2i(200, 116) * 256, Vector2i(1448, -1448), 2048, 224, LAYER_A)
	var got := []
	for i in 20:
		level.tick()
		if not p.grounded:
			got = [i, p.pixel_x(), p.pixel_y(), p.xsp, p.ysp, p.gsp, p.ground_angle]
			break
	level.free()
	# Lo mismo que daba el motor antes de probar el segundo cuadrante.
	var expected := [5, 232, 74, 1350, -1351, 1910, 0]
	return true if got == expected else "sale con %s (se espera %s)" % [got, expected]


func test_aterrizar_delante_de_un_muro_para() -> Variant:
	var map := H.flat_floor_map()
	map.fill_rect(20, 0, 2, 10, map.add_tile(TileCollision.make_full()))
	var level := Level.new()
	level.load_map(map)
	var p := level.add_player(T.Pilot.new(), 280, 136)
	p.grounded = false
	_resume(level, p, Vector2i(280, 136) * 256, Vector2i(0x1000, 0x400), 0x1000, 0, LAYER_A)
	var landed := false
	for i in TICKS:
		level.tick()
		landed = landed or p.grounded
	var got := [landed, p.gsp, p.pixel_x() < 320, p.ground_angle]
	level.free()
	return true if got == [true, 0, true, 0] else "[suelo, gsp, antes del muro, ángulo] = %s" % [got]


static func _runs(map: LevelCollisionMap, at: Vector2i, layer: int, angle: int) -> bool:
	var p := H.make_player(map, InputSource.new())
	p.collision_layer_index = layer
	p.set_pixel_position(at.x, at.y)
	var yes := PlayerSurface.runnable(p, angle)
	p.free()
	return yes


func test_el_bulto_se_decide_con_las_muestras_vecinas() -> Variant:
	var pp2 := LevelCollisionMap.load_json(T.ACTS["peak_panic 2"])
	LOOP_INTERIOR.apply(pp2)
	var ff1 := LevelCollisionMap.load_json(FF1_COLLISION)
	var errors := ""
	for spot: Array in [[Vector2i(17652, 4484), LAYER_B, 206], [Vector2i(17664, 4464), LAYER_A, 216]]:
		if not _runs(pp2, spot[0], spot[1], spot[2]):
			errors += "la cuesta de %s no se puede correr; " % spot[0]
	for layer: int in [LAYER_A, LAYER_B]:
		# Un píxel más arriba es donde contar ceros en los extremos la aceptaba.
		for y: int in [5835, 5836]:
			for angle in 256:
				if PlayerSurface.is_steep(angle) and _runs(pp2, Vector2i(16347, y), layer, angle):
					errors += "la esquina de PP2 (y %d) vale con %d; " % [y, angle]
		for angle: int in [C.ANGLE_RIGHT_ANGLE, C.ANGLE_QUADRANT_MASK]:
			if _runs(ff1, Vector2i(5600, 1261), layer, angle):
				errors += "la pared de FF1 vale con %d; " % angle
	return true if errors == "" else errors
