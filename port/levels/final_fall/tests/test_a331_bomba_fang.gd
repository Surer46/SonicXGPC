extends RefCounted
## A331: la bomba de Fang explota en el mismo tick con cualquier ancho de pantalla.


func test_explota_igual_en_todas_las_pantallas() -> Variant:
	var ticks: Array[int] = []
	for width: int in [320, 384, 427, 520, 560]:
		var scene := FinalFallAct2SceneFang.new()
		scene.f13_flag0 = true
		var locks := FinalFallAct2SceneCommon.Locks.new()
		@warning_ignore("integer_division")
		var view := Rect2i(9350 - width / 2, 1300, width, 240)
		var tick := 0
		while not scene.f16_exploded and tick < 1000:
			scene.step(null, [], view, locks)
			tick += 1
		if scene.f13_alive:
			return "ancho %d: la nave no se fue" % width
		ticks.append(tick)
	if ticks.any(func(t: int) -> bool: return t != ticks[0]) or ticks[0] >= 1000:
		return "tick de la explosión por ancho: %s" % str(ticks)
	return true
