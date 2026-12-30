extends RefCounted
## A531 (estudio): el seguimiento del suelo del original (eventos de Peak Panic 1,
## #489 a #539) sobre la colisión del port, con las velocidades y constantes del
## motor. No toca port/: es una herramienta de comparación.
##
## Orden del original en cada fotograma, en el suelo:
##   1. avanza el paso entero por la tangente (#489);
##   2. mientras un sensor lateral toque, retrocede 1 px (#492-#494);
##   3. hasta 15 px hacia el suelo y hasta 15 px hacia fuera (#517-#521);
##   4. ángulo con dos sensores a -7 y +7 px que bajan de 1 en 1, solo si tocan
##      los dos sensores de borde (#525, #531, #532);
##   5. sin suelo 1 px bajo los pies, al aire (#539).
## Del motor: aceleración, fricción, pendiente, soltarse por lento (slope_repel,
## en lugar de #536) y cambiadores de capa.
##
## HIPÓTESIS (las imágenes de los sensores no están exportadas): los laterales y
## los de ángulo son puntos; los de suelo (borde, "¿hay suelo?" y pendientes)
## son tramos, porque con puntos la rotación salta píxeles y Sonic se suelta en
## cualquier cuesta. Su medida es edge_half. Las alturas
## del original se miden desde sus pies (13 px bajo el centro) y aquí desde los
## del port (height_radius). Ángulos enteros de 0 a 255, como el resto del motor.
## General_AngleChanger_* (#526) no se porta: en los seis actos estudiados son
## plantillas sin colocar (unused_template).

const C = preload("res://engine/physics_constants.gd")

const SIDE_X := 11
## El sensor lateral está 2 px sobre el centro: 15 px sobre sus pies.
const SIDE_ABOVE_FEET := 15
const ANGLE_X := 7
## El de ángulo baja hasta 20 px desde el centro: 7 px más allá de los pies.
const ANGLE_PAST_FEET := 7
const EDGE_X := 8
## Player_SensorSlopes está a 24 px del centro: 11 px bajo los pies.
const SLOPE_REACH := 11
const MOVE_MAX := 15

## Medio alto de los sensores de borde y de suelo, en píxeles (HIPÓTESIS; la
## medida cambia mucho el resultado, así que se puede variar). 0 = puntos.
static var edge_half := 2


## Variante MEJORADA (mismas velocidades y constantes), sin objetos que fuercen
## el ángulo ni casos por coordenada:
##   - avanza en subpasos de 4 px como mucho, y en cada uno ajusta y mide;
##   - el ajuste busca la superficie hasta 10 px bajo los pies (1 px en el
##     original), y si el centro no la ve usa los dos puntos de ±7 px;
##   - los sensores son puntos (no depende de la hipótesis edge_half);
##   - el ángulo solo cambia si las dos sondas tocan superficie desde fuera y el
##     giro por subpaso no pasa de 45°;
##   - en pared y techo no cuenta el terreno de un solo sentido;
##   - el sensor lateral solo mira hacia donde se avanza, después de ajustar el
##     ángulo, y para en seco.
const SUBSTEP := 4 * 256
const GRIP_REACH := 10
const TURN_MAX := 0x20


static func step_improved(p: Player, input: InputState) -> void:
	_speeds(p, input)
	PlayerGround.traction(p)
	if p.rolling:
		p.xsp = clampi(p.xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
	p.level_bound()
	var rest := p.gsp
	if p.rolling:
		rest = clampi(rest, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
	var n := maxi(1, ceili(absi(rest) / float(SUBSTEP)))
	for i in n:
		var part := rest / (n - i)
		rest -= part
		p.x_sub += (part * MdTrig.cos_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
		p.y_sub += (part * MdTrig.sin_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
		if not _snap(p):
			p.grounded = false
			break
		_measure(p)
		_snap(p)
		# La pared, con el ángulo ya al día: si no, el fondo de un valle da en el
		# sensor lateral todavía inclinado y cuenta como pared.
		if part != 0 and _push_back(p, signi(part)):
			p.gsp = 0
			p.xsp = 0
			p.ysp = 0
			break
	PlayerGround.slope_repel(p)
	PlayerTerrain.layer_switchers(p)


static func _push_back(p: Player, dir: int) -> bool:
	var hit := false
	for i in SUBSTEP / C.SUBPIXELS_PER_PIXEL + 1:
		if not _side(p, SIDE_X * dir):
			break
		hit = true
		p.x_sub -= MdTrig.cos_md(p.ground_angle) * dir
		p.y_sub -= MdTrig.sin_md(p.ground_angle) * dir
	return hit


static func _ground(p: Player, a: int, b: int) -> bool:
	var s := MdTrig.sin_md(p.ground_angle)
	var c := MdTrig.cos_md(p.ground_angle)
	var top := c > 0 and c >= absi(s)
	return solid(p, point(p, p.ground_angle, a, b), absi(s) > absi(c), top)


## Primer b con sólido en la columna a de la caja girada; -1000 si no hay o si la
## sonda ya empieza dentro.
static func _surface(p: Player, a: int) -> int:
	var from := p.height_radius - MOVE_MAX
	if _ground(p, a, from):
		return -1000
	for b in range(from + 1, p.height_radius + GRIP_REACH + 2):
		if _ground(p, a, b):
			return b
	return -1000


## Deja el primer píxel sólido justo bajo los pies. false: no hay suelo.
static func _snap(p: Player) -> bool:
	var b := _surface(p, 0)
	if b == -1000:
		var l := _surface(p, -ANGLE_X)
		var r := _surface(p, ANGLE_X)
		if l != -1000 and r != -1000:
			b = mini(l, r)
		elif _ground(p, 0, p.height_radius - MOVE_MAX):
			b = p.height_radius + 1
			for i in MOVE_MAX:
				if not _ground(p, 0, p.height_radius):
					break
				_nudge(p, -1)
		else:
			return false
	var move := b - (p.height_radius + 1)
	for i in absi(move):
		_nudge(p, signi(move))
	return true


static func _measure(p: Player) -> void:
	var l := _surface(p, -ANGLE_X)
	var r := _surface(p, ANGLE_X)
	if l == -1000 or r == -1000:
		return
	var v := Vector2(2 * ANGLE_X, r - l).rotated(p.ground_angle * TAU / C.ANGLE_FULL_TURN)
	var angle := roundi(v.angle() * C.ANGLE_FULL_TURN / TAU) & 0xFF
	if absi(((angle - p.ground_angle + 0x80) & 0xFF) - 0x80) <= TURN_MAX:
		p.ground_angle = angle


## Un tick en el suelo, con la entrada ya leída.
static func step(p: Player, input: InputState) -> void:
	_speeds(p, input)
	PlayerGround.traction(p)
	if p.rolling:
		p.xsp = clampi(p.xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
	p.level_bound()
	p.x_sub += p.xsp
	p.y_sub += p.ysp
	_walls(p)
	_slopes(p)
	var angle0 := p.ground_angle
	_angle(p)
	# Player_SensorBottomBig: 1 px bajo los pies.
	var under := p.height_radius + 1
	if not _below(p, angle0, under, under + edge_half):
		p.grounded = false
	PlayerGround.slope_repel(p)
	PlayerTerrain.layer_switchers(p)


static func _speeds(p: Player, input: InputState) -> void:
	if p.rolling:
		PlayerRoll.roll_repel(p)
		PlayerRoll.roll_input_friction(p, input)
		PlayerRoll.roll_stop_if_still(p)
		return
	PlayerGround.slope_resist(p)
	if p.move_lock == 0:
		if input.left:
			PlayerGround.move_left(p)
		if input.right:
			PlayerGround.move_right(p)
	if not input.left and not input.right:
		PlayerGround.friction(p)


## Píxel del sensor en (a, b) de la caja girada: a por la tangente, b hacia el
## suelo.
static func point(p: Player, angle: int, a: int, b: int) -> Vector2i:
	var c := MdTrig.cos_md(angle)
	var s := MdTrig.sin_md(angle)
	var half := C.SUBPIXELS_PER_PIXEL / 2
	var x := p.pixel_x() * C.SUBPIXELS_PER_PIXEL + half + a * c - b * s
	var y := p.pixel_y() * C.SUBPIXELS_PER_PIXEL + half + a * s + b * c
	return Vector2i(x >> C.SUBPIXEL_SHIFT, y >> C.SUBPIXEL_SHIFT)


## Sólido del píxel en la capa del jugador. across: se lee por anchos (paredes)
## en lugar de por alturas (suelo y techo), como hacen los sensores del port.
static func solid(p: Player, at: Vector2i, across: bool, top: bool) -> bool:
	var t := p.collision_map.get_cell_at(p.collision_layer_index, at.x, at.y)
	if t == null or (not top and not t.is_solid_all_sides()):
		return false
	var along := (at.x if across else at.y) & C.TILE_MASK
	var h := t.widths[at.y & C.TILE_MASK] if across else t.heights[at.x & C.TILE_MASK]
	if h > 0:
		return along >= C.TILE_SIZE - h
	return along < -h


static func _floor(p: Player, angle: int, a: int, b: int) -> bool:
	var across := absi(MdTrig.sin_md(angle)) > absi(MdTrig.cos_md(angle))
	return solid(p, point(p, angle, a, b), across, true)


static func _side(p: Player, a: int) -> bool:
	var across := absi(MdTrig.cos_md(p.ground_angle)) >= absi(MdTrig.sin_md(p.ground_angle))
	return solid(p, point(p, p.ground_angle, a, p.height_radius - SIDE_ABOVE_FEET), across, false)


static func _walls(p: Player) -> void:
	var c := MdTrig.cos_md(p.ground_angle)
	var s := MdTrig.sin_md(p.ground_angle)
	for i in (absi(p.gsp) >> C.SUBPIXEL_SHIFT) + 1:
		var right := _side(p, SIDE_X)
		var left := _side(p, -SIDE_X)
		if right:
			p.x_sub -= c
			p.y_sub -= s
		if left:
			p.x_sub += c
			p.y_sub += s
		if not right and not left:
			return


## Un píxel por la normal: dir 1 hacia el suelo, -1 hacia fuera.
static func _nudge(p: Player, dir: int) -> void:
	p.x_sub -= MdTrig.sin_md(p.ground_angle) * dir
	p.y_sub += MdTrig.cos_md(p.ground_angle) * dir


static func _slopes(p: Player) -> void:
	var a := p.ground_angle
	for i in MOVE_MAX:
		if _floor(p, a, 0, p.height_radius + 1):
			break
		# Player_SensorSlopes: solo baja si hay suelo cerca.
		var far := p.height_radius + SLOPE_REACH
		if not _below(p, a, p.height_radius + 1 if edge_half > 0 else far, far):
			break
		_nudge(p, 1)
	# Reposo: el píxel de los pies libre y el siguiente sólido.
	for i in MOVE_MAX:
		if not _floor(p, a, 0, p.height_radius):
			break
		_nudge(p, -1)


## Sólido en el centro entre from y to píxeles hacia el suelo.
static func _below(p: Player, angle: int, from: int, to: int) -> bool:
	for y in range(from, to + 1):
		if _floor(p, angle, 0, y):
			return true
	return false


static func _edge(p: Player, a: int) -> bool:
	var feet := p.height_radius + (1 if edge_half == 0 else 0)
	for b in range(feet - edge_half, feet + edge_half + 1):
		if _floor(p, p.ground_angle, a, b):
			return true
	return false


static func _angle(p: Player) -> void:
	if not _edge(p, -EDGE_X) or not _edge(p, EDGE_X):
		return
	var left := _drop(p, -ANGLE_X)
	var right := _drop(p, ANGLE_X)
	var v := Vector2(right - left)
	p.ground_angle = roundi(v.angle() * C.ANGLE_FULL_TURN / TAU) & 0xFF


static func _drop(p: Player, a: int) -> Vector2i:
	var reach := p.height_radius + ANGLE_PAST_FEET
	for b in reach:
		if _floor(p, p.ground_angle, a, b):
			return point(p, p.ground_angle, a, b)
	return point(p, p.ground_angle, a, reach)
