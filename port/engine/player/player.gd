class_name Player
extends Node2D
## Jugador con física propia por sensores (reglas 6, 6c, 8 de AGENTS.md).
##
## - Posición y velocidades en SUBPÍXELES enteros (1 px = 256).
## - La entrada llega de input_source (regla 6d); nunca de Input.
## - El terreno se lee de collision_map (tablas de altura/ancho por celda, regla 6b).
## - step() avanza exactamente un tick; _physics_process solo lo llama una vez.
## - Sin autoload: puede haber varias instancias a la vez (regla 6c).
##
## Bloque A2: modo suelo en pendientes, salto, aire, paredes, techos y
## aterrizaje. Cada rutina es un port de Sonic 2 (s2disasm, s2.asm) cuyo nombre
## se cita en el comentario; el orden de operaciones es el del original
## (Obj01_MdNormal en suelo, Obj01_MdJump/Obj01_MdAir en el aire).
## Ángulos en unidades Mega Drive (ver engine/math/md_trig.gd).
##
## Fuera de alcance (A3 o después): rodar, spindash, modos de pared/techo,
## SlopeRepel (control lock), aterrizar en techos, Sonic_LevelBound, agua.

const C = preload("res://engine/physics_constants.gd")

## Ranuras de ángulo de los sensores (Primary_Angle / Secondary_Angle de S2).
## Son por jugador (regla 6c): en S2 son RAM global.
const SLOT_PRIMARY := 0
const SLOT_SECONDARY := 1

## Fuente de entrada. Se puede cambiar en tiempo de ejecución.
var input_source: InputSource = null
## Mapa de colisión del nivel.
var collision_map: LevelCollisionMap = null
## Capa de colisión activa (LevelCollisionMap.Layer.A / B).
var collision_layer_index: int = LevelCollisionMap.Layer.A

## Posición del centro, en subpíxeles.
var x_sub := 0
var y_sub := 0
## Velocidad sobre el suelo (ground speed / inertia), en subpíxeles/frame.
var gsp := 0
## Velocidades en X e Y, en subpíxeles/frame.
var xsp := 0
var ysp := 0
## Ángulo del suelo (0..255, unidades Mega Drive; ver MdTrig).
var ground_angle := 0
## false = en el aire (bit 1 de status en S2).
var grounded := true
## En un salto (jumping de S2): habilita el tope al soltar el botón.
var jumping := false
## Empujando una pared (bit 5 de status). Solo informativo (animación).
var pushing := false
## Radios de rodar (bit 2 de status). En A2 solo lo activa el salto.
var rolling := false

var width_radius := C.SONIC_WIDTH_RADIUS
var height_radius := C.SONIC_HEIGHT_RADIUS

## Entrada del último tick (para animación y depuración).
var last_input := InputState.new()
## Ticks simulados.
var frame_count := 0

var _angle_slots := PackedInt32Array([C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT])


func _physics_process(_delta: float) -> void:
	step()


## Coloca el centro del jugador en el píxel (px, py), con subpíxel 0.
func set_pixel_position(px: int, py: int) -> void:
	x_sub = px << C.SUBPIXEL_SHIFT
	y_sub = py << C.SUBPIXEL_SHIFT
	_sync_node_position()


func pixel_x() -> int:
	return x_sub >> C.SUBPIXEL_SHIFT


func pixel_y() -> int:
	return y_sub >> C.SUBPIXEL_SHIFT


## Avanza un tick de física.
func step() -> void:
	var input: InputState = input_source.poll() if input_source != null else InputState.new()
	last_input = input
	if grounded:
		_ground_step(input)
	else:
		_air_step(input)
	_sync_node_position()
	frame_count += 1


# --- Suelo (Obj01_MdNormal) ---------------------------------------------------

## Orden de Obj01_MdNormal: Sonic_Jump (si salta, termina el frame) ->
## Sonic_SlopeResist -> Sonic_Move (MoveLeft, MoveRight, fricción, Traction,
## CheckWallsOnGround) -> ObjectMove -> AnglePos.
func _ground_step(input: InputState) -> void:
	if input.jump_pressed and _jump():
		return
	_slope_resist()
	if input.left:
		_move_left()
	if input.right:
		_move_right()
	if not input.left and not input.right:
		_friction()
	_traction()
	_check_walls_on_ground()
	x_sub += xsp
	y_sub += ysp
	_angle_pos()


## Sonic_SlopeResist: gsp += (sin(ángulo) * 0x20) >> 8. No actúa en techos
## (((ángulo + 0x60) & 0xFF) >= 0xC0) ni con gsp == 0 (quieto).
func _slope_resist() -> void:
	if ((ground_angle + C.SLOPE_RESIST_OFFSET) & 0xFF) >= C.SLOPE_RESIST_LIMIT:
		return
	if gsp == 0:
		return
	gsp += (MdTrig.sin_md(ground_angle) * C.SLOPE_FACTOR_NORMAL) >> C.SUBPIXEL_SHIFT


## Sonic_MoveLeft / Sonic_TurnLeft.
func _move_left() -> void:
	if gsp > 0:
		# TurnLeft: sub.w d4,d0 / bcc: solo si el resultado es < 0 pasa a -0x80.
		gsp -= C.DECEL
		if gsp < 0:
			gsp = -C.DECEL_QUIRK_SPEED
		return
	var g := gsp - C.ACCEL
	if g <= -C.TOP_SPEED:
		# Por encima de la velocidad máxima se conserva (no se acelera más).
		g += C.ACCEL
		if g > -C.TOP_SPEED:
			g = -C.TOP_SPEED
	gsp = g


## Sonic_MoveRight / Sonic_TurnRight.
func _move_right() -> void:
	if gsp < 0:
		# TurnRight: add.w d4,d0 / bcc: si el resultado es >= 0 pasa a +0x80.
		gsp += C.DECEL
		if gsp >= 0:
			gsp = C.DECEL_QUIRK_SPEED
		return
	var g := gsp + C.ACCEL
	if g >= C.TOP_SPEED:
		g -= C.ACCEL
		if g < C.TOP_SPEED:
			g = C.TOP_SPEED
	gsp = g


## Sonic_Move sin izquierda ni derecha: fricción hacia 0 sin cruzarlo.
func _friction() -> void:
	if gsp > 0:
		gsp = maxi(gsp - C.FRICTION, 0)
	elif gsp < 0:
		gsp = mini(gsp + C.FRICTION, 0)


## Obj01_Traction: xsp = (gsp * cos) >> 8, ysp = (gsp * sin) >> 8 (asr.l #8).
func _traction() -> void:
	xsp = (gsp * MdTrig.cos_md(ground_angle)) >> C.SUBPIXEL_SHIFT
	ysp = (gsp * MdTrig.sin_md(ground_angle)) >> C.SUBPIXEL_SHIFT


## Obj01_CheckWallsOnGround: sensor de empuje en la posición del frame
## siguiente; si hay pared, recorta la velocidad para quedar justo al borde.
func _check_walls_on_ground() -> void:
	if ((ground_angle + C.GROUND_WALL_CHECK_OFFSET) & C.ANGLE_HALF_TURN) != 0:
		return
	if gsp == 0:
		return
	var offset := (C.ANGLE_FULL_TURN - C.ANGLE_RIGHT_ANGLE) if gsp > 0 else C.ANGLE_RIGHT_ANGLE
	var test := (ground_angle + offset) & 0xFF
	var d := _calc_room_in_front(test)
	if d >= 0:
		return
	d <<= C.SUBPIXEL_SHIFT
	var q := (test + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == 0:
		ysp += d
	elif q == C.ANGLE_RIGHT_ANGLE:
		xsp -= d
		gsp = 0
		pushing = true
	elif q == C.ANGLE_HALF_TURN:
		ysp -= d
	else:
		xsp += d
		gsp = 0
		pushing = true


## CalcRoomInFront: distancia a la pared en la dirección test, medida desde la
## posición predicha (posición + velocidad).
func _calc_room_in_front(test: int) -> int:
	var px := (x_sub + xsp) >> C.SUBPIXEL_SHIFT
	var py := (y_sub + ysp) >> C.SUBPIXEL_SHIFT
	_angle_slots[SLOT_PRIMARY] = test
	_angle_slots[SLOT_SECONDARY] = test
	var q := _round_quadrant(test)
	if q == 0:
		return _sense_floor(px, py + C.FRONT_SENSOR_DISTANCE, SLOT_PRIMARY)
	if q == C.ANGLE_HALF_TURN:
		return _sense_ceiling(px, py - C.FRONT_SENSOR_DISTANCE, SLOT_PRIMARY)
	if (test & C.PUSH_SENSOR_FLAT_MASK) == 0:
		py += C.PUSH_SENSOR_FLAT_Y_OFFSET
	if q == C.ANGLE_RIGHT_ANGLE:
		return _sense_left_wall(px - C.PUSH_SENSOR_DISTANCE, py, SLOT_PRIMARY)
	return _sense_right_wall(px + C.PUSH_SENSOR_DISTANCE, py, SLOT_PRIMARY)


## Redondeo a cuadrante de CalcRoomInFront y AnglePos: los 45° exactos se
## reparten con 0x1F/0x20 según el signo del ángulo.
static func _round_quadrant(a: int) -> int:
	var neg := 1 if a >= C.ANGLE_HALF_TURN else 0
	var t: int
	if ((a + C.ANGLE_QUADRANT_ROUND) & 0xFF) < C.ANGLE_HALF_TURN:
		t = a + neg + C.ANGLE_QUADRANT_ROUND_LOW
	else:
		t = a - neg + C.ANGLE_QUADRANT_ROUND
	return t & C.ANGLE_QUADRANT_MASK


## AnglePos en modo suelo: sensores A (izquierda, Secondary) y B (derecha,
## Primary) bajo los pies; Sonic_Angle elige ángulo; luego se ajusta y.
func _angle_pos() -> void:
	_angle_slots[SLOT_PRIMARY] = C.SENSOR_ANGLE_INIT
	_angle_slots[SLOT_SECONDARY] = C.SENSOR_ANGLE_INIT
	var px := pixel_x()
	var sy := pixel_y() + height_radius
	var d_right := _sense_floor(px + width_radius, sy, SLOT_PRIMARY)
	var d_left := _sense_floor(px - width_radius, sy, SLOT_SECONDARY)
	var dist := _sonic_angle(d_right, d_left)
	if dist == 0:
		return
	if dist < 0:
		if dist >= C.GROUND_SNAP_MIN_DISTANCE:
			y_sub += dist << C.SUBPIXEL_SHIFT
		return
	var limit := mini(absi(xsp >> C.SUBPIXEL_SHIFT) + C.GROUND_SNAP_SPEED_MARGIN, C.GROUND_SNAP_MAX_DISTANCE)
	if dist > limit:
		grounded = false
		pushing = false
		return
	# Se ajusta solo la parte entera, como el original (el subpíxel se conserva).
	y_sub += dist << C.SUBPIXEL_SHIFT


## Sonic_Angle: gana el sensor más cercano (empate: el izquierdo, A). Si su
## ángulo es impar (marcado) o difiere 0x20 o más del actual, el ángulo actual
## se redondea al cuadrante. Devuelve la distancia elegida.
func _sonic_angle(d_right: int, d_left: int) -> int:
	var chosen := _angle_slots[SLOT_SECONDARY]
	var dist := d_left
	if d_left > d_right:
		chosen = _angle_slots[SLOT_PRIMARY]
		dist = d_right
	var snap := (chosen & C.ANGLE_FLAG_BIT) != 0
	if not snap:
		var diff := (chosen - ground_angle) & 0xFF
		if diff >= C.ANGLE_HALF_TURN:
			diff = (-diff) & 0xFF
		snap = diff >= C.ANGLE_SNAP_THRESHOLD
	if snap:
		ground_angle = (ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	else:
		ground_angle = chosen
	return dist


## Sonic_Jump. Devuelve false si no salta (techo a menos de 6 px).
func _jump() -> bool:
	var room := _calc_room_over_head((ground_angle + C.ANGLE_HALF_TURN) & 0xFF)
	if room < C.JUMP_MIN_CEILING_ROOM:
		return false
	var a := (ground_angle - C.ANGLE_RIGHT_ANGLE) & 0xFF
	# Se SUMA a la velocidad que ya tenía (add.w d1,x_vel / add.w d0,y_vel).
	xsp += (MdTrig.cos_md(a) * C.JUMP_FORCE) >> C.SUBPIXEL_SHIFT
	ysp += (MdTrig.sin_md(a) * C.JUMP_FORCE) >> C.SUBPIXEL_SHIFT
	grounded = false
	pushing = false
	jumping = true
	rolling = true
	width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	return true


## CalcRoomOverHead: distancia al techo en la dirección a (ángulo + 0x80).
func _calc_room_over_head(a: int) -> int:
	_angle_slots[SLOT_PRIMARY] = a
	_angle_slots[SLOT_SECONDARY] = a
	var q := (a + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == C.ANGLE_RIGHT_ANGLE:
		return _check_left_ceiling_dist().x
	if q == C.ANGLE_HALF_TURN:
		return _check_ceiling().x
	if q == C.ANGLE_QUADRANT_MASK:
		return _check_right_ceiling_dist().x
	return _check_floor().x


# --- Aire (Obj01_MdJump / Obj01_MdAir) ----------------------------------------

## Orden: Sonic_JumpHeight -> Sonic_ChgJumpDir (con JumpPeakDecelerate al
## final) -> ObjectMoveAndFall (+ tope MAX_FALL_SPEED) -> DoLevelCollision.
func _air_step(input: InputState) -> void:
	_jump_height(input)
	_chg_jump_dir(input)
	_jump_peak_decelerate()
	# ObjectMoveAndFall: mueve con la velocidad vieja y luego suma gravedad.
	x_sub += xsp
	y_sub += ysp
	ysp += C.GRAVITY
	if ysp > C.MAX_FALL_SPEED:
		ysp = C.MAX_FALL_SPEED
	_do_level_collision()


## Sonic_JumpHeight / Sonic_UpVelCap.
func _jump_height(input: InputState) -> void:
	if jumping:
		if ysp < -C.JUMP_RELEASE_CAP and not input.jump_held:
			ysp = -C.JUMP_RELEASE_CAP
	elif ysp < -C.UP_VEL_CAP:
		ysp = -C.UP_VEL_CAP


## Sonic_ChgJumpDir: aceleración en el aire; el tope recorta incluso si ya
## se iba más rápido que TOP_SPEED.
func _chg_jump_dir(input: InputState) -> void:
	if input.left:
		xsp -= C.AIR_ACCEL
		if xsp <= -C.TOP_SPEED:
			xsp = -C.TOP_SPEED
	if input.right:
		xsp += C.AIR_ACCEL
		if xsp >= C.TOP_SPEED:
			xsp = C.TOP_SPEED


## Sonic_JumpPeakDecelerate: con -1024 <= ysp <= -1, xsp -= xsp asr 5 sin
## cruzar 0.
func _jump_peak_decelerate() -> void:
	if ysp < -C.AIR_DRAG_YSP_LIMIT or ysp >= 0:
		return
	var d := xsp >> C.AIR_DRAG_SHIFT
	if d == 0:
		return
	if xsp > 0:
		xsp = maxi(xsp - d, 0)
	else:
		var r := xsp - d
		xsp = r if r < 0 else 0


## Sonic_DoLevelCollision: elige qué sensores mirar según la dirección de
## movimiento ((CalcAngle(xsp, ysp) - 0x20) & 0xC0).
func _do_level_collision() -> void:
	var q := (MdTrig.calc_angle(xsp, ysp) - C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == C.ANGLE_RIGHT_ANGLE:
		var dl := _check_left_wall_dist()
		if dl < 0:
			x_sub -= dl << C.SUBPIXEL_SHIFT
			xsp = 0
			gsp = ysp
			return
		_hit_ceiling_or_floor()
	elif q == C.ANGLE_HALF_TURN:
		_air_walls()
		var c := _check_ceiling()
		if c.x < 0:
			y_sub -= c.x << C.SUBPIXEL_SHIFT
			# Aterrizar en techos empinados queda para A3: siempre ysp = 0.
			ysp = 0
	elif q == C.ANGLE_QUADRANT_MASK:
		var dr := _check_right_wall_dist()
		if dr < 0:
			x_sub += dr << C.SUBPIXEL_SHIFT
			xsp = 0
			gsp = ysp
			return
		_hit_ceiling_or_floor()
	else:
		_air_walls()
		var f := _check_floor()
		if f.x >= 0:
			return
		var lim := _sbyte(-(_sbyte(ysp >> C.SUBPIXEL_SHIFT) + C.LANDING_SANITY_MARGIN))
		if _sbyte(f.x) < lim and _sbyte(f.y) < lim:
			return
		_land(f.x, f.z)


## Paredes izquierda y derecha en el aire (caída o subida).
func _air_walls() -> void:
	var dl := _check_left_wall_dist()
	if dl < 0:
		x_sub -= dl << C.SUBPIXEL_SHIFT
		xsp = 0
	var dr := _check_right_wall_dist()
	if dr < 0:
		x_sub += dr << C.SUBPIXEL_SHIFT
		xsp = 0


## Sonic_HitCeiling / Sonic_HitFloor (movimiento casi horizontal).
func _hit_ceiling_or_floor() -> void:
	var c := _check_ceiling()
	if c.x < 0:
		y_sub -= c.x << C.SUBPIXEL_SHIFT
		if ysp < 0:
			ysp = 0
		return
	if ysp < 0:
		return
	var f := _check_floor()
	if f.x >= 0:
		return
	y_sub += f.x << C.SUBPIXEL_SHIFT
	ground_angle = f.z
	_reset_on_floor()
	ysp = 0
	gsp = xsp


## Aterrizaje (rama de caída de DoLevelCollision): gsp según el rango del ángulo.
func _land(dist: int, angle: int) -> void:
	y_sub += dist << C.SUBPIXEL_SHIFT
	ground_angle = angle
	_reset_on_floor()
	if ((angle + C.LANDING_STEEP_OFFSET) & C.LANDING_STEEP_MASK) != 0:
		xsp = 0
		if ysp > C.LANDING_STEEP_YSP_CAP:
			ysp = C.LANDING_STEEP_YSP_CAP
		gsp = ysp if angle < C.ANGLE_HALF_TURN else -ysp
	elif ((angle + C.LANDING_SLOPE_OFFSET) & C.LANDING_SLOPE_MASK) != 0:
		ysp >>= 1
		gsp = ysp if angle < C.ANGLE_HALF_TURN else -ysp
	else:
		ysp = 0
		gsp = xsp


## Sonic_ResetOnFloor: vuelve a los radios de pie y limpia el estado de salto.
func _reset_on_floor() -> void:
	if rolling:
		rolling = false
		width_radius = C.SONIC_WIDTH_RADIUS
		height_radius = C.SONIC_HEIGHT_RADIUS
		y_sub -= C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	grounded = true
	pushing = false
	jumping = false


# --- Pares de sensores ----------------------------------------------------------

## Sonic_CheckFloor: sensores A/B bajo los pies. Vector3i(más cercano, otro, ángulo).
func _check_floor() -> Vector3i:
	var px := pixel_x()
	var sy := pixel_y() + height_radius
	var dr := _sense_floor(px + width_radius, sy, SLOT_PRIMARY)
	var dl := _sense_floor(px - width_radius, sy, SLOT_SECONDARY)
	return _nearest(dr, dl, 0)


## Sonic_CheckCeiling: sensores C/D sobre la cabeza.
func _check_ceiling() -> Vector3i:
	var px := pixel_x()
	var sy := pixel_y() - height_radius
	var dr := _sense_ceiling(px + width_radius, sy, SLOT_PRIMARY)
	var dl := _sense_ceiling(px - width_radius, sy, SLOT_SECONDARY)
	return _nearest(dr, dl, C.ANGLE_HALF_TURN)


## CheckRightCeilingDist: par de sensores hacia la derecha a x + radio_y.
func _check_right_ceiling_dist() -> Vector3i:
	var sx := pixel_x() + height_radius
	var dr := _sense_right_wall(sx, pixel_y() - width_radius, SLOT_PRIMARY)
	var dl := _sense_right_wall(sx, pixel_y() + width_radius, SLOT_SECONDARY)
	return _nearest(dr, dl, C.ANGLE_QUADRANT_MASK)


## CheckLeftCeilingDist: par de sensores hacia la izquierda a x - radio_y.
func _check_left_ceiling_dist() -> Vector3i:
	var sx := pixel_x() - height_radius
	var dr := _sense_left_wall(sx, pixel_y() - width_radius, SLOT_PRIMARY)
	var dl := _sense_left_wall(sx, pixel_y() + width_radius, SLOT_SECONDARY)
	return _nearest(dr, dl, C.ANGLE_RIGHT_ANGLE)


## CheckRightWallDist (sensor F en el aire): x + 10, a la altura del centro.
func _check_right_wall_dist() -> int:
	return _sense_right_wall(pixel_x() + C.PUSH_SENSOR_DISTANCE, pixel_y(), SLOT_PRIMARY)


## CheckLeftWallDist (sensor E en el aire): x - 10, a la altura del centro.
func _check_left_wall_dist() -> int:
	return _sense_left_wall(pixel_x() - C.PUSH_SENSOR_DISTANCE, pixel_y(), SLOT_PRIMARY)


## Cola común de los pares de sensores: gana el más cercano (empate:
## Secondary); ángulo impar -> odd_default.
func _nearest(d_primary: int, d_secondary: int, odd_default: int) -> Vector3i:
	var a := _angle_slots[SLOT_SECONDARY]
	var near := d_secondary
	var other := d_primary
	if d_secondary > d_primary:
		a = _angle_slots[SLOT_PRIMARY]
		near = d_primary
		other = d_secondary
	if (a & C.ANGLE_FLAG_BIT) != 0:
		a = odd_default
	return Vector3i(near, other, a)


# --- Sensores sueltos (FindFloor / FindWall) ------------------------------------

func _sense_floor(sx: int, sy: int, slot: int) -> int:
	return _find_floor(true, sy, sx, C.TILE_SIZE, false, slot)


## Techo: la coordenada se invierte dentro de la celda (eori.w #$F) y las
## alturas se niegan (bit de volteo vertical en d6).
func _sense_ceiling(sx: int, sy: int, slot: int) -> int:
	return _find_floor(true, sy ^ C.TILE_MASK, sx, -C.TILE_SIZE, true, slot)


func _sense_right_wall(sx: int, sy: int, slot: int) -> int:
	return _find_floor(false, sx, sy, C.TILE_SIZE, false, slot)


func _sense_left_wall(sx: int, sy: int, slot: int) -> int:
	return _find_floor(false, sx ^ C.TILE_MASK, sy, -C.TILE_SIZE, true, slot)


## FindFloor / FindWall (son la misma rutina sobre alturas o anchos).
## vertical: alturas (suelo/techo) o anchos (paredes). along: coordenada en el
## eje de búsqueda; across: la otra. dir: +16 o -16. Devuelve la distancia en
## píxeles (0 = en el último píxel libre; negativa = dentro del sólido) y deja
## el ángulo de la última celda no vacía en la ranura slot.
func _find_floor(vertical: bool, along: int, across: int, dir: int, flip: bool, slot: int) -> int:
	var h := _tile_h(vertical, along, across, flip, slot)
	var c := along & C.TILE_MASK
	if h == 0:
		return _find_floor2(vertical, along + dir, across, flip, slot) + C.TILE_SIZE
	if h == C.TILE_SIZE:
		return _find_floor2(vertical, along - dir, across, flip, slot) - C.TILE_SIZE
	if h > 0:
		return C.TILE_MASK - (h + c)
	if c + h >= 0:
		return _find_floor2(vertical, along + dir, across, flip, slot) + C.TILE_SIZE
	return _find_floor2(vertical, along - dir, across, flip, slot) - C.TILE_SIZE


## FindFloor2 / FindWall2: la celda vecina, sin seguir buscando.
func _find_floor2(vertical: bool, along: int, across: int, flip: bool, slot: int) -> int:
	var h := _tile_h(vertical, along, across, flip, slot)
	var c := along & C.TILE_MASK
	if h == 0:
		return C.TILE_MASK - c
	if h > 0:
		return C.TILE_MASK - (h + c)
	if c + h >= 0:
		return C.TILE_MASK - c
	return -c - 1


## Altura (o ancho) con signo de la celda en el punto; 0 si no hay celda.
## Si hay celda, su ángulo se escribe en la ranura aunque la altura sea 0.
func _tile_h(vertical: bool, along: int, across: int, flip: bool, slot: int) -> int:
	var cell := _cell(across, along) if vertical else _cell(along, across)
	if cell == null:
		return 0
	_angle_slots[slot] = cell.angle
	var idx := across & C.TILE_MASK
	var h := cell.height_at(idx) if vertical else cell.width_at(idx)
	return -h if flip else h


## Byte con signo (comparaciones cmp.b del original).
static func _sbyte(v: int) -> int:
	return ((v & 0xFF) ^ 0x80) - 0x80


func _cell(px: int, py: int) -> TileCollision:
	if collision_map == null:
		return null
	return collision_map.get_cell_at(collision_layer_index, px, py)


func _sync_node_position() -> void:
	position = Vector2(pixel_x(), pixel_y())


## Placeholder visual hasta la Fase 3: rectángulo del tamaño de la caja de colisión.
func _draw() -> void:
	draw_rect(Rect2(-width_radius, -height_radius, width_radius * 2 + 1, height_radius * 2 + 1), Color(0.15, 0.35, 1.0))
