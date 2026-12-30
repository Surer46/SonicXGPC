class_name BoardRest
extends RefCounted
## Cómo se apoya en el terreno el borde inferior de un dibujo (A483 / A495: la
## tabla de nieve). Solo lee el jugador y el mapa; PlayerSkin.rests_on_edge dice
## qué poses se apoyan así.

## Solo por el tamaño de celda.
const Grid = preload("res://engine/physics_constants.gd")

## Separación de la recta, en px, hasta la que una columna cuenta como apoyo.
const EDGE_CONTACT := 2.0
## Salto vertical máximo, en px, entre columnas seguidas del mismo tramo del borde.
const EDGE_BREAK_PX := 4.0
## Desnivel máximo, en px, entre el suelo esperado y el hallado bajo la tabla.
const REST_REACH := 32.0
## Una de cada tantas columnas del borde se compara con el suelo.
const REST_SAMPLE_STEP := 2
## Celdas probadas al buscar el suelo de una columna.
const REST_TRIES := 2
## Mitad del tramo horizontal, en px, usado para medir la cuesta del terreno (A521).
const SLOPE_HALF_SPAN := 16.0
## Puntos sobre el tramo que apoya para medir la fracción de contacto (A540).
const CONTACT_SAMPLES := 21
## Columnas del suelo bajo la tabla usadas para sacar pendientes candidatas (A540).
const FLOOR_CANDIDATE_COUNT := 9
## Penalización por radián de diferencia respecto al ángulo del tick anterior (A540).
const PREV_ANGLE_PENALTY := 0.3
## Paso máximo de giro del borde en unidades de ángulo (8 ≈ 11,25° <= 12°) (A540).
const MAX_TURN_STEP_UNITS := 8
## Margen horizontal de la caché de suelo por llamada, en px desde el centro.
const FLOOR_CACHE_HALF := 48
## Centinela de caché sin consultar (NAN se usa para «sin suelo»).
const FLOOR_CACHE_UNSET := -INF

## PlayerAnimationData.Direction -> edge_line().
static var _edge_lines := {}
## PlayerAnimationData.Direction -> edge_span().
static var _edge_spans := {}
## PlayerAnimationData.Direction -> puntos del borde de cada imagen.
static var _edge_points := {}


## Recta del borde inferior opaco, en px desde el hotspot: x = pendiente
## (positiva si baja hacia la derecha), y = altura bajo el hotspot (primera fila
## libre, como foot_line). Ajuste por medianas sobre el tramo continuo más largo
## para que las puntas o partes colgantes sobre una tabla empinada no la muevan.
static func edge_line(d: PlayerAnimationData.Direction) -> Vector2:
	if _edge_lines.has(d):
		return _edge_lines[d]
	var points: Array[Vector2] = []
	var slopes: Array[float] = []
	for i in d.frame_count():
		var seg := _longest_segment(_bottom_points(d, i))
		var half := seg.size() / 2
		for k in seg.size() - half:
			var step := seg[k + half] - seg[k]
			slopes.append(step.y / step.x)
		points.append_array(seg)
	slopes.sort()
	var slope := slopes[slopes.size() / 2]
	var heights: Array[float] = []
	for point in points:
		heights.append(point.y - slope * point.x)
	heights.sort()
	var line := Vector2(slope, heights[heights.size() / 2])
	_edge_lines[d] = line
	return line


## Tramo continuo más largo del borde inferior (salto vertical <= EDGE_BREAK_PX).
static func _longest_segment(points: Array[Vector2]) -> Array[Vector2]:
	if points.is_empty():
		return points
	var best: Array[Vector2] = []
	var cur: Array[Vector2] = [points[0]]
	for i in range(1, points.size()):
		if absf(points[i].y - points[i - 1].y) > EDGE_BREAK_PX \
				or points[i].x - points[i - 1].x > 1.5:
			if cur.size() > best.size():
				best = cur
			cur = [points[i]]
		else:
			cur.append(points[i])
	if cur.size() > best.size():
		best = cur
	return best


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


## Cómo descansa el borde de la imagen sobre el terreno (A495 / A540), como una
## pieza rígida: x = giro del dibujo en unidades de ángulo (0..255), (y, z) =
## posición del dibujo desde el centro del jugador. Elige entre pocas
## inclinaciones candidatas (la anterior, la del centro y las cuestas del piso
## bajo la tabla) la que deja más tramo del borde a EDGE_CONTACT px o menos del
## suelo sin hundir ningún punto, con preferencia por prev_slant. El paso entre
## caras se limita a MAX_TURN_STEP_UNITS por tick. Solo lee el jugador y el mapa.
static func rest_on_ground(p: Player, d: PlayerAnimationData.Direction, image_index: int,
		prev_slant := NAN) -> Vector3:
	var line := edge_line(d)
	var span := edge_span(d)
	var drawn := atan(line.x)
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	var points := _frame_points(d, image_index)
	var cache := _new_floor_cache(p, ground)
	var best_units := _angle_to_units(ground - drawn)
	var best_score := -INF
	var best_frac := 0.0
	var candidates := _candidate_units(p, line, span, drawn, ground, prev_slant, cache)
	for units: int in candidates:
		var res := _evaluate_units(p, line, span, drawn, points, units, prev_slant, cache)
		if res.x > best_score:
			best_score = res.x
			best_frac = res.y
			best_units = units
	# Refino fino alrededor del mejor candidato si no cubre casi todo.
	if best_frac < 0.9:
		var deltas: Array[int] = [-1, 1]
		if best_frac < 0.5:
			deltas.assign([-8, -6, -4, -2, -1, 1, 2, 4, 6, 8])
		for delta: int in deltas:
			var units := (best_units + delta) & PlayerAnimator.ANGLE_MASK
			var res := _evaluate_units(p, line, span, drawn, points, units, prev_slant, cache)
			if res.x > best_score:
				best_score = res.x
				best_units = units
	# Limita el giro del borde en el mundo entre ticks seguidos y recalcula
	# el apoyo para no hundir ningún punto durante el paso entre caras.
	if not is_nan(prev_slant):
		var target_slant := drawn + best_units * TAU / PlayerAnimator.ANGLE_FULL
		var delta_units := angle_difference(prev_slant, target_slant) \
				* PlayerAnimator.ANGLE_FULL / TAU
		if absf(delta_units) > MAX_TURN_STEP_UNITS:
			var step := signf(delta_units) * MAX_TURN_STEP_UNITS
			var clamped_slant := prev_slant + step * TAU / PlayerAnimator.ANGLE_FULL
			best_units = _angle_to_units(clamped_slant - drawn)
	var turn := best_units * TAU / PlayerAnimator.ANGLE_FULL
	var slant := drawn + turn
	var offset := _nominal_offset(p, line, slant)
	offset.y += _drop_cached(p, points, offset, turn, cache)
	var final_pos := _place_and_contact(p, line, span, offset, turn, cache)
	return Vector3(best_units, final_pos.x, final_pos.y)


## Evalúa una inclinación candidata: x = puntuación con preferencia por
## prev_slant, y = fracción de contacto (0..1).
static func _evaluate_units(p: Player, line: Vector2, span: Vector2, drawn: float,
		points: PackedVector2Array, units: int, prev_slant: float,
		cache: Dictionary) -> Vector2:
	var turn := units * TAU / PlayerAnimator.ANGLE_FULL
	var slant := drawn + turn
	var offset := _nominal_offset(p, line, slant)
	offset.y += _drop_cached(p, points, offset, turn, cache)
	var placed := _place_and_contact(p, line, span, offset, turn, cache)
	var penalty := 0.0 if is_nan(prev_slant) \
			else PREV_ANGLE_PENALTY * absf(angle_difference(slant, prev_slant))
	return Vector2(placed.z - penalty, placed.z)


static func _angle_to_units(radians: float) -> int:
	return roundi(radians * PlayerAnimator.ANGLE_FULL / TAU) & PlayerAnimator.ANGLE_MASK


## Posición que apoya la recta del borde con solo el ángulo del centro (A483).
static func _nominal_offset(p: Player, line: Vector2, slant: float) -> Vector2:
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	var floor_distance := p.height_radius + PlayerAnimator.FLOOR_GAP \
			+ PlayerAnimator.slope_drop_for(p, p.ground_angle)
	var below := line.y * cos(atan(line.x))  # del hotspot a la recta, sobre su normal
	return Vector2(0, floor_distance * cos(ground - slant) - below).rotated(slant)


## Caché de suelo por columna entera alrededor del jugador para evaluar todas
## las inclinaciones candidatas sin repetir búsquedas en el mapa.
static func _new_floor_cache(p: Player, ground: float) -> Dictionary:
	var heights := PackedFloat32Array()
	heights.resize(FLOOR_CACHE_HALF * 2 + 1)
	heights.fill(FLOOR_CACHE_UNSET)
	return {
		"cx": floori(p.pixel_x()),
		"cy": float(p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP),
		"tan_g": tan(ground) if absf(cos(ground)) >= 0.01 else 0.0,
		"heights": heights,
	}


static func _cached_ground(p: Player, cache: Dictionary, x: float) -> float:
	var col := floori(x)
	var cx: int = cache["cx"]
	var idx := col - cx + FLOOR_CACHE_HALF
	var heights: PackedFloat32Array = cache["heights"]
	if idx >= 0 and idx < heights.size():
		var cached := heights[idx]
		if cached != FLOOR_CACHE_UNSET:
			return cached
		var near: float = float(cache["cy"]) + float(cache["tan_g"]) * (x - float(cx))
		var value := _ground_at(p, x, near)
		heights[idx] = value
		return value
	var near_out: float = float(cache["cy"]) + float(cache["tan_g"]) * (x - float(cx))
	return _ground_at(p, x, near_out)


## Pocas inclinaciones candidatas (sin repetir el mismo ángulo entero):
## el ángulo del centro, el anterior y las cuestas del piso bajo la tabla.
static func _candidate_units(p: Player, line: Vector2, span: Vector2, drawn: float,
		ground: float, prev_slant: float, cache: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var seen := {}
	if not is_nan(prev_slant):
		var up := _angle_to_units(prev_slant - drawn)
		seen[up] = true
		out.append(up)
	var ug := _angle_to_units(ground - drawn)
	if not seen.has(ug):
		seen[ug] = true
		out.append(ug)
	# Muestras de suelo sobre la proyección horizontal nominal de la tabla.
	var offset := _nominal_offset(p, line, ground)
	var turn := ground - drawn
	var cx := float(p.pixel_x())
	var samples: Array[Vector2] = []
	for i in FLOOR_CANDIDATE_COUNT:
		var x := lerpf(span.x + 1.0, span.y - 1.0, float(i) / float(FLOOR_CANDIDATE_COUNT - 1))
		var wx := cx + Vector2(x, line.x * x + line.y).rotated(turn).x + offset.x
		var sy := _cached_ground(p, cache, wx)
		if not is_nan(sy):
			samples.append(Vector2(wx, sy))
	if samples.size() >= 2:
		var last := samples.size() - 1
		var mid := last / 2
		var pairs: Array[Vector2i] = [Vector2i(0, last)]
		if mid > 0:
			pairs.append(Vector2i(0, mid))
		if mid < last:
			pairs.append(Vector2i(mid, last))
		var step := maxi(1, last / 4)
		for i in range(last - step + 1):
			pairs.append(Vector2i(i, i + step))
		for pair: Vector2i in pairs:
			var u := _angle_to_units((samples[pair.y] - samples[pair.x]).angle() - drawn)
			if not seen.has(u):
				seen[u] = true
				out.append(u)
	return out


## Redondea la posición final, sube lo mínimo en píxeles enteros si el redondeo
## hundió algún punto muestreado bajo el suelo, y devuelve (pos.x, pos.y, frac).
static func _place_and_contact(p: Player, line: Vector2, span: Vector2, offset: Vector2,
		turn: float, cache: Dictionary) -> Vector3:
	var pos := offset.round()
	var cx := float(p.pixel_x())
	var cy := float(p.pixel_y())
	var ct := cos(turn)
	var st := sin(turn)
	var min_clearance := INF
	var clearances := PackedFloat32Array()
	clearances.resize(CONTACT_SAMPLES)
	var valid_count := 0
	var ok := 0
	for k in CONTACT_SAMPLES:
		var x := lerpf(span.x + 1.0, span.y - 1.0, float(k) / float(CONTACT_SAMPLES - 1))
		var y := line.x * x + line.y
		var wx := cx + pos.x + x * ct - y * st
		var wy := cy + pos.y + x * st + y * ct
		var surface := _cached_ground(p, cache, wx)
		if is_nan(surface):
			clearances[k] = NAN
			continue
		var diff := surface - wy
		clearances[k] = diff
		valid_count += 1
		if diff < min_clearance:
			min_clearance = diff
		if absf(diff) <= EDGE_CONTACT:
			ok += 1
	if min_clearance != INF and min_clearance < -0.5:
		var lift := floorf(min_clearance)
		pos.y += lift
		ok = 0
		for k in CONTACT_SAMPLES:
			var diff := clearances[k]
			if not is_nan(diff) and absf(diff - lift) <= EDGE_CONTACT:
				ok += 1
	var frac := 0.0 if valid_count == 0 else float(ok) / float(CONTACT_SAMPLES)
	return Vector3(pos.x, pos.y, frac)


## Cuánto bajar (negativo: subir) en vertical para que ningún punto quede bajo el
## suelo y el más cercano lo toque; 0 si no hay suelo bajo ninguno.
static func _drop_cached(p: Player, points: PackedVector2Array, offset: Vector2, turn: float,
		cache: Dictionary) -> float:
	var center := Vector2(p.pixel_x(), p.pixel_y())
	var best := INF
	for i in points.size():
		if i % REST_SAMPLE_STEP != 0 and i != points.size() - 1:
			continue
		var at := center + points[i].rotated(turn) + offset
		var surface := _cached_ground(p, cache, at.x)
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


## Inclinación del terreno en grados entre el suelo a SLOPE_HALF_SPAN px a cada
## lado del jugador (positiva si baja hacia la derecha); NAN si no hay mapa o
## falta suelo en alguno de los dos lados.
static func ground_slope(p: Player) -> float:
	if p.collision_map == null:
		return NAN
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	if absf(cos(ground)) < 0.01:
		return NAN
	var feet := p.height_radius + PlayerAnimator.FLOOR_GAP
	var cx := float(p.pixel_x())
	var cy := float(p.pixel_y() + feet)
	var dy := tan(ground) * SLOPE_HALF_SPAN
	var left := _ground_at(p, cx - SLOPE_HALF_SPAN, cy - dy)
	var right := _ground_at(p, cx + SLOPE_HALF_SPAN, cy + dy)
	if is_nan(left) or is_nan(right):
		return NAN
	return rad_to_deg(atan2(right - left, SLOPE_HALF_SPAN * 2.0))
