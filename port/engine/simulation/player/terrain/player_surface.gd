class_name PlayerSurface
extends RefCounted
## A257: forma de la superficie que se tocó al aterrizar en un ángulo empinado.
## El ángulo de la celda no basta (el borde plano de una pared, un matojo o el
## costado de un saliente también lo traen): se mira el terreno real alrededor.
## Solo se consulta al aterrizar en ángulo de pared o techo, nunca en el tick
## normal. No cambia el jugador ni sus ranuras de ángulo.

const C = preload("res://engine/physics_constants.gd")

const _MISS := -1


## True si el ángulo pondría a Sonic en modo pared o techo al aterrizar.
static func is_steep(angle: int) -> bool:
	return ((angle + C.LANDING_STEEP_OFFSET) & 0xFF) >= C.LANDING_STEEP_MASK


## True si en la dirección "abajo" de ese ángulo hay una superficie continua por
## la que se puede correr: cóncava (loops, cuartos de tubo) o una cuesta recta
## que no sea vertical. Una pared vertical recta, un bulto convexo pequeño o un
## borde suelto son pared o techo normales.
##
## A544: el bulto se decide con la media de cada muestra y sus vecinas, porque el
## redondeo a píxeles lleva una sola hasta el tope en una cuesta lisa; con el
## ángulo a 0 el sensor de empuje la tomaba por un muro. En un ángulo exacto de
## pared vale la muestra sola: ahí el saliente es real.
static func runnable(p: Player, angle: int) -> bool:
	if p.collision_map == null:
		return true
	var native := p.collision_map.native_terrain()
	if native != null:
		var out: PackedInt64Array = native.runnable(CosmicBody.pack(p), angle)
		return out[CosmicBody.Field.RESULTADO] != 0
	var cs := MdTrig.cos_md(angle)
	var sn := MdTrig.sin_md(angle)
	var cx := p.pixel_x()
	var cy := p.pixel_y()
	var reach := p.height_radius + C.SURFACE_CAST_EXTRA
	var half := C.SURFACE_HALF_SAMPLES
	var depth := PackedInt32Array()
	depth.resize(half * 2 + 1)
	for i in depth.size():
		depth[i] = _cast(p, cx, cy, cs, sn, (i - half) * C.SURFACE_SAMPLE_STEP, reach)
	# Tramo continuo alrededor del centro (o del sensor de un lado).
	var anchor := _MISS
	for off in [0, C.SURFACE_ANCHOR_SAMPLES, -C.SURFACE_ANCHOR_SAMPLES]:
		if depth[half + off] != _MISS:
			anchor = half + off
			break
	if anchor == _MISS:
		return false
	var a := anchor
	while a > 0 and _continuous(depth, a - 1, a):
		a -= 1
	var b := anchor
	while b < depth.size() - 1 and _continuous(depth, b + 1, b):
		b += 1
	if b - a < C.SURFACE_MIN_SAMPLES:
		return false
	var exact := angle == C.ANGLE_RIGHT_ANGLE or angle == C.ANGLE_QUADRANT_MASK
	var k := C.SURFACE_CONVEX_SPAN
	for i in range(a + k, b - k + 1):
		var bend := _bend(depth, i)
		var bump := bend >= C.SURFACE_CONVEX_BULGE if exact else _is_bump(depth, i, a + k, b - k)
		# Bulto convexo pequeño, o rincón (suelo contra pared) que no es curva.
		if bump or bend <= -C.SURFACE_CORNER_BEND:
			return false
	b -= (b - a) & 1
	# El costado de un tubo trae el ángulo de pared exacto y curva poco; en otro
	# ángulo, una curva tan suave puede ser un diente o un matojo de una pared.
	var bulge := C.SURFACE_TUBE_BULGE if exact else C.SURFACE_CONCAVE_BULGE
	if depth[a] + depth[b] - 2 * depth[(a + b) >> 1] <= -bulge:
		# A354: en una pared recta, la curva tiene que estar en el extremo de abajo;
		# un saliente por encima no hace de ella un suelo.
		var low := b if sn > 0 else a
		return not exact or depth[low] < depth[(a + b) >> 1]
	# Sin curva, un ángulo de pared exacto es pared aunque esté algo inclinada.
	if exact:
		return false
	# Recta: vale si sus extremos no están uno encima del otro. Sin la última
	# muestra de cada lado, que puede caer en la esquina.
	a += 1
	b -= 1
	var xa := (cs * (a - half) * C.SURFACE_SAMPLE_STEP - sn * depth[a]) >> C.SUBPIXEL_SHIFT
	var xb := (cs * (b - half) * C.SURFACE_SAMPLE_STEP - sn * depth[b]) >> C.SUBPIXEL_SHIFT
	var spread := absi(xb - xa)
	# Curvada: basta con que no sea vertical.
	if absi(depth[a] + depth[b] - 2 * depth[(a + b) >> 1]) > C.SURFACE_STRAIGHT_BEND:
		return spread > C.SURFACE_VERTICAL_SPREAD
	# Sin curva, además no puede ser casi vertical: es una pared algo inclinada.
	var ya := (sn * (a - half) * C.SURFACE_SAMPLE_STEP + cs * depth[a]) >> C.SUBPIXEL_SHIFT
	var yb := (sn * (b - half) * C.SURFACE_SAMPLE_STEP + cs * depth[b]) >> C.SUBPIXEL_SHIFT
	return spread * C.SURFACE_WALL_RATIO > absi(yb - ya)


## Segunda diferencia de la profundidad: positiva en un bulto, negativa en un hueco.
static func _bend(depth: PackedInt32Array, i: int) -> int:
	return depth[i - C.SURFACE_CONVEX_SPAN] + depth[i + C.SURFACE_CONVEX_SPAN] - 2 * depth[i]


## Media de la muestra i y sus vecinas dentro de [first, last] (2 o 3; en los
## extremos no se cuentan ceros: eso daba por lisa una esquina redondeada).
static func _is_bump(depth: PackedInt32Array, i: int, first: int, last: int) -> bool:
	var sum := 0
	var count := 0
	for j in range(maxi(i - 1, first), mini(i + 1, last) + 1):
		sum += _bend(depth, j)
		count += 1
	return sum >= C.SURFACE_CONVEX_BULGE * count


static func _continuous(depth: PackedInt32Array, next: int, from: int) -> bool:
	return depth[next] != _MISS and absi(depth[next] - depth[from]) <= C.SURFACE_MAX_STEP


## Píxeles libres desde (centro + tangente * s) hacia "abajo" hasta el sólido;
## _MISS si no lo hay en reach o si el arranque ya está dentro.
static func _cast(p: Player, cx: int, cy: int, cs: int, sn: int, s: int, reach: int) -> int:
	var ox := cs * s
	var oy := sn * s
	for d in reach + 1:
		if PlayerTerrain.solid_at(p, cx + ((ox - sn * d) >> C.SUBPIXEL_SHIFT), cy + ((oy + cs * d) >> C.SUBPIXEL_SHIFT)):
			return _MISS if d == 0 else d
	return _MISS
