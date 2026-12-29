extends RefCounted
## A517: en las dos curvas del techo a la pared de Wood Works 1, Sonic no sale
## volando en la esquina de abajo, ni corriendo ni rodando. Las puntas que
## deben lanzar siguen lanzando.

const A := preload("res://engine/tests/test_a485_giros_360.gd")
const A507 := preload("res://engine/tests/test_a507_curvas_cerradas.gd")

const FINAL_FALL_2 := "res://assets/final_fall/collision/act2.json"
const PEAK_PANIC_2 := "res://assets/peak_panic/collision/act2.json"
## Puntas hacia fuera, yendo a la derecha: [mapa, centro, ángulo, capa, gsp,
## rodando, ticks para soltarse]. Una loma de Final Fall 2 (con el paso de 2 px
## en el suelo tardaría 5 ticks) y dos montículos de Peak Panic 2.
const HILLS := [
	[FINAL_FALL_2, Vector2i(4306, 1356), 5, 0, 3078, false, 1],
	[PEAK_PANIC_2, Vector2i(19810, 4304), 0, 1, 2262, true, 20],
	[PEAK_PANIC_2, Vector2i(20324, 4010), 3, 1, 3840, true, 20],
]

## Suelo del que se sale hacia la derecha para subir cada curva.
const STARTS := [Vector2i(4676, 481), Vector2i(6893, 915)]
const SPEED_MIN := 1500
const SPEED_MAX := 4060
const SPEED_STEP := 80
const RUN_TICKS := 200
const CEILING := 0x80
## Margen para dar el ángulo por techo (incluye el de la esquina, 160).
const CEILING_MARGIN := 0x24
## Pasada la esquina, ya en la pared.
const PAST_CORNER := 0xB8
## De las 33 velocidades, las que como poco tienen que pasar la esquina.
const MIN_PASSED := 28


## "techo" si no llega al techo, "" si pasa la esquina pegado, y si no el fallo.
static func _corner(level: Level, at: Vector2i, gsp: int, rolling: bool) -> String:
	var pilot := A.Pilot.new()
	var p := level.add_player(pilot, at.x, at.y)
	p.invincible = true
	level.camera.set_target(p)
	level.camera.reset_to_target()
	for i in A.SETTLE_TICKS:
		level.tick()
		if p.grounded:
			break
	pilot.dir = 0 if rolling else 1
	p.gsp = gsp
	p.xsp = gsp
	p.rolling = rolling
	if rolling:
		p.set_roll_radii()
	var out := "techo"
	var on_ceiling := false
	for i in RUN_TICKS:
		var angle := p.ground_angle
		level.tick()
		if on_ceiling and not p.grounded:
			out = "se suelta en (%d, %d) a %d" % [p.pixel_x(), p.pixel_y(), angle]
			break
		if not p.grounded:
			continue
		if absi(p.ground_angle - CEILING) < CEILING_MARGIN:
			on_ceiling = true
		if on_ceiling and p.ground_angle >= PAST_CORNER:
			out = ""
			break
	level.remove_player(p)
	return out


func test_las_puntas_siguen_lanzando() -> Variant:
	var bad := []
	for h: Array in HILLS:
		var level := A._make_level(h[0])
		var p := A507._place(level, h[1], h[2], h[3], 1, h[4], h[5])
		# _place sube a quien va de pie; aquí el punto ya es su centro.
		p.set_pixel_position(h[1].x, h[1].y)
		for i: int in h[6]:
			level.tick()
			if not p.grounded:
				break
		if p.grounded:
			bad.append("%s %s: sigue pegado en (%d, %d)" % [h[0].get_file(), h[1], p.pixel_x(), p.pixel_y()])
		level.free()
	return true if bad.is_empty() else "\n".join(bad)


func test_la_esquina_del_techo_a_la_pared_no_suelta() -> Variant:
	var bad := []
	var level := A._make_level(A.ACTS["wood_works 1"])
	for at: Vector2i in STARTS:
		for rolling: bool in [false, true]:
			var passed := 0
			var mode := "rodando" if rolling else "corriendo"
			for gsp in range(SPEED_MIN, SPEED_MAX + 1, SPEED_STEP):
				var res := _corner(level, at, gsp, rolling)
				if res == "":
					passed += 1
				elif res != "techo":
					bad.append("%s %s %d: %s" % [at, mode, gsp, res])
			if passed < MIN_PASSED:
				bad.append("%s %s: solo pasan %d" % [at, mode, passed])
	level.free()
	return true if bad.is_empty() else "\n".join(bad)
