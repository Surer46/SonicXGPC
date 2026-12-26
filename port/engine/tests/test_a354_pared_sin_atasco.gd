extends RefCounted
## A354: caer pegado a una pared no se atora en su curva ni en un escalón
## escondido en ella (Final Fall).

const C = preload("res://engine/physics_constants.gd")
const ACT := "res://levels/final_fall/act_%d/final_fall_%d.tscn"


## Cae en (x, y) apretando hacia side; devuelve por tick [x, y, suelo, ángulo, gsp, ysp].
static func _fall(p: Player, x: int, y: int, ysp: int, side: int, ticks: int) -> Array:
	PlayerHealth.respawn(p, x, y)
	p.collision_layer_index = 0
	p.grounded = false
	p.xsp = 0
	p.ysp = ysp
	var src := ReplayInput.new()
	src.frames = [] as Array[InputState]
	for i in ticks:
		src.frames.append(InputState.make(side < 0, side > 0, false, false, false, false))
	p.input_source = src
	var log := []
	for i in ticks:
		p.step()
		log.append([p.pixel_x(), p.pixel_y(), p.grounded, p.ground_angle, p.gsp, p.ysp])
	return log


static func _act(n: int) -> Node:
	var act: Node = load(ACT % [n, n]).instantiate()
	act.setup(Vector2i(427, 240), true, ReplayInput.new())
	return act


## Entra en la curva del pie de la pared y la baja sin soltarse ni frenarse.
func test_a354_baja_la_curva_sin_atorarse() -> Variant:
	var act := _act(1)
	var error := ""
	for spot: Array in [[2879, 2205], [4169, 2250]]:
		var landed := false
		for row: Array in _fall(act.player, spot[0], spot[1], 0x280, 1, 60):
			landed = landed or row[2]
			if not landed or PlayerTerrain.round_quadrant(row[3]) == 0 and row[2]:
				if landed:
					break
				continue
			if not row[2]:
				error = "%s: se soltó de la curva en %s" % [spot, row]
			elif absi(row[4]) < 0x280:
				error = "%s: perdió la velocidad en %s" % [spot, row]
			if error != "":
				break
		if not landed:
			error = "%s: nunca tocó la curva" % [spot]
		if error != "":
			break
	act.free()
	return true if error == "" else error


## Un escalón de pocos píxeles en mitad de la pared no es un suelo.
func test_a354_no_se_posa_en_un_escalon_de_la_pared() -> Variant:
	var error := ""
	for spot: Array in [[1, 2883, 2100, 2148], [2, 10091, 1429, 1452]]:
		var act := _act(spot[0])
		for row: Array in _fall(act.player, spot[1], spot[2], 0x300, 1, 40):
			if row[2] and absi(row[1] - spot[3]) <= 4:
				error = "Acto %d: se quedó de pie en la pared, en %s" % [spot[0], row]
				break
		act.free()
		if error != "":
			return error
	return true


## Las piedras del arco sobresalen de verdad: ahí sí se queda de pie.
func test_a354_la_piedra_del_arco_sigue_siendo_suelo() -> Variant:
	var act := _act(1)
	var last: Array = _fall(act.player, 9042, 636, 0x300, 1, 40).back()
	act.free()
	if not last[2] or absi(last[1] - 668) > 2:
		return "no quedó de pie en la piedra: %s" % [last]
	return true
