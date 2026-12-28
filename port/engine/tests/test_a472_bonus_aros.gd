extends RefCounted
## A472: aros y aro de lanzamiento de las fases de bonus, tick a tick contra
## la guía (docs/eventos/bonus-stages.md, §5.3 y §5.4). Velocidad en centésimas.

const AREA := Rect2i(0, 0, 4000, 2000)
const AT := Vector2i(1000, 900)
const BOX := Rect2i(-8, -40, 16, 80)
const TYPES := {
	"CircleGet": {"shape": "vertical", "needs_horizontal": true, "effect": "speed"},
	"CircleGetA": {"shape": "horizontal", "needs_horizontal": false, "effect": "speed"},
	"CircleGetB": {"shape": "vertical", "needs_horizontal": true, "effect": "speed"},
	"CircleGetC": {"shape": "horizontal", "needs_horizontal": false, "effect": "speed"},
	"CircleGetE": {"shape": "vertical", "needs_horizontal": true, "effect": "launch"},
}


## Jugador ya con control, quieto en 'at'.
static func _flight(degrees := 0, speed := 300, at := AT) -> BonusFlight:
	var f := BonusFlight.new(AREA, at, 6)
	f.ticks = 240
	f.angle_units = f.angle_units_for(degrees)
	f.speed = speed
	return f


static func _hoop(type: String, center := AT) -> BonusHoop:
	return BonusHoop.new(type, TYPES[type], center, BOX)


func test_cada_tipo_en_los_dos_sentidos() -> Variant:
	for type: String in TYPES:
		for degrees: int in [0, 180, 90, 270]:
			var horizontal := degrees == 0 or degrees == 180
			var good: bool = horizontal or not TYPES[type]["needs_horizontal"]
			var f := _flight(degrees)
			var hoop := _hoop(type)
			var launch := BonusLaunch.new()
			var seen: Array = []
			hoop.crossed.connect(func(t: String) -> void: seen.append(t))
			for i in 3:
				hoop.step(f, launch)
			if seen != ([type] if good else []) or hoop.collected != good:
				return "%s a %d: señales %s" % [type, degrees, seen]
			var launches := good and type == "CircleGetE"
			var speed := 900 if launches else (400 if good else 300)
			var anim := BonusFlight.ANIM_BOOST if good else BonusFlight.ANIM_FLY
			if launch.active != launches or f.speed != speed or f.anim != anim:
				return "%s a %d: lanza=%s v=%d anim=%d" % [type, degrees, launch.active,
						f.speed, f.anim]
	return true


func test_velocidad_que_suma_y_tope() -> Variant:
	# [antes, después]
	for pair: Array in [[200, 300], [495, 595], [500, 600], [550, 600], [600, 600], [900, 600]]:
		var f := _flight(0, pair[0])
		_hoop("CircleGet").step(f, BonusLaunch.new())
		if f.speed != pair[1]:
			return "v=%d: queda %d, esperado %d" % [pair[0], f.speed, pair[1]]
	return true


func test_solo_dentro_de_la_caja() -> Variant:
	# Caja del jugador (-14, -14, 28, 28) contra sensor (-8, -40, 16, 80):
	# [desplazamiento del jugador, toca con al menos 1 px de solape]
	for row: Array in [[Vector2i(-21, 0), true], [Vector2i(-22, 0), false],
			[Vector2i(21, 0), true], [Vector2i(22, 0), false],
			[Vector2i(0, -53), true], [Vector2i(0, -54), false],
			[Vector2i(0, 53), true], [Vector2i(0, 54), false]]:
		var hoop := _hoop("CircleGet")
		hoop.step(_flight(0, 300, AT + row[0]), BonusLaunch.new())
		if hoop.collected != row[1]:
			return "en %s: recogido=%s" % [row[0], hoop.collected]
	return true


func test_cuentas_encogido_y_desaparicion() -> Variant:
	var far := _flight(0, 300, Vector2i(2000, 900))
	var launch := BonusLaunch.new()
	var tall := _hoop("CircleGet")
	var wide := _hoop("CircleGetA")
	for i in 45:
		tall.step(far, launch)
		wide.step(far, launch)
	# C = 90: la cuenta 0 está abajo del todo.
	if tall.angle_deg != 90 or not tall.bead_offset(0).is_equal_approx(Vector2(0, 50)):
		return "vertical: C=%d cuenta %s" % [tall.angle_deg, tall.bead_offset(0)]
	if not wide.bead_offset(0).is_equal_approx(Vector2(0, 12.5)):
		return "horizontal: cuenta %s" % wide.bead_offset(0)
	if tall.bead_angle_deg(5) != 270 or tall.radius != 50 or tall.collected:
		return "sin recoger: E=%d D=%d" % [tall.bead_angle_deg(5), tall.radius]
	var hoop := _hoop("CircleGetB")
	var f := _flight()
	var count := [0]
	hoop.crossed.connect(func(_t: String) -> void: count[0] += 1)
	for n in range(1, 46):
		hoop.step(f, launch)
		var fade := clampi((n - 29) * 8, 0, 128)
		if hoop.radius != 50 - 3 * n or hoop.fade != fade or hoop.gone != (n == 45):
			return "tick %d: D=%d fade=%d gone=%s" % [n, hoop.radius, hoop.fade, hoop.gone]
	hoop.step(f, launch)
	if count[0] != 1 or hoop.radius != -85:
		return "desaparecido: señales=%d D=%d" % [count[0], hoop.radius]
	return true


func test_escala_solo_cerca() -> Variant:
	for row: Array in [[Vector2i(240, 200), true], [Vector2i(241, 0), false],
			[Vector2i(0, 201), false]]:
		for type: String in ["CircleGet", "CircleGetA"]:
			var hoop := _hoop(type)
			hoop.step(_flight(90, 0, AT + row[0]), BonusLaunch.new())
			var radians := deg_to_rad(2.0)
			var depth := cos(radians) if type == "CircleGet" else sin(radians)
			var expected: float = 1.0 + depth / 5.0 if row[1] else 1.0
			if absf(hoop.bead_scales[0] - expected) > 0.0001:
				return "%s en %s: escala %f" % [type, row[0], hoop.bead_scales[0]]
	return true


func test_lanzamiento_tick_a_tick() -> Variant:
	for start_deg: int in [30, 150]:
		var f := _flight(start_deg)
		var hoop := _hoop("CircleGetE")
		var launch := BonusLaunch.new()
		var log_: Array = []
		launch.started.connect(func() -> void: log_.append("inicio"))
		launch.finished.connect(func() -> void: log_.append("fin"))
		var heading := 0 if start_deg == 30 else 180
		var side := 1 if start_deg == 30 else -1
		hoop.step(f, launch)
		var x := f.x_sub
		var y := f.y_sub
		var input := InputState.make(true, false, false, true, true, true)
		# v = 9 solo al empezar; después la gasta el rozamiento (0,05, hasta 4).
		var speed := 900
		for n in range(1, 121):
			if n > 1:
				f.step(input)
				x += side * roundi(speed * 256 / 100.0)
				if speed > 400:
					speed -= 5
			launch.step(f)
			if n == 101 and f.speed != 400:
				return "tras 100 ticks de vuelo v=%d" % f.speed
			y -= roundi(sin(deg_to_rad(6.0 * n)) * 512.0)
			var scale := 1.0 if n == 120 else 1.0 + sin(deg_to_rad(3.0 * n)) / 2.0
			if (f.x_sub != x or f.y_sub != y or f.speed != speed or f.angle_degrees() != heading
					or absf(launch.scale - scale) > 0.0001 or launch.active != (n < 120)
					or f.has_control() != (n == 120)):
				return "desde %d, tick %d: (%d, %d)/(%d, %d) v=%d a=%f s=%f" % [start_deg, n,
						f.x_sub, f.y_sub, x, y, f.speed, f.angle_degrees(), launch.scale]
		if log_ != ["inicio", "fin"] or y != AT.y * 256:
			return "señales %s, y=%d" % [log_, y]
		launch.step(f)
		f.step(InputState.make(false, true, false, false))
		if f.speed != 400 or f.angle_degrees() == heading:
			return "no vuelve el control: v=%d a=%f" % [f.speed, f.angle_degrees()]
	return true


func test_lanzamiento_no_se_reinicia_ni_quita_otro_bloqueo() -> Variant:
	var f := _flight()
	var launch := BonusLaunch.new()
	var count := [0]
	launch.started.connect(func() -> void: count[0] += 1)
	launch.start(f)
	launch.step(f)
	launch.start(f)
	if count[0] != 1 or launch.turn_deg != 3:
		return "se reinicia: %d, I=%d" % [count[0], launch.turn_deg]
	f.controls_locked = true
	for i in 119:
		launch.step(f)
	if launch.active or f.has_control():
		return "el fin del lanzamiento quita el bloqueo de la victoria"
	return true


func test_aros_de_una_fase() -> Variant:
	var phase := {"objects": [
		{"object": "BlueOrb", "kind": "blue_orb", "x": 1.0, "y": 2.0},
		{"object": "CircleGetE", "kind": "hoop", "x": 1000.0, "y": 900.0},
		{"object": "CircleGetA", "kind": "hoop", "x": 1200.0, "y": 700.0},
	]}
	var boxes := {"CircleGetE": BOX, "CircleGetA": Rect2i(-40, -8, 80, 16)}
	var hoops := BonusHoop.from_phase(phase, TYPES, boxes)
	if hoops.size() != 2:
		return "aros: %d" % hoops.size()
	if (hoops[0].hoop_type != "CircleGetE" or hoops[0].center != AT
			or hoops[0].sensor_box != BOX or hoops[1].center != Vector2i(1200, 700)
			or hoops[1].sensor_box != boxes["CircleGetA"]):
		return "datos mal leídos"
	return true
