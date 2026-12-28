class_name PlayerSkin
extends RefCounted
## Lo que cada personaje tiene de propio al dibujarse: sus objetos de Fusion y
## qué animación suya responde a cada estado. El estado lo elige PlayerAnimator
## (anim_for, constantes ANIM_*, numeradas como PlayerSkin_Sonic); aquí se
## traduce. Sin estado: una instancia por personaje, compartida (PlayerArt).

## El objeto no dibuja nada en ese estado.
const NO_ANIM := -1

## Solo por el tamaño de celda; las subclases declaran su propio C.
const Grid = preload("res://engine/physics_constants.gd")

## Separación de la recta, en px, hasta la que una columna cuenta como apoyo.
const EDGE_CONTACT := 2.0
## Desnivel máximo, en px, entre el suelo esperado y el hallado bajo la tabla.
const REST_REACH := 32.0
## Una de cada tantas columnas del borde se compara con el suelo.
const REST_SAMPLE_STEP := 2
## Celdas probadas al buscar el suelo de una columna.
const REST_TRIES := 2

## PlayerAnimationData.Direction -> edge_line().
static var _edge_lines := {}
## PlayerAnimationData.Direction -> edge_span().
static var _edge_spans := {}
## PlayerAnimationData.Direction -> puntos del borde de cada imagen.
static var _edge_points := {}

## Objeto Active del cuerpo.
var body_handle := PlayerArt.SONIC_HANDLE
## Objeto Active de las colas; 0 = no tiene.
var tail_handle := 0


## Animación del cuerpo para el estado.
func body_anim(state: int) -> int:
	return state


## Animación de las colas para el estado, o NO_ANIM.
func tail_anim(_state: int) -> int:
	return NO_ANIM


## true si el dibujo se baja o sube para apoyar los pies (A23). Si no, queda
## donde lo pone Fusion.
func aligns_feet(state: int) -> bool:
	return state != PlayerAnimator.ANIM_WALL


## Primera fila libre bajo los pies, en px bajo el hotspot; NO_ANIM = la medida
## de la imagen (PlayerAnimator.foot_line).
func foot_line_override(_state: int) -> int:
	return NO_ANIM


## true si en el suelo el dibujo se apoya por la recta de su borde inferior
## (edge_line), girado hasta quedar paralelo a la pendiente (A483: la tabla).
func rests_on_edge(_state: int) -> bool:
	return false


## Recta del borde inferior opaco, en px desde el hotspot: x = pendiente
## (positiva si baja hacia la derecha), y = altura bajo el hotspot (primera fila
## libre, como foot_line). Ajuste por medianas: no lo mueven las puntas.
static func edge_line(d: PlayerAnimationData.Direction) -> Vector2:
	if _edge_lines.has(d):
		return _edge_lines[d]
	var points: Array[Vector2] = []
	var slopes: Array[float] = []
	for i in d.frame_count():
		var bottom := _bottom_points(d, i)
		var half := bottom.size() / 2
		for k in bottom.size() - half:
			var step := bottom[k + half] - bottom[k]
			slopes.append(step.y / step.x)
		points.append_array(bottom)
	slopes.sort()
	var slope := slopes[slopes.size() / 2]
	var heights: Array[float] = []
	for point in points:
		heights.append(point.y - slope * point.x)
	heights.sort()
	var line := Vector2(slope, heights[heights.size() / 2])
	_edge_lines[d] = line
	return line


## Borde inferior de la imagen, un punto por columna opaca, desde el hotspot.
static func _bottom_points(d: PlayerAnimationData.Direction, index: int) -> Array[Vector2]:
	var image := d.textures[index].get_image()
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	var origin := Vector2(d.hotspots[index])
	var points: Array[Vector2] = []
	for x in range(used.position.x, used.end.x):
		for y in range(used.end.y - 1, used.position.y - 1, -1):
			if image.get_pixel(x, y).a > 0.0:
				points.append(Vector2(x + 0.5, y + 1) - origin)
				break
	return points


## Extremos del tramo que apoya (A495: el largo de la tabla), en px de x desde
## el hotspot: las columnas del borde que no se apartan de edge_line más de
## EDGE_CONTACT. Las puntas curvadas quedan fuera.
static func edge_span(d: PlayerAnimationData.Direction) -> Vector2:
	if _edge_spans.has(d):
		return _edge_spans[d]
	var line := edge_line(d)
	var span := Vector2(INF, -INF)
	for i in d.frame_count():
		for point in _frame_points(d, i):
			if absf(point.y - line.x * point.x - line.y) <= EDGE_CONTACT:
				span = Vector2(minf(span.x, point.x), maxf(span.y, point.x))
	_edge_spans[d] = span
	return span


## Cómo descansa el borde de la imagen sobre el terreno (A495), como una pieza
## rígida: x = giro del dibujo en unidades de ángulo (0..255), (y, z) = posición
## del dibujo desde el centro del jugador. La inclinación es la recta entre el
## suelo de los dos extremos (en un hueco apoya en ambos) y la altura, la más
## baja que no hunde ningún punto (en una cima, toca el más alto). Si un extremo
## no tiene suelo cerca, manda el ángulo del centro. Con classic no gira: solo
## cambia la altura. Solo lee el jugador y el mapa.
static func rest_on_ground(p: Player, d: PlayerAnimationData.Direction, image_index: int,
		classic: bool) -> Vector3:
	var line := edge_line(d)
	var drawn := atan(line.x)
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	var slant := drawn if classic else ground
	var ends := _end_grounds(p, d, slant - drawn, _nominal_offset(p, line, slant))
	var supported := ends.size() == 2
	if supported and not classic:
		# Segunda pasada: la x de los extremos depende del giro.
		slant = (ends[1] - ends[0]).angle()
		var again := _end_grounds(p, d, slant - drawn, _nominal_offset(p, line, slant))
		if again.size() == 2:
			slant = (again[1] - again[0]).angle()
	var units := 0 if classic \
			else roundi((slant - drawn) * PlayerAnimator.ANGLE_FULL / TAU) & PlayerAnimator.ANGLE_MASK
	var turn := units * TAU / PlayerAnimator.ANGLE_FULL
	slant = drawn + turn
	var offset := _nominal_offset(p, line, slant)
	if supported:
		offset.y += _drop(p, _frame_points(d, image_index), offset, turn, slant)
	return Vector3(units, offset.x, offset.y)


## Posición que apoya la recta del borde con solo el ángulo del centro (A483).
static func _nominal_offset(p: Player, line: Vector2, slant: float) -> Vector2:
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	var floor_distance := p.height_radius + PlayerAnimator.FLOOR_GAP \
			+ PlayerAnimator.slope_drop_for(p, p.ground_angle)
	var below := line.y * cos(atan(line.x))  # del hotspot a la recta, sobre su normal
	return Vector2(0, floor_distance * cos(ground - slant) - below).rotated(slant)


## Suelo bajo los dos extremos del tramo que apoya, en el mundo; menos de dos
## si alguno no tiene suelo cerca.
static func _end_grounds(p: Player, d: PlayerAnimationData.Direction, turn: float,
		offset: Vector2) -> Array[Vector2]:
	var line := edge_line(d)
	var span := edge_span(d)
	var center := Vector2(p.pixel_x(), p.pixel_y())
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	var feet := p.height_radius + PlayerAnimator.FLOOR_GAP
	var out: Array[Vector2] = []
	for x: float in [span.x, span.y]:
		var end := Vector2(x, line.x * x + line.y).rotated(turn) + offset
		var surface := _ground_at(p, center.x + end.x, center.y + feet + tan(ground) * end.x)
		if not is_nan(surface):
			out.append(Vector2(center.x + end.x, surface))
	return out


## Cuánto bajar (negativo: subir) en vertical para que ningún punto quede bajo el
## suelo y el más cercano lo toque; 0 si no hay suelo bajo ninguno.
static func _drop(p: Player, points: PackedVector2Array, offset: Vector2, turn: float,
		slant: float) -> float:
	var center := Vector2(p.pixel_x(), p.pixel_y())
	var feet := p.height_radius + PlayerAnimator.FLOOR_GAP
	var best := INF
	for i in points.size():
		if i % REST_SAMPLE_STEP != 0 and i != points.size() - 1:
			continue
		var at := center + points[i].rotated(turn) + offset
		var surface := _ground_at(p, at.x, center.y + feet + tan(slant) * (at.x - center.x))
		if not is_nan(surface):
			best = minf(best, surface - at.y)
	return 0.0 if best == INF else best


## Primera fila sólida de la columna x cerca de la altura near, en la capa del
## jugador; NAN si no hay suelo a menos de REST_REACH.
static func _ground_at(p: Player, x: float, near: float) -> float:
	var column := floori(x)
	var along := floori(near) - Grid.TILE_SIZE / 2
	var angle := [0]
	for attempt in REST_TRIES:
		var distance := TileSensor.find_floor(p.collision_map, p.collision_layer_index, true,
				along, column, Grid.TILE_SIZE, false, true, angle)
		if distance == Grid.TILE_SIZE + Grid.TILE_MASK - (along & Grid.TILE_MASK):
			along += Grid.TILE_SIZE * 2  # nada en esta celda ni en la de abajo
		elif distance < -Grid.TILE_SIZE:
			along -= Grid.TILE_SIZE * 2  # enterrado
		else:
			var surface := along + distance + 1
			return float(surface) if absf(surface - near) <= REST_REACH else NAN
	return NAN


## Borde inferior de una imagen (_bottom_points), guardado: se lee en cada tick.
static func _frame_points(d: PlayerAnimationData.Direction, index: int) -> PackedVector2Array:
	if not _edge_points.has(d):
		var frames: Array[PackedVector2Array] = []
		for i in d.frame_count():
			frames.append(PackedVector2Array(_bottom_points(d, i)))
		_edge_points[d] = frames
	return _edge_points[d][index]


## Imagen que se dibuja en ese estado en lugar de la del ritmo; NO_ANIM = anima.
func fixed_frame(_p: Player, _state: int) -> int:
	return NO_ANIM


## true si el dibujo se arrima a la pared agarrada (CharacterMoves.wall_side).
func hugs_wall(_p: Player, state: int) -> bool:
	return state == PlayerAnimator.ANIM_WALL


## true si se arrima cada imagen por separado; false, todas por la que más sale.
func wall_contact_per_frame() -> bool:
	return false


## Desplazamiento propio del dibujo, en px, además del de los pies y la pared.
func draw_shift(_p: Player, _state: int) -> Vector2i:
	return Vector2i.ZERO


## Objetos cuyas imágenes usa este personaje.
func handles() -> Array[int]:
	var list: Array[int] = [body_handle]
	if tail_handle != 0:
		list.append(tail_handle)
	return list
