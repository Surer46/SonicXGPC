extends RefCounted
## A495: donde la cuesta empieza o termina, la tabla de nieve no se hunde, no
## queda en el aire y no salta de giro. Recorre en el mapa real de Peak Panic 2
## los cambios de pendiente y mide los píxeles dibujados contra los sólidos.

const RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"

## Cambios de pendiente: cada uno tiene que medirse apoyado a menos de NEAR_X.
const POINTS: Array[int] = [123, 640, 259, 908, 393, 1284, 505, 521, 1516, 1536, 1784]
const NEAR_X := 8
## Cada carrera: [x donde empieza, x donde acaba, y del jugador al empezar].
const CHANGES: Array = [
	[123, 123, 204], [640, 640, 462], [259, 393, 268], [908, 1284, 600],
	[505, 521, 462], [1516, 1536, 1095], [1784, 1784, 1096],
]
const MARGIN := 40
## Carrera previa: se suelta al jugador antes y por encima del tramo.
const RUN_UP := 90
const DROP := 40
const SPEED := 0x300
const MAX_TICKS := 300
## 2 px base de A495 más hasta 1 px del apoyo estable en cuestas rectas (A510).
const TOLERANCE := 3.0
const MAX_TURN_DEG := 12.0


## Píxel sólido por arriba en la capa del jugador.
static func _solid(p: Player, x: float, y: float) -> bool:
	var column := floori(x)
	var row := floori(y)
	var cell := p.collision_map.get_cell_at(p.collision_layer_index, column, row)
	if cell == null:
		return false
	var h := cell.height_at(column & 15)
	return (row & 15) >= 16 - h if h > 0 else (row & 15) < -h


## Primera fila sólida de la columna cerca de y.
static func _surface(p: Player, x: float, y: float) -> float:
	for row in range(floori(y) - 40, floori(y) + 41):
		if _solid(p, x, row) and not _solid(p, x, row - 1):
			return row
	return NAN


## Borde dibujado en el mundo, de izquierda a derecha.
static func _edge(p: Player, a: PlayerAnimator) -> Array[Vector2]:
	var d := a.current_direction()
	var out: Array[Vector2] = []
	for point in BoardRest._bottom_points(d, a.frame):
		out.append(Vector2(p.pixel_x(), p.pixel_y()) + a.sprite.position
				+ point.rotated(a.sprite.rotation))
	return out


## Extremos del tramo que apoya.
static func _ends(p: Player, a: PlayerAnimator) -> Array[Vector2]:
	var d := a.current_direction()
	var line := BoardRest.edge_line(d)
	var span := BoardRest.edge_span(d)
	var out: Array[Vector2] = []
	for x: float in [span.x, span.y]:
		out.append(Vector2(p.pixel_x(), p.pixel_y()) + a.sprite.position
				+ Vector2(x, line.x * x + line.y).rotated(a.sprite.rotation))
	return out


static func _touches(p: Player, point: Vector2) -> bool:
	return _solid(p, point.x, point.y + TOLERANCE)


## Fallos de este cuadro apoyado.
static func _faults(p: Player, a: PlayerAnimator) -> Array[String]:
	var out: Array[String] = []
	if a.classic_rotation and a.sprite.rotation != 0.0:
		out.append("gira en clásico")
	var sunk := 0
	var near := 0
	for point in _edge(p, a):
		if _solid(p, point.x, point.y - TOLERANCE - 0.01):
			sunk += 1
		if _touches(p, point):
			near += 1
	if sunk > 0:
		out.append("hundida en %d columnas" % sunk)
	# Sin girar no puede seguir la cuesta: basta con que no la atraviese.
	if a.classic_rotation:
		return out
	if near == 0:
		out.append("en el aire")
	var ends := _ends(p, a)
	var middle := (ends[0] + ends[1]) / 2.0
	var left := _surface(p, ends[0].x, ends[0].y)
	var right := _surface(p, ends[1].x, ends[1].y)
	var under := _surface(p, middle.x, middle.y)
	# Hueco: el suelo del centro queda bajo la recta que une el de los extremos.
	if under - (left + right) / 2.0 > TOLERANCE \
			and not (_touches(p, ends[0]) and _touches(p, ends[1])):
		out.append("hueco sin apoyar en los dos extremos")
	return out


func test_la_tabla_apoya_en_cada_cambio_de_pendiente() -> Variant:
	return _ride(false)


func test_en_clasico_no_se_hunde_en_los_cambios() -> Variant:
	return _ride(true)


static func _ride(classic: bool) -> Variant:
	var level := Level.new()
	var rules := RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p := level.add_start_player(ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	var bad: Array[String] = []
	var seen: Array[int] = []
	for change: Array in CHANGES:
		p.board.reset()
		p.set_pixel_position(change[0] - RUN_UP, change[2] - DROP)
		p.grounded = false
		p.rolling = false
		p.jumping = false
		p.gsp = 0
		p.xsp = SPEED
		p.ysp = 0
		p.invulnerable_time = 100000
		p.board.mount(p)
		level.camera.reset_to_target()
		var before := NAN
		for tick in MAX_TICKS:
			level.tick()
			a.tick()
			if p.pixel_x() > change[1] + MARGIN:
				break
			if not p.grounded or not p.board.riding or not SonicSkin.BOARD_GROUND_POSES.has(a.anim):
				before = NAN
				continue
			var slant := rad_to_deg(atan(BoardRest.edge_line(a.current_direction()).x)
					+ a.sprite.rotation)
			if p.pixel_x() >= change[0] - MARGIN:
				seen.append(p.pixel_x())
				for fault in _faults(p, a):
					bad.append("(%d,%d) %s" % [p.pixel_x(), p.pixel_y(), fault])
				if not classic and not is_nan(before) and absf(angle_difference(deg_to_rad(before),
						deg_to_rad(slant))) > deg_to_rad(MAX_TURN_DEG):
					bad.append("(%d,%d) salta de %.0f a %.0f grados" % [p.pixel_x(), p.pixel_y(),
							before, slant])
			before = slant
	level.free()
	for point in POINTS:
		if not seen.any(func(x: int) -> bool: return absi(x - point) <= NEAR_X):
			bad.append("ningún cuadro apoyado cerca de x = %d" % point)
	return true if bad.is_empty() else "%d fallos: %s" % [bad.size(), "; ".join(bad.slice(0, 30))]
