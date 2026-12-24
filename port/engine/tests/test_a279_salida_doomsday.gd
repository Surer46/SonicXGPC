extends RefCounted
## Pruebas de A279: al vencer al robot de The Doomsday, Sonic espera 60 ticks,
## baja y avanza a 1 px/tick (ticks 61..120) y a 2 px/tick (desde 121) con
## _approach, no pasa del límite derecho y sale por abajo emitiendo
## victory_exited una sola vez.

const VIEWS: Array[Vector2i] = [
	Vector2i(320, 240),
	Vector2i(426, 240),
	Vector2i(426, 360),
]


static func _make_active_player(start_x_px: int, start_y_px: int) -> FlightPlayer:
	var p := FlightPlayer.new()
	p.state = FlightPlayer.State.ACTIVE
	p.x_sub = start_x_px * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.y_sub = start_y_px * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = 0
	p.ysp_sub = 0
	return p


static func _check_exit_case(label: String, view: Vector2i, start_x_px: int, start_y_px: int, pinned_right: bool) -> String:
	var p := _make_active_player(start_x_px, start_y_px)
	var exited_count := [0]
	p.victory_exited.connect(func() -> void:
		exited_count[0] += 1
	)
	p.trigger_victory()

	var max_x := (view.x - PhysicsConstants.FLIGHT_BOUND_RIGHT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var exit_y := (view.y + PhysicsConstants.FLIGHT_VICTORY_EXIT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var start_x := p.x_sub
	var start_y := p.y_sub
	var prev_y := p.y_sub
	var err := ""
	var exit_tick := -1

	for t in range(1, 601):
		p.tick(view)
		if t <= PhysicsConstants.FLIGHT_VICTORY_WAIT_TICKS:
			if p.x_sub != start_x or p.y_sub != start_y:
				err = "%s tick %d: se movió durante la espera (%d,%d) != (%d,%d)" % [
					label, t, p.x_sub, p.y_sub, start_x, start_y
				]
				break
		if p.y_sub < prev_y:
			err = "%s tick %d: subió (%d -> %d)" % [label, t, prev_y, p.y_sub]
			break
		if p.x_sub > max_x:
			err = "%s tick %d: pasó el límite derecho (%d > %d)" % [label, t, p.x_sub, max_x]
			break
		if pinned_right and p.x_sub != max_x:
			err = "%s tick %d: pegado a la derecha no se mantuvo en %d (x=%d)" % [label, t, max_x, p.x_sub]
			break
		if p.victory_exited_screen:
			if p.y_sub <= exit_y:
				err = "%s tick %d: salió antes de cruzar borde inferior (%d <= %d)" % [label, t, p.y_sub, exit_y]
			elif exited_count[0] != 1:
				err = "%s tick %d: emitió victory_exited %d veces" % [label, t, exited_count[0]]
			exit_tick = t
			break
		prev_y = p.y_sub

	if err == "" and exit_tick < 0:
		err = "%s: no salió por abajo en 600 ticks (y=%d, exit_y=%d)" % [label, p.y_sub, exit_y]

	if err == "":
		for _extra in 10:
			p.tick(view)
		if exited_count[0] != 1:
			err = "%s: tras salir emitió victory_exited %d veces" % [label, exited_count[0]]

	p.free()
	return err


func test_salida_por_abajo_posiciones_y_vistas() -> Variant:
	for view: Vector2i in VIEWS:
		var max_x_px := view.x - PhysicsConstants.FLIGHT_BOUND_RIGHT_MARGIN_PX
		var cases := [
			["arriba", PhysicsConstants.FLIGHT_ENTRY_TARGET_X_PX, PhysicsConstants.FLIGHT_BOUND_TOP_PX, false],
			["centro", PhysicsConstants.FLIGHT_ENTRY_TARGET_X_PX, view.y / 2, false],
			["abajo", PhysicsConstants.FLIGHT_ENTRY_TARGET_X_PX, view.y - PhysicsConstants.FLIGHT_BOUND_BOTTOM_MARGIN_PX, false],
			["derecha", max_x_px, view.y / 2, true],
		]
		for c: Array in cases:
			var label := "%s %dx%d" % [str(c[0]), view.x, view.y]
			var err := _check_exit_case(label, view, int(c[1]), int(c[2]), bool(c[3]))
			if err != "":
				return err
	return true


func test_fases_velocidad_victoria() -> Variant:
	var view := Vector2i(426, 360)
	var p := _make_active_player(PhysicsConstants.FLIGHT_ENTRY_TARGET_X_PX, PhysicsConstants.FLIGHT_BOUND_TOP_PX)
	p.trigger_victory()

	var err := ""
	for t in range(1, 150):
		p.tick(view)
		if t == 60 and (p.xsp_sub != 0 or p.ysp_sub != 0):
			err = "tick 60: velocidad no es 0 (%d, %d)" % [p.xsp_sub, p.ysp_sub]
			break
		if t == 61 and (p.xsp_sub != PhysicsConstants.FLIGHT_ACCEL_X or p.ysp_sub != PhysicsConstants.FLIGHT_ACCEL_Y):
			err = "tick 61: debe acelerar con _approach (%d, %d)" % [p.xsp_sub, p.ysp_sub]
			break
		if t == 120 and (p.xsp_sub != PhysicsConstants.FLIGHT_VICTORY_SLOW_SPEED_SUB or p.ysp_sub != PhysicsConstants.FLIGHT_VICTORY_SLOW_SPEED_SUB):
			err = "tick 120: esperaba velocidad lenta (%d, %d)" % [p.xsp_sub, p.ysp_sub]
			break
		if t == 121 and (
			p.xsp_sub != PhysicsConstants.FLIGHT_VICTORY_SLOW_SPEED_SUB + PhysicsConstants.FLIGHT_ACCEL_X
			or p.ysp_sub != PhysicsConstants.FLIGHT_VICTORY_SLOW_SPEED_SUB + PhysicsConstants.FLIGHT_ACCEL_Y
		):
			err = "tick 121: debe acelerar hacia velocidad rápida (%d, %d)" % [p.xsp_sub, p.ysp_sub]
			break
		if t == 140 and (p.xsp_sub != PhysicsConstants.FLIGHT_VICTORY_FAST_SPEED_SUB or p.ysp_sub != PhysicsConstants.FLIGHT_VICTORY_FAST_SPEED_SUB):
			err = "tick 140: esperaba velocidad rápida (%d, %d)" % [p.xsp_sub, p.ysp_sub]
			break

	p.free()
	return true if err == "" else err
