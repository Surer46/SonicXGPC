extends RefCounted
## A552: Peak Panic 2, rueda de madera en (21080, 3909..4162).
## En el original falta la pieza sólida de capa B (Active 12 en las otras ruedas)
## y en su lugar pusieron Active 67 sin calificadores en capa 1 y 3. Al cruzar
## LayerChange_Switch (21097, 4113) Sonic pasaba a capa B y caía en vacío.
## Con la excepción por instancia de la copia de capa 1, debe dar la vuelta y
## salir por el riel de y 4003 hasta la plataforma de x 21350 sin soltarse.

const T := preload("res://engine/tests/test_a485_giros_360.gd")

const START := Vector2i(20960, 3890)
const START_LAYER := 0
const SPEEDS: Array[int] = [8, 10, 12, 14, 16]
const EXIT_X := 21350
const EXIT_MIN_Y := 3970
const EXIT_MAX_Y := 4060
const SETTLE_TICKS := 30
const RUN_TICKS := 220


func test_rueda_de_madera_capa_b_completa() -> Variant:
	var level: Level = T._make_level(T.ACTS["peak_panic 2"])
	if level == null:
		return "no se pudo cargar peak_panic/collision/act2.json"
	var bad: Array[String] = []
	for rolling: bool in [false, true]:
		for px_speed: int in SPEEDS:
			var pilot := T.Pilot.new()
			var p := level.add_player(pilot, START.x, START.y)
			p.invincible = true
			p.collision_layer_index = START_LAYER
			level.camera.set_target(p)
			level.camera.reset_to_target()
			for i in SETTLE_TICKS:
				level.tick()
				if p.grounded:
					break
			var label := "%d px/tick %s" % [px_speed, "rodando" if rolling else "corriendo"]
			if not p.grounded:
				bad.append("%s: no aterrizó en %s" % [label, START])
				level.remove_player(p)
				continue
			pilot.dir = 1
			var gsp := px_speed * 256
			p.gsp = gsp
			p.xsp = gsp
			if rolling:
				p.rolling = true
				p.set_roll_radii()
			var switched_to_b := false
			var exited := false
			var detached := false
			var max_x := p.pixel_x()
			var min_y := p.pixel_y()
			var max_y := p.pixel_y()
			var detail := ""
			for i in RUN_TICKS:
				level.tick()
				max_x = maxi(max_x, p.pixel_x())
				min_y = mini(min_y, p.pixel_y())
				max_y = maxi(max_y, p.pixel_y())
				if p.collision_layer_index == 1:
					switched_to_b = true
				if not p.grounded:
					detached = true
					detail = "se soltó en tick %d pos=(%d,%d) capa=%d gsp=%d ang=%d" % [
						i, p.pixel_x(), p.pixel_y(), p.collision_layer_index, p.gsp, p.ground_angle
					]
					break
				if switched_to_b and p.pixel_x() >= EXIT_X and p.pixel_y() >= EXIT_MIN_Y and p.pixel_y() <= EXIT_MAX_Y:
					exited = true
					break
			if detached:
				bad.append("%s: %s" % [label, detail])
			elif not switched_to_b:
				bad.append("%s: no cambió a capa B (pos=(%d,%d))" % [label, p.pixel_x(), p.pixel_y()])
			elif not exited:
				bad.append("%s: no llegó a x=%d (final=(%d,%d) max_x=%d y=[%d,%d] gsp=%d ang=%d)" % [
					label, EXIT_X, p.pixel_x(), p.pixel_y(), max_x, min_y, max_y, p.gsp, p.ground_angle
				])
			level.remove_player(p)
	level.free()
	return true if bad.is_empty() else "\n".join(bad)
