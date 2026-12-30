extends RefCounted
## A483: en el suelo, el borde inferior de la tabla dibujada queda apoyado en la
## pendiente. Se miden los píxeles dibujados contra la recta del suelo; la
## posición del jugador sale de sus sensores, no del animador. Aquí el jugador
## queda fuera del mapa: se mide el apoyo por el ángulo del centro, sin suelo bajo
## los extremos; el apoyo sobre el terreno está en test_a495.

const H := preload("res://engine/tests/helpers.gd")

const DEGREES: Array[int] = [4, 10, 18, 26, 34, 45, 54]
const POSES: Array[int] = [PlayerBoard.POSE_FLAT, PlayerBoard.POSE_DOWN,
		PlayerBoard.POSE_STEEP, PlayerBoard.POSE_UP]
const TOLERANCE := 2.0
## Columnas de cada extremo que no cuentan: la punta curvada de la tabla.
const TIP_COLUMNS := 2
## Punto por el que pasa el suelo.
const ORIGIN := Vector2(300, 300)


## Jugador montado y apoyado en una recta de ángulo units, como lo dejan los
## sensores: verticales hasta 45 grados y horizontales por encima.
static func _rider(units: int, pose: int) -> Player:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.board.riding = true
	p.board.pose = pose
	p.ground_angle = units & 0xFF
	p.grounded = true
	var slope := tan(units * TAU / 256.0)
	var reach := p.height_radius + 1
	var side := p.width_radius
	var x := int(ORIGIN.x)
	var y := int(ORIGIN.y)
	if absi(units) <= 32:
		var top := minf(slope * -side, slope * side)
		y = roundi(ORIGIN.y + top - reach)
	else:
		var near := (y - side - ORIGIN.y) / slope
		var far := (y + side - ORIGIN.y) / slope
		if units > 0:
			x = roundi(ORIGIN.x + maxf(near, far) + reach)
		else:
			x = roundi(ORIGIN.x + minf(near, far) - reach)
	p.set_pixel_position(x, y)
	return p


## Distancia de cada columna del borde dibujado al suelo, sobre su normal:
## positiva hundida, negativa en el aire.
static func _gaps(p: Player, a: PlayerAnimator, units: int) -> Array[float]:
	var d := a.current_direction()
	var image := d.textures[a.frame].get_image()
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	var normal := Vector2.DOWN.rotated(units * TAU / 256.0)
	var gaps: Array[float] = []
	for column in range(used.position.x + TIP_COLUMNS, used.end.x - TIP_COLUMNS):
		for row in range(used.end.y - 1, used.position.y - 1, -1):
			if image.get_pixel(column, row).a == 0.0:
				continue
			var local := Vector2(column + 0.5, row + 1) + a.sprite.offset
			var point := Vector2(p.pixel_x(), p.pixel_y()) + a.sprite.position \
					+ local.rotated(a.sprite.rotation)
			gaps.append((point - ORIGIN).dot(normal))
			break
	return gaps


## [mayor hueco o hundimiento, el más cercano al suelo] en valor absoluto.
static func _measure(degrees: int, pose: int, classic: bool) -> Vector2:
	var units := roundi(degrees * 256.0 / 360.0)
	var p := _rider(units, pose)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	a.tick()
	var worst := 0.0
	var nearest := INF
	for gap in _gaps(p, a, units):
		worst = maxf(worst, absf(gap))
		nearest = minf(nearest, absf(gap))
	p.free()
	return Vector2(worst, nearest)


func test_la_tabla_queda_paralela_en_cada_cuesta() -> Variant:
	var bad: Array = []
	for degrees in DEGREES:
		for signed: int in [degrees, -degrees]:
			for pose in POSES:
				var worst := _measure(signed, pose, false).x
				if worst > TOLERANCE:
					bad.append("%d grados pose %d: %.1f px" % [signed, pose, worst])
	return true if bad.is_empty() else str(bad)


## En clásico la tabla también gira para acoplarse a la pendiente (A540).
func test_en_clasico_apoya_sin_girar() -> Variant:
	var bad: Array = []
	for degrees in DEGREES:
		for signed: int in [degrees, -degrees]:
			for pose in POSES:
				var worst := _measure(signed, pose, true).x
				if worst > TOLERANCE:
					bad.append("%d grados pose %d: %.1f px" % [signed, pose, worst])
	var pc := _rider(32, PlayerBoard.POSE_FLAT)
	var ac := pc.get_node("Animator") as PlayerAnimator
	ac.classic_rotation = true
	ac.tick()
	var ps := _rider(32, PlayerBoard.POSE_FLAT)
	var as_ := ps.get_node("Animator") as PlayerAnimator
	as_.classic_rotation = false
	as_.tick()
	if ac.sprite.rotation != as_.sprite.rotation or ac.sprite.position != as_.sprite.position:
		bad.append("clásico (%f, %s) != suave (%f, %s)" % [
			ac.sprite.rotation, ac.sprite.position, as_.sprite.rotation, as_.sprite.position
		])
	pc.free()
	ps.free()
	return true if bad.is_empty() else str(bad)


## En llano, en el aire y en el truco, como antes: sin giro y con el pie de la
## imagen (foot_line).
func test_llano_aire_y_truco_no_cambian() -> Variant:
	var bad: Array = []
	for case: Array in [[PlayerBoard.POSE_FLAT, true, 0], [PlayerBoard.POSE_UP, false, 0],
			[PlayerBoard.POSE_DOWN, false, 32], [PlayerBoard.POSE_TRICK, true, 32],
			[PlayerBoard.POSE_TRICK, false, 0]]:
		var p := _rider(case[2], case[0])
		p.grounded = case[1]
		var a := p.get_node("Animator") as PlayerAnimator
		a.tick()
		var line := PlayerAnimator.foot_line(a.current_direction())
		var want := Vector2(0, p.height_radius + 1 - line)
		if a.sprite.rotation != 0.0 or a.sprite.position != want:
			bad.append("%s: giro %f, posición %s, esperada %s" % [case, a.sprite.rotation,
					a.sprite.position, want])
		p.free()
	return true if bad.is_empty() else str(bad)
