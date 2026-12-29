extends RefCounted
## A507: a mucha velocidad Sonic no se suelta ni frena en las curvas cerradas, y
## los muros en ángulo recto, las lomas y las puntas de rampa siguen igual.

const A := preload("res://engine/tests/test_a485_giros_360.gd")
const C := preload("res://engine/physics_constants.gd")

const SPEED_MIN := 1536
const SPEED_MAX := 4096
const SPEED_STEP := 128
## Lo más que pueden quitar en un tick la pendiente y la fricción.
const MAX_LOSS := 128
## Ticks para llegar al final vertical de la curva o al muro.
const CURVE_TICKS := 20
## Margen en el ángulo para dar la curva por subida.
const TURN_MARGIN := 4
## [acto, punto en el suelo al final de la curva, ángulo, capa, sentido, ángulo vertical]
const CURVES := [
	["wood_works 1", Vector2i(1330, 1554), 229, 1, 1, 192],
	["wood_works 1", Vector2i(4357, 1124), 233, 0, 1, 192],
	["wood_works 2", Vector2i(8904, 531), 227, 0, 1, 192],
	["wood_works 2", Vector2i(1365, 706), 19, 1, -1, 64],
]
## Muros en ángulo recto al pie de una cuesta, yendo a la izquierda:
## [acto, punto antes del muro, ángulo, capa]
const WALLS := [
	["wood_works 1", Vector2i(9668, 2345), 11, 1],
	["wood_works 1", Vector2i(7339, 1426), 17, 1],
	["wood_works 2", Vector2i(3515, 1483), 18, 1],
	["peak_panic 2", Vector2i(24957, 5793), 19, 1],
]
## Lo más que se aleja del punto quien frena contra el muro.
const WALL_REACH := 24
## Más despacio el sensor de empuje no llega al muro desde estos puntos y Sonic
## redondea la esquina, como ya hacía antes de A507.
const WALL_SPEED_MIN := 2944
## Lomas de Peak Panic 1: [punto, ángulo, capa, sentido].
const HILLS := [
	[Vector2i(4563, 759), 214, 0, 1],
	[Vector2i(3712, 728), 38, 0, -1],
]
const HILL_SPEED := 3072


## Jugador ya lanzado sobre el suelo en `at` (el centro, rodando).
static func _place(level: Level, at: Vector2i, angle: int, layer: int, dir: int, gsp: int, rolling: bool) -> Player:
	var pilot := A.Pilot.new()
	pilot.dir = dir
	var p := level.add_player(pilot, at.x, at.y)
	p.invincible = true
	p.collision_layer_index = layer
	if rolling:
		p.rolling = true
		p.set_roll_radii()
	else:
		# De pie el centro queda más alto sobre el mismo suelo.
		p.set_pixel_position(at.x, at.y - p.roll_y_shift())
	p.grounded = true
	p.ground_angle = angle
	p.gsp = gsp * dir
	p.xsp = gsp * dir
	level.camera.set_target(p)
	level.camera.reset_to_target()
	return p


static func _mode(rolling: bool) -> String:
	return "rodando" if rolling else "corriendo"


func test_las_curvas_cerradas_no_sueltan_ni_frenan() -> Variant:
	var bad := []
	for c: Array in CURVES:
		var level := A._make_level(A.ACTS[c[0]])
		for rolling: bool in [false, true]:
			for gsp in range(SPEED_MIN, SPEED_MAX + 1, SPEED_STEP):
				var p := _place(level, c[1], c[2], c[3], c[4], gsp, rolling)
				var done := false
				for i in CURVE_TICKS:
					var speed := absi(p.gsp)
					level.tick()
					if not p.grounded or speed - absi(p.gsp) > MAX_LOSS:
						break
					# Ha girado hasta la vertical, o ya la ha pasado.
					var turned: int = PlayerTerrain.sbyte(c[2] - p.ground_angle) * c[4]
					if turned >= PlayerTerrain.sbyte(c[2] - c[5]) * c[4] - TURN_MARGIN:
						done = true
						break
				if not done:
					bad.append("%s %s %s %d: (%d, %d) a %d gsp %d apoyado %s" % [c[0], c[1], _mode(rolling),
							gsp, p.pixel_x(), p.pixel_y(), p.ground_angle, p.gsp, p.grounded])
				level.remove_player(p)
		level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_los_muros_rectos_siguen_frenando() -> Variant:
	var bad := []
	for c: Array in WALLS:
		var level := A._make_level(A.ACTS[c[0]])
		var at: Vector2i = c[1]
		for rolling: bool in [false, true]:
			for gsp in range(WALL_SPEED_MIN, SPEED_MAX + 1, SPEED_STEP):
				var p := _place(level, at, c[2], c[3], -1, gsp, rolling)
				var stopped := false
				for i in CURVE_TICKS:
					level.tick()
					if p.gsp == 0:
						stopped = true
						break
				if not stopped or absi(p.pixel_x() - at.x) > WALL_REACH or at.y - p.pixel_y() > WALL_REACH:
					bad.append("%s %s %s %d: (%d, %d) a %d gsp %d" % [c[0], at, _mode(rolling), gsp,
							p.pixel_x(), p.pixel_y(), p.ground_angle, p.gsp])
				level.remove_player(p)
		level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_una_loma_suave_sigue_lanzando() -> Variant:
	var bad := []
	var level := A._make_level(A.ACTS["peak_panic 1"])
	for h: Array in HILLS:
		for rolling: bool in [false, true]:
			var p := _place(level, h[0], h[1], h[2], h[3], HILL_SPEED, rolling)
			for i in CURVE_TICKS:
				level.tick()
				if not p.grounded:
					break
			if p.grounded or p.gsp == 0:
				bad.append("%s %s: (%d, %d) a %d gsp %d" % [h[0], _mode(rolling), p.pixel_x(), p.pixel_y(),
						p.ground_angle, p.gsp])
			level.remove_player(p)
	level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_la_punta_de_la_rampa_sigue_lanzando() -> Variant:
	var bad := []
	for rolling: bool in [false, true]:
		for gsp: int in [3072, 3584, 4096]:
			var level := A._make_level(A.ACTS["wood_works 1"])
			var p := A._launch(level, A.RAMP_START, 1, gsp, rolling)
			for i in A.RUN_TICKS:
				level.tick()
				if p == null or not p.grounded:
					break
			# A 45 grados sube tanto como avanza.
			if p == null or p.grounded or p.pixel_x() < A.RAMP_X or p.ysp > -gsp / 2:
				bad.append("gsp %d %s: %s" % [gsp, _mode(rolling), "no pisa" if p == null
						else "(%d, %d) v %d, %d" % [p.pixel_x(), p.pixel_y(), p.xsp, p.ysp]])
			level.free()
	return true if bad.is_empty() else "\n".join(bad)
