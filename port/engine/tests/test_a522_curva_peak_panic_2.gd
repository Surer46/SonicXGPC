extends RefCounted
## A522: Peak Panic 2, curva de banda fina en (17787, 4543). Con el paso de 4 px
## de TrackFollow el sensor de empuje tomaba la curva por un muro, paraba a Sonic
## y lo soltaba.

const T := preload("res://engine/tests/test_a485_giros_360.gd")

const LAYER := 1
## Puntos de la rampa que sube hasta la curva, hacia la derecha.
const STARTS: Array[Vector2i] = [Vector2i(17650, 4626), Vector2i(17675, 4612),
		Vector2i(17700, 4600), Vector2i(17725, 4590)]
const SPEED_MIN := 1500
const SPEED_MAX := 4096
const SPEED_STEP := 32
## Por debajo, soltarse en la subida es lo normal (Player_SlopeRepel y margen).
const SLOW_GSP := 700
## Aquí ya pasó el cambio de 227 a 192: va por la pared.
const WALL_Y := 4524
const WALL_ANGLE := 192
const SETTLE_TICKS := 25
const RUN_TICKS := 90
## Sueltas de otra causa, anterior a la curva: el paso normal ya lo deja hundido
## en la pared desde (17787, 4558) y TrackFollow no llega a actuar (A522 en
## docs/DECISIONES.md). [inicio, gsp de salida]
const KNOWN := [[Vector2i(17650, 4626), 2428], [Vector2i(17675, 4612), 2396],
		[Vector2i(17725, 4590), 2332]]


func test_nadie_se_suelta_en_la_curva() -> Variant:
	var level: Level = T._make_level(T.ACTS["peak_panic 2"])
	var bad := []
	var arrived := 0
	for from: Vector2i in STARTS:
		for rolling: bool in [false, true]:
			for gsp in range(SPEED_MIN, SPEED_MAX + 1, SPEED_STEP):
				var pilot = T.Pilot.new()
				var p := level.add_player(pilot, from.x, from.y)
				p.invincible = true
				p.collision_layer_index = LAYER
				level.camera.set_target(p)
				level.camera.reset_to_target()
				for i in SETTLE_TICKS:
					level.tick()
					if p.grounded:
						break
				pilot.dir = 1
				p.gsp = gsp
				p.xsp = gsp
				if rolling:
					p.rolling = true
					p.set_roll_radii()
				for i in RUN_TICKS:
					var before: int = p.gsp
					level.tick()
					if not p.grounded:
						if before >= SLOW_GSP and not [from, gsp] in KNOWN:
							bad.append("%s gsp %d %s: se suelta en (%d, %d)" % [from, gsp,
									"rodando" if rolling else "corriendo", p.pixel_x(), p.pixel_y()])
						break
					if p.pixel_y() <= WALL_Y and p.ground_angle == WALL_ANGLE:
						arrived += 1
						break
					if p.gsp < SLOW_GSP:
						break
				level.remove_player(p)
	level.free()
	if arrived == 0:
		return "nadie llega a la pared"
	return true if bad.is_empty() else "%d sueltas\n%s" % [bad.size(), "\n".join(bad.slice(0, 8))]
