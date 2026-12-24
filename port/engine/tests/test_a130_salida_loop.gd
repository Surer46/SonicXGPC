extends RefCounted
## A130: al bajar por la izquierda del loop de x = 5268, un sensor a ras de un
## bloque lleno leía 255, el ángulo saltaba a 0x40 y Sonic se hundía en el
## suelo. Los valores salen de la reproducción del encargo y de las posiciones
## de los loops (docs/DECISIONES.md, A30), no de las constantes del motor.

const ACT1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const ACT2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(427, 240)
const PEEL_OUT := 0x0C00
const SPINDASH := 0x0800
## Ticks seguidos con el centro dentro de un sólido para darlo por hundido.
const BURIED_TICKS := 4


func _inside_terrain(p: Player) -> bool:
	var x := p.pixel_x()
	var y := p.pixel_y()
	var cell := p.collision_map.get_cell_at(p.collision_layer_index, x, y)
	if cell == null or not cell.is_solid_all_sides():
		return false
	var h := cell.height_at(x & 15)
	return (h > 0 and (y & 15) >= 16 - h) or (h < 0 and (y & 15) < -h)


## Corre desde `from` a `gsp` manteniendo la dirección. Devuelve {end, buried}.
func _run(scene: PackedScene, from: Vector2i, gsp: int, ticks: int) -> Dictionary:
	var input := ReplayInput.new().add(InputState.make(gsp < 0, gsp > 0), ticks)
	var sc: Node2D = scene.instantiate()
	sc.setup(SCREEN, false, input)
	var p: Player = sc.player
	p.set_pixel_position(from.x, from.y)
	p.gsp = gsp
	sc.level.camera.reset_to_target()
	var run := 0
	var buried := false
	for t in ticks:
		sc.level.tick()
		# Muerto (pinchos, caída) atraviesa el suelo a propósito.
		if p.dead:
			break
		run = run + 1 if _inside_terrain(p) else 0
		buried = buried or run >= BURIED_TICKS
	var end := Vector2i(p.pixel_x(), p.pixel_y())
	sc.free()
	return {"end": end, "buried": buried}


# Los cinco casos que se hundían (acababan cerca de (5717, 1756)).
func test_salen_del_loop_por_la_pendiente() -> Variant:
	var bad: Array = []
	for x0: int in [4964, 5004, 5016, 5028, 5040]:
		var r := _run(ACT1, Vector2i(x0, 1344), PEEL_OUT, 200)
		var end: Vector2i = r["end"]
		if r["buried"] or end.x < 6500 or end.y > 1500:
			bad.append("x0=%d: hundido=%s fin=%s" % [x0, str(r["buried"]), str(end)])
	return true if bad.is_empty() else str(bad)


# Loops del Acto 1 (x = 3512, 5268, 8998) y del Acto 2 (switches en (3094, 1301)
# y (4185, 1412)), en los dos sentidos donde hay carrerilla.
func test_barrido_de_loops_sin_hundirse() -> Variant:
	var bad: Array = []
	# [escena, salida, sentido]
	var starts := [
		[ACT1, Vector2i(3372, 2217), 1],
		[ACT1, Vector2i(5078, 1344), 1],
		[ACT1, Vector2i(5004, 1344), 1],
		[ACT1, Vector2i(8902, 866), 1],
		[ACT1, Vector2i(3900, 2323), -1],
		[ACT1, Vector2i(5700, 1456), -1],
		[ACT1, Vector2i(9450, 978), -1],
		[ACT2, Vector2i(2950, 1475), 1],
		[ACT2, Vector2i(3400, 1586), -1],
		[ACT2, Vector2i(4000, 1585), 1],
		[ACT2, Vector2i(4500, 1697), -1],
	]
	for s: Array in starts:
		for gsp: int in [SPINDASH, 0x0A00, PEEL_OUT, 0x0D00]:
			var r := _run(s[0], s[1], gsp * s[2], 200)
			if r["buried"]:
				bad.append("%s gsp=%d: fin=%s" % [str(s[1]), gsp * s[2], str(r["end"])])
	return true if bad.is_empty() else str(bad)
