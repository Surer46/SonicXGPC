extends RefCounted
## A363: en ANIMATION = CLASSIC, Sonic no se inclina 45° y se endereza en un par
## de fotogramas al cruzar deprisa una loma corta.

const ACT := "res://levels/final_fall/act_%d/final_fall_%d.tscn"
## Acto, x, y, capa y velocidad de lomas donde el dibujo daba el tirón.
const HILLS := [
	[1, 1048, 2020, 0, 2300], [1, 8580, 1914, 1, -1505], [1, 8508, 1886, 1, -2583],
	[1, 10850, 1290, 0, 2265], [2, 6045, 1112, 0, -2572], [2, 5998, 1086, 0, 2310],
	[2, 2639, 1134, 1, -2321],
]
const MIN_POSE_TICKS := 8


func test_no_vuelve_a_la_postura_anterior_enseguida() -> Variant:
	for act_index: int in [1, 2]:
		var act: Node = load(ACT % [act_index, act_index]).instantiate()
		act.setup(Vector2i(384, 240), true, ReplayInput.new())
		for hill: Array in HILLS:
			if hill[0] == act_index:
				var error := _run(act.player, hill)
				if error != "":
					act.free()
					return error
		act.free()
	return true


## Un ángulo suelto de un tick, como el del borde de una plataforma.
func test_un_bache_muestra_como_mucho_una_postura() -> Variant:
	var p := Player.new()
	p.grounded = true
	p.gsp = 0x900
	var tilt := ClassicTilt.new()
	tilt.update(p)
	var changes := 0
	var last := tilt.sector
	for t in 40:
		p.ground_angle = 0x14 if t % 6 < 3 else 0
		if tilt.update(p) != last:
			last = tilt.sector
			changes += 1
	p.free()
	return true if changes == 0 else "un bache suave cambia la postura %d veces" % changes


## En un loop a toda velocidad la postura no se queda atrás más de 90°.
func test_loop_rapido_sigue_el_suelo() -> Variant:
	var p := Player.new()
	p.grounded = true
	p.gsp = 0xF00
	var tilt := ClassicTilt.new()
	var worst := 0
	for t in 64:
		p.ground_angle = (t * 10) & 0xFF
		tilt.update(p)
		worst = maxi(worst, ClassicTilt._distance(p.ground_angle, tilt.sector))
	p.free()
	return true if worst <= ClassicTilt.SECTOR_BIAS + ClassicTilt.MARGIN else "atraso de %d" % worst


func _run(p: Player, hill: Array) -> String:
	var speed: int = hill[4]
	var y: int = hill[2] - 60
	PlayerHealth.respawn(p, hill[1], y)
	p.collision_layer_index = hill[3]
	while not PlayerTerrain.solid_at(p, hill[1], y):
		y += 1
	p.set_pixel_position(hill[1], y - 20)
	p.grounded = true
	p.xsp = speed
	p.gsp = speed
	var src := ReplayInput.new()
	p.input_source = src
	var tilt := ClassicTilt.new()
	var previous := -1
	var changed_at := -MIN_POSE_TICKS
	for t in 60:
		src.frames = [InputState.make(speed < 0, speed > 0)] as Array[InputState]
		src.cursor = 0
		p.step()
		var before := tilt.sector
		if tilt.update(p) == before:
			continue
		if tilt.sector == previous and t - changed_at < MIN_POSE_TICKS:
			return "acto %d, x %d: vuelve a la postura %d en %d ticks" % [hill[0], p.pixel_x(), previous, t - changed_at]
		previous = before
		changed_at = t
	return ""
