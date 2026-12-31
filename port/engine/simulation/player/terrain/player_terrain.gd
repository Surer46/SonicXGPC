class_name PlayerTerrain
extends RefCounted
## Relación del jugador con el suelo, las paredes y el techo (A2, A3, A252):
## AnglePos, CalcRoomInFront / CalcRoomOverHead, paredes, equilibrio y
## cambiadores de capa. La lectura de cada celda es de player_sensors.gd.
##
## Sólido por lado (A3): los sensores de suelo (Sonic_CheckFloor, AnglePos en
## sus 4 modos, ChkFloorEdge) usan el bit top_solid y ven celdas FULL y
## TOP_ONLY; paredes, techos y CalcRoomInFront usan lrb_solid y solo ven FULL.
## Una celda que no es sólida para el sensor cuenta como vacía y no escribe su
## ángulo (FindFloor: btst d5,d4).
##
## Funciones estáticas sobre un Player: el estado (ranuras de ángulo, capa,
## balance, cambiadores) permanece en el jugador (regla 6c).

const C = preload("res://engine/physics_constants.gd")

const SLOT_PRIMARY := PlayerSensors.SLOT_PRIMARY
const SLOT_SECONDARY := PlayerSensors.SLOT_SECONDARY


## Sonic_Balance (s2.asm, Sonic_Move; SPG: Balancing). Solo escribe balance:
## no toca posición, velocidades, ángulo, grounded ni las ranuras de ángulo
## (los sensores usan su propia salida de ángulo). Corre dos veces por tick:
## en PlayerGround._move(), antes de arriba/abajo, con la posición previa al movimiento
## (en S2 Sonic_Balance salta Sonic_Lookup / Sonic_Duck y llama a
## Obj01_ResetScr, así que impide agacharse, el spindash y mover la cámara
## en el borde), y al final del tick con el estado ya movido (lo que lee el
## dibujo); con gsp == 0 la posición solo cambia por el ajuste de AnglePos.
## Condiciones de Sonic_Move para llegar a Sonic_Balance: Obj01_MdNormal (en
## el suelo, sin rodar), sin move_lock, suelo plano ((ángulo + $20) & $C0 ==
## 0) e inertia == 0. Además, sin rodar ni cargar spindash. No se excluye
## ducking: Sonic_Balance corre antes de Sonic_Duck y lo impide (PlayerGround).
## - Sobre un objeto (bit 3 de status): d1 = width_pixels + x - x_obj; borde
##   a la izquierda si d1 < 2, a la derecha si d1 >= width_pixels*2 - 2.
##   El "tst.b status(a1) / bmi" de S2 (objeto marcado) no se porta.
## - En el terreno: ChkFloorEdge (sensor en x, y + radio_y) debe dar $C o más.
##   Luego "cmpi.b #3,next_tilt": el sensor A/B de la derecha (x + radio_x)
##   no encontró celda (su ángulo sigue en el valor inicial) -> borde a la
##   derecha; si no, el de la izquierda (tilt) -> borde a la izquierda.
static func update_balance(p: Player) -> void:
	p.balance = 0
	if not p.grounded or p.rolling or p.spindash or p.drowning:
		return
	if p.move_lock != 0 or p.gsp != 0:
		return
	if ((p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) != 0:
		return
	if p.on_object:
		var obj := p.standing_on as LevelObject
		if obj == null:
			return
		var d1 := obj.width_pixels + p.pixel_x() - obj.x
		if d1 < C.BALANCE_OBJECT_MARGIN:
			p.balance = -1
		elif d1 >= obj.width_pixels * 2 - C.BALANCE_OBJECT_MARGIN:
			p.balance = 1
		return
	if p.collision_map == null:
		return
	var feet := p.pixel_y() + p.height_radius
	var px := p.pixel_x()
	if _probe_floor(p, feet, px)[0] < C.BALANCE_MIN_FLOOR_DISTANCE:
		return
	if not _probe_floor(p, feet, px + p.width_radius)[1]:
		p.balance = 1
	elif not _probe_floor(p, feet, px - p.width_radius)[1]:
		p.balance = -1


## Sensor de suelo de solo lectura (FindFloor con top_solid, hacia abajo):
## [distancia, encontró celda]. No toca _angle_slots.
static func _probe_floor(p: Player, sy: int, sx: int) -> Array:
	var out := [null]
	var d := TileSensor.find_floor(p.collision_map, p.collision_layer_index, true, sy, sx, C.TILE_SIZE, false, true, out)
	return [d, out[0] != null]


## True si el centro (pixel_x, pixel_y) cae dentro de una celda sólida FULL.
static func center_in_solid(p: Player) -> bool:
	return p.collision_map != null and solid_at(p, p.pixel_x(), p.pixel_y())


## True si el píxel (px, py) de la capa del jugador es sólido FULL. Exige mapa.
static func solid_at(p: Player, px: int, py: int) -> bool:
	var t := p.collision_map.get_cell_at(p.collision_layer_index, px, py)
	if t == null or not t.is_solid_all_sides():
		return false
	var h := t.heights[px & C.TILE_MASK]
	var ry := py & C.TILE_MASK
	if h > 0:
		return ry >= C.TILE_SIZE - h
	if h < 0:
		return ry < -h
	return false


## A257: ¿cabe de pie al dejar de rodar (el centro sube stand_rise)? No si el
## centro cruzaría sólido al subir o si la cabeza quedaría tan hundida como la
## que detiene body_clip_guard.
static func can_stand(p: Player) -> bool:
	if p.collision_map == null:
		return true
	var native := p.collision_map.native_terrain()
	if native != null:
		var out: PackedInt64Array = native.can_stand(CosmicBody.pack(p))
		CosmicBody.write_crossed(p, out)
		return out[CosmicBody.Field.RESULTADO] != 0
	var px := p.pixel_x()
	var py := p.pixel_y()
	var top := py - p.stand_rise()
	for y in range(top - C.BODY_CLIP_MARGIN, py):
		if solid_at(p, px, y):
			return false
	var saved := p._angle_slots.duplicate()
	var c := p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, px, top, p.character.width_radius, p.character.height_radius, p._angle_slots)
	p._angle_slots = saved
	return -c.x < p.character.height_radius - C.BODY_CLIP_MARGIN


## A257: baja a Sonic lo que pide un sensor de techo, sin meter su centro en lo
## que haya debajo (un sensor muy hundido pedía hasta 18 px de golpe).
## Devuelve false si no cabe: quedaría hundido BODY_CLIP_MARGIN px o más.
static func push_down(p: Player, pixels: int) -> bool:
	var moved := pixels
	if p.collision_map != null and not center_in_solid(p):
		var saved: int = p._angle_slots[SLOT_PRIMARY]
		var room := p._sensors.sense_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), SLOT_PRIMARY, false, p._angle_slots)
		p._angle_slots[SLOT_PRIMARY] = saved
		moved = clampi(room, 0, pixels)
	p.y_sub += moved << C.SUBPIXEL_SHIFT
	return pixels - moved < C.BODY_CLIP_MARGIN


## A257, red de seguridad (suelo y aire): si el centro cruzó sólido FULL entre
## el principio del tick y ahora, vuelve a la última posición libre y anula solo
## la velocidad que choca. Si ya empezó dentro no hace nada (puede salir).
## Devuelve true si ha actuado.
static func keep_center_out(p: Player, from_x_sub: int, from_y_sub: int) -> bool:
	if p.collision_map == null:
		return false
	var native := p.collision_map.native_terrain()
	if native != null:
		var out: PackedInt64Array = native.keep_center_out(CosmicBody.pack(p), from_x_sub, from_y_sub)
		CosmicBody.write_keep_center_out(p, out)
		return out[CosmicBody.Field.RESULTADO] != 0
	var x0 := from_x_sub >> C.SUBPIXEL_SHIFT
	var y0 := from_y_sub >> C.SUBPIXEL_SHIFT
	var dx := p.pixel_x() - x0
	var dy := p.pixel_y() - y0
	var n := maxi(absi(dx), absi(dy))
	if n == 0 or solid_at(p, x0, y0):
		return false
	var free := Vector2i(x0, y0)
	for i in range(1, n + 1):
		var at := Vector2i(x0 + dx * i / n, y0 + dy * i / n)
		if not solid_at(p, at.x, at.y):
			free = at
			continue
		var hit_x := at.x != free.x and solid_at(p, at.x, free.y)
		var hit_y := at.y != free.y and solid_at(p, free.x, at.y)
		if not hit_x and not hit_y:
			hit_x = at.x != free.x
			hit_y = at.y != free.y
		p.x_sub = (free.x << C.SUBPIXEL_SHIFT) | (p.x_sub & C.SUBPIXEL_MASK)
		p.y_sub = (free.y << C.SUBPIXEL_SHIFT) | (p.y_sub & C.SUBPIXEL_MASK)
		if hit_x:
			p.xsp = 0
		if hit_y:
			p.ysp = 0
		if p.grounded:
			p.gsp = 0
		return true
	return false


## A354: ¿lo que tocan los pies es solo un escalón de la pared que ya tiene al
## lado? Entonces lo aparta, como la pared, y sigue cayendo (devuelve true).
static func push_off_wall_ledge(p: Player) -> bool:
	if p.collision_map == null:
		return false
	var saved: int = p._angle_slots[SLOT_PRIMARY]
	var foot := p.pixel_y() + p.height_radius
	var pushed := false
	for side: int in [1, -1]:
		var beside := wall_dist(p, side)
		var ledge := _wall_dist_at(p, side, foot)
		if beside <= C.WALL_LEDGE_MAX_WIDTH and ledge < 0 and beside - ledge <= C.WALL_LEDGE_MAX_WIDTH:
			p.x_sub += (side * ledge) << C.SUBPIXEL_SHIFT
			p.xsp = 0
			pushed = true
			break
	p._angle_slots[SLOT_PRIMARY] = saved
	return pushed


static func _wall_dist_at(p: Player, side: int, y: int) -> int:
	if side < 0:
		return p._sensors.check_left_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), y, p._angle_slots)
	return p._sensors.check_right_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), y, p._angle_slots)


## Distancia del sensor lateral del lado side (-1 izquierda, 1 derecha) a la
## pared (0 = último píxel libre; negativa = dentro del sólido). Restaura la
## ranura de ángulo primaria: la consulta no debe cambiar la física.
static func wall_dist(p: Player, side: int) -> int:
	var saved: int = p._angle_slots[SLOT_PRIMARY]
	var d := p._sensors.check_left_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p._angle_slots) if side < 0 else p._sensors.check_right_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p._angle_slots)
	p._angle_slots[SLOT_PRIMARY] = saved
	return d


## Rectángulo del sensor grande del lado side, en píxeles, para la consulta del
## borde (SensorLeftBig / SensorRightBig contra Obj('Active 27')).
static func wall_sensor_rect(p: Player, side: int) -> Rect2i:
	var m := C.WALLJUMP_SENSOR_MARGIN
	var sx := p.pixel_x() + side * C.PUSH_SENSOR_DISTANCE
	var x0 := sx if side > 0 else sx - m
	return Rect2i(x0, p.pixel_y() - p.height_radius, m + 1, p.height_radius * 2)


## Obj01_CheckWallsOnGround: sensor de empuje en la posición del frame
## siguiente; si hay pared, recorta la velocidad para quedar justo al borde.
static func check_walls_on_ground(p: Player) -> void:
	var native := p.collision_map.native_terrain() if p.collision_map != null else null
	if native != null:
		CosmicBody.write_check_walls(p, native.check_walls_on_ground(CosmicBody.pack(p)))
		return
	if ((p.ground_angle + C.GROUND_WALL_CHECK_OFFSET) & C.ANGLE_HALF_TURN) != 0:
		return
	if p.gsp == 0:
		return
	var offset := (C.ANGLE_FULL_TURN - C.ANGLE_RIGHT_ANGLE) if p.gsp > 0 else C.ANGLE_RIGHT_ANGLE
	var test := (p.ground_angle + offset) & 0xFF
	var d := _calc_room_in_front(p, test)
	var q := (test + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	# Solo si d viene del sensor lateral (a 45° exactos puede venir del de suelo).
	var side_sensor := q == round_quadrant(test) and (q == C.ANGLE_RIGHT_ANGLE or q == C.ANGLE_QUADRANT_MASK)
	var sensor := _push_sensor_point(test, p.x_sub + p.xsp, p.y_sub + p.ysp) if side_sensor else Vector2i.ZERO
	if d >= 0 or (side_sensor and _floor_reaches_push_sensor(p, sensor)):
		# A257: el sensor en llano va 8 px bajo el centro y no ve una punta a la
		# altura del centro; se mira también ahí.
		if not side_sensor or (test & C.PUSH_SENSOR_FLAT_MASK) != 0:
			return
		sensor.y -= C.PUSH_SENSOR_FLAT_Y_OFFSET
		if q == C.ANGLE_RIGHT_ANGLE:
			d = p._sensors.sense_left_wall(p.collision_map, p.collision_layer_index, sensor.x, sensor.y, SLOT_PRIMARY, false, p._angle_slots)
		else:
			d = p._sensors.sense_right_wall(p.collision_map, p.collision_layer_index, sensor.x, sensor.y, SLOT_PRIMARY, false, p._angle_slots)
		if d >= 0 or _floor_reaches_push_sensor(p, sensor):
			return
	# A507: el final vertical de una curva cerrada no es un muro.
	if side_sensor and TrackFollow.curves_ahead(p):
		return
	d <<= C.SUBPIXEL_SHIFT
	var max_push := C.WALL_PUSH_OUT_MAX_PX << C.SUBPIXEL_SHIFT
	if q == 0:
		p.ysp += d
	elif q == C.ANGLE_RIGHT_ANGLE:
		var prev_xsp := p.xsp
		p.xsp -= d
		if prev_xsp < 0 and p.xsp > max_push:
			p.xsp = 0
		_hit_wall(p)
	elif q == C.ANGLE_HALF_TURN:
		p.ysp -= d
	else:
		var prev_xsp := p.xsp
		p.xsp += d
		if prev_xsp > 0 and p.xsp < -max_push:
			p.xsp = 0
		_hit_wall(p)


## A198 (se aparta de S2): el sensor de empuje de la posición predicha también
## se hunde en la curva por la que Sonic va a subir (rápido y, sobre todo, con
## el radio de rodar), y eso no es una pared. Recorre el suelo columna a columna
## desde los pies hasta la del sensor: true si sube sin escalones y llega por
## encima del sensor, o sea, si lo que el sensor toca es ese mismo suelo. Un muro
## o un escalón cortan el recorrido, y un saliente queda con el suelo por debajo
## del sensor. No toca las ranuras de ángulo.
## A496: escalón es subir MAX_CLIMB_PER_COLUMN píxeles más que en la columna
## anterior. Una curva se empina poco a poco y cerca de la vertical sube más de
## eso por columna; un muro en llano salta de golpe.
static func _floor_reaches_push_sensor(p: Player, sensor: Vector2i) -> bool:
	var x := p.pixel_x()
	var foot := p.pixel_y() + p.height_radius
	var step := signi(sensor.x - x)
	var saved := p._angle_slots.duplicate()
	var continuous := true
	var last_rise := 0
	while continuous and x != sensor.x:
		x += step
		var rise := -p._sensors.sense_floor(p.collision_map, p.collision_layer_index, x, foot, SLOT_PRIMARY, true, p._angle_slots)
		continuous = rise <= last_rise + C.MAX_CLIMB_PER_COLUMN
		last_rise = maxi(rise, 0)
		foot -= rise
	p._angle_slots = saved
	return continuous and foot < sensor.y


## La pared corta la carrera sin sonido, por decisión de Zuy (Sonic 2/3).
static func _hit_wall(p: Player) -> void:
	p.gsp = 0
	p.pushing = true


## CalcRoomInFront: distancia a la pared en la dirección test, medida desde la
## posición predicha (posición + velocidad), o desde la posición actual si
## use_speed es false.
static func _calc_room_in_front(p: Player, test: int, use_speed := true) -> int:
	var px := p.x_sub
	var py := p.y_sub
	if use_speed:
		px += p.xsp
		py += p.ysp
	px >>= C.SUBPIXEL_SHIFT
	py >>= C.SUBPIXEL_SHIFT
	p._angle_slots[SLOT_PRIMARY] = test
	p._angle_slots[SLOT_SECONDARY] = test
	var q := round_quadrant(test)
	# CalcRoomInFront usa lrb_solid en las cuatro direcciones.
	if q == 0:
		return p._sensors.sense_floor(p.collision_map, p.collision_layer_index, px, py + C.FRONT_SENSOR_DISTANCE, SLOT_PRIMARY, false, p._angle_slots)
	if q == C.ANGLE_HALF_TURN:
		return p._sensors.sense_ceiling(p.collision_map, p.collision_layer_index, px, py - C.FRONT_SENSOR_DISTANCE, SLOT_PRIMARY, false, p._angle_slots)
	var sensor := _push_sensor_point(test, p.x_sub + (p.xsp if use_speed else 0), p.y_sub + (p.ysp if use_speed else 0))
	if q == C.ANGLE_RIGHT_ANGLE:
		return p._sensors.sense_left_wall(p.collision_map, p.collision_layer_index, sensor.x, sensor.y, SLOT_PRIMARY, false, p._angle_slots)
	return p._sensors.sense_right_wall(p.collision_map, p.collision_layer_index, sensor.x, sensor.y, SLOT_PRIMARY, false, p._angle_slots)


## Píxel del sensor de empuje lateral en la dirección test (cuadrante de una
## pared), con el jugador en (at_x_sub, at_y_sub).
static func _push_sensor_point(test: int, at_x_sub: int, at_y_sub: int) -> Vector2i:
	var side := -1 if round_quadrant(test) == C.ANGLE_RIGHT_ANGLE else 1
	var y := at_y_sub >> C.SUBPIXEL_SHIFT
	if (test & C.PUSH_SENSOR_FLAT_MASK) == 0:
		y += C.PUSH_SENSOR_FLAT_Y_OFFSET
	return Vector2i((at_x_sub >> C.SUBPIXEL_SHIFT) + side * C.PUSH_SENSOR_DISTANCE, y)


## Píxeles libres hacia dir (+1 derecha, -1 izquierda) antes de que el sensor de
## empuje toque una pared, medido desde la posición actual (sin velocidad).
## Misma convención que CalcRoomInFront: 0 = sensor en el último píxel libre,
## negativo = ya dentro de la pared. La usa SpikedRam para no arrastrar al
## jugador dentro del muro (A181); no toca las ranuras de ángulo.
static func wall_room(p: Player, dir: int) -> int:
	var crossed := CosmicOrders.run(p, CosmicOrders.Kind.SITIO_PARED, dir)
	if crossed != CosmicOrders.NONE:
		return crossed
	var offset := (C.ANGLE_FULL_TURN - C.ANGLE_RIGHT_ANGLE) if dir > 0 else C.ANGLE_RIGHT_ANGLE
	var saved := p._angle_slots.duplicate()
	var d := _calc_room_in_front(p, (p.ground_angle + offset) & 0xFF, false)
	p._angle_slots = saved
	return d


## Redondeo a cuadrante de CalcRoomInFront y AnglePos: los 45° exactos se
## reparten con 0x1F/0x20 según el signo del ángulo.
static func round_quadrant(a: int) -> int:
	var neg := 1 if a >= C.ANGLE_HALF_TURN else 0
	var t: int
	if ((a + C.ANGLE_QUADRANT_ROUND) & 0xFF) < C.ANGLE_HALF_TURN:
		t = a + neg + C.ANGLE_QUADRANT_ROUND_LOW
	else:
		t = a - neg + C.ANGLE_QUADRANT_ROUND
	return t & C.ANGLE_QUADRANT_MASK


## AnglePos (Sonic_AnglePos): elige el modo por el cuadrante del ángulo
## (round_quadrant) y mira dos sensores con top_solid:
## - suelo ($00): A/B a (x -/+ radio_x, y + radio_y), FindFloor hacia abajo;
##   ajusta y += d. Velocidad para soltarse: |xsp|.
## - pared derecha ($C0, WalkVertR): (x + radio_y, y -/+ radio_x), FindWall
##   hacia la derecha; x += d. Velocidad: |ysp|.
## - techo ($80, WalkCeiling): (x +/- radio_x, y - radio_y), FindFloor hacia
##   arriba (eori #$F, volteo); y -= d. Velocidad: |xsp|.
## - pared izquierda ($40, WalkVertL): (x - radio_y, y -/+ radio_x), FindWall
##   hacia la izquierda (eori #$F, volteo); x -= d. Velocidad: |ysp|.
## Primary es el sensor de +radio_x en suelo/techo y el de -radio_x (arriba)
## en las paredes, como en el original.
##
## A544 (se aparta de S2): con el ángulo en una diagonal exacta de 45° los dos
## cuadrantes contiguos valen lo mismo y round_quadrant elige uno. Si ese modo
## suelta a Sonic, se prueba el otro; si tampoco hay suelo, queda el resultado
## del primero.
static func angle_pos(p: Player) -> bool:
	var native := p.collision_map.native_terrain() if p.collision_map != null else null
	if native != null:
		var out: PackedInt64Array = native.angle_pos(CosmicBody.pack(p))
		CosmicBody.write_angle_pos(p, out)
		return out[CosmicBody.Field.RESULTADO] != 0
	# "btst #3,status(a0) / beq.s +": de pie sobre un objeto, ángulos a 0 y
	# sin sensores de suelo (s2.asm, Sonic_AnglePos).
	if p.on_object:
		p._angle_slots[SLOT_PRIMARY] = 0
		p._angle_slots[SLOT_SECONDARY] = 0
		return false
	var angle := p.ground_angle
	var mode := round_quadrant(angle)
	var sunk := _angle_pos_in(p, mode)
	if not p.grounded and angle & C.ANGLE_DIAGONAL_MASK == C.ANGLE_QUADRANT_ROUND:
		_try_other_quadrant(p, angle, mode)
	return sunk


## Repite AnglePos en el otro cuadrante contiguo a la diagonal. Solo se queda el
## resultado si ahí hay suelo sin estar hundido.
static func _try_other_quadrant(p: Player, angle: int, mode: int) -> void:
	var lost_angle := p.ground_angle
	var lost_slots := p._angle_slots.duplicate()
	var lost_pushing := p.pushing
	var other := (angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if other == mode:
		other = (angle - C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	p.ground_angle = angle
	p.grounded = true
	if not _angle_pos_in(p, other) and p.grounded:
		return
	p.ground_angle = lost_angle
	p._angle_slots = lost_slots
	p.pushing = lost_pushing
	p.grounded = false


## Los dos sensores y el ajuste de AnglePos en el modo dado. True si Sonic está
## demasiado hundido para ajustarlo.
static func _angle_pos_in(p: Player, mode: int) -> bool:
	p._angle_slots[SLOT_PRIMARY] = C.SENSOR_ANGLE_INIT
	p._angle_slots[SLOT_SECONDARY] = C.SENSOR_ANGLE_INIT
	var px := p.pixel_x()
	var py := p.pixel_y()
	var d_p: int
	var d_s: int
	var speed: int
	if mode == C.ANGLE_QUADRANT_MASK:
		d_p = p._sensors.sense_right_wall(p.collision_map, p.collision_layer_index, px + p.height_radius, py - p.width_radius, SLOT_PRIMARY, true, p._angle_slots)
		d_s = p._sensors.sense_right_wall(p.collision_map, p.collision_layer_index, px + p.height_radius, py + p.width_radius, SLOT_SECONDARY, true, p._angle_slots)
		speed = p.ysp
	elif mode == C.ANGLE_HALF_TURN:
		d_p = p._sensors.sense_ceiling(p.collision_map, p.collision_layer_index, px + p.width_radius, py - p.height_radius, SLOT_PRIMARY, true, p._angle_slots)
		d_s = p._sensors.sense_ceiling(p.collision_map, p.collision_layer_index, px - p.width_radius, py - p.height_radius, SLOT_SECONDARY, true, p._angle_slots)
		speed = p.xsp
	elif mode == C.ANGLE_RIGHT_ANGLE:
		d_p = p._sensors.sense_left_wall(p.collision_map, p.collision_layer_index, px - p.height_radius, py - p.width_radius, SLOT_PRIMARY, true, p._angle_slots)
		d_s = p._sensors.sense_left_wall(p.collision_map, p.collision_layer_index, px - p.height_radius, py + p.width_radius, SLOT_SECONDARY, true, p._angle_slots)
		speed = p.ysp
	else:
		d_p = p._sensors.sense_floor(p.collision_map, p.collision_layer_index, px + p.width_radius, py + p.height_radius, SLOT_PRIMARY, true, p._angle_slots)
		d_s = p._sensors.sense_floor(p.collision_map, p.collision_layer_index, px - p.width_radius, py + p.height_radius, SLOT_SECONDARY, true, p._angle_slots)
		speed = p.xsp
	var dist := _sonic_angle(p, d_p, d_s)
	if dist == 0:
		return false
	if dist > 0:
		# mvabs.b del byte alto de la velocidad + 4, tope 14.
		var limit := mini(absi(speed >> C.SUBPIXEL_SHIFT) + C.GROUND_SNAP_SPEED_MARGIN, C.GROUND_SNAP_MAX_DISTANCE)
		if dist > limit:
			p.grounded = false
			p.pushing = false
			return false
	elif dist < C.GROUND_SNAP_MIN_DISTANCE:
		return true
	# Se ajusta solo la parte entera, como el original (el subpíxel se conserva).
	var d := dist << C.SUBPIXEL_SHIFT
	if mode == C.ANGLE_QUADRANT_MASK:
		p.x_sub += d
	elif mode == C.ANGLE_HALF_TURN:
		p.y_sub -= d
	elif mode == C.ANGLE_RIGHT_ANGLE:
		p.x_sub -= d
	else:
		p.y_sub += d
	return false


## Sonic_Angle: gana el sensor más cercano (empate: Secondary). Si su ángulo
## está marcado (255) o difiere 0x20 o más del actual, el ángulo actual se
## redondea al cuadrante. Devuelve la distancia elegida.
##
## A485 (se aparta de S2): cada celda guarda un solo ángulo y, en los cruces de
## los giros, un sensor que entra en la pista lee el de la cara contraria. Si
## difiere más de 0x40 del actual, el ángulo no cambia.
##
## A130 (se aparta de S2): si el 255 viene de un bloque lleno alcanzado tras
## cruzar una celda sin superficie en esa línea, y el ángulo de esa celda queda
## más cerca del actual que el cuadrante, vale el de la celda (con la misma
## regla de los 0x20). En los loops de Fusion la superficie pasa a ras de
## bloques llenos, que no tienen ángulo propio.
static func _sonic_angle(p: Player, d_primary: int, d_secondary: int) -> int:
	var slot := SLOT_SECONDARY
	var dist := d_secondary
	if d_secondary > d_primary:
		slot = SLOT_PRIMARY
		dist = d_primary
	var chosen: int = p._angle_slots[slot]
	var cardinal := (p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if chosen == C.FLAGGED_ANGLE:
		var crossed: int = p._sensors.crossed_angles[slot]
		if _angle_gap(p, crossed) < _angle_gap(p, cardinal):
			chosen = crossed
	if chosen == C.FLAGGED_ANGLE:
		p.ground_angle = cardinal
		return dist
	var gap := _angle_gap(p, chosen)
	# A485: más de 90 grados es la otra cara de una pista fina, no la que pisa.
	if gap > C.ANGLE_RIGHT_ANGLE:
		return dist
	p.ground_angle = cardinal if gap >= C.ANGLE_SNAP_THRESHOLD else chosen
	return dist


## Distancia (0..0x80) entre un ángulo y el actual, por el camino corto.
static func _angle_gap(p: Player, angle: int) -> int:
	var diff := (angle - p.ground_angle) & 0xFF
	if diff >= C.ANGLE_HALF_TURN:
		diff = (-diff) & 0xFF
	return diff


## CalcRoomOverHead: distancia al techo en la dirección a (ángulo + 0x80).
static func calc_room_over_head(p: Player, a: int) -> int:
	p._angle_slots[SLOT_PRIMARY] = a
	p._angle_slots[SLOT_SECONDARY] = a
	var q := (a + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == C.ANGLE_RIGHT_ANGLE:
		return p._sensors.check_left_ceiling_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots).x
	if q == C.ANGLE_HALF_TURN:
		return p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots).x
	if q == C.ANGLE_QUADRANT_MASK:
		return p._sensors.check_right_ceiling_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots).x
	return p._sensors.check_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots).x


# --- Sensores (delegados a player_sensors.gd, A53) -----------------------------

static func check_floor(p: Player) -> Vector3i:
	return p._sensors.check_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)


static func sense_ceiling(p: Player, sx: int, sy: int, slot: int, top: bool) -> int:
	return p._sensors.sense_ceiling(p.collision_map, p.collision_layer_index, sx, sy, slot, top, p._angle_slots)


static func sense_left_wall(p: Player, sx: int, sy: int, slot: int, top: bool) -> int:
	return p._sensors.sense_left_wall(p.collision_map, p.collision_layer_index, sx, sy, slot, top, p._angle_slots)


## Byte con signo (comparaciones cmp.b del original).
static func sbyte(v: int) -> int:
	return ((v & 0xFF) ^ 0x80) - 0x80


## Cambiadores de capa (objetos "path swapper"; corren después del jugador,
## como los objetos de Sonic 2). Se prueba el píxel del centro:
## - TO_A / TO_B: fijan la capa mientras el centro esté dentro.
## - TOGGLE: invierte la capa una sola vez al ENTRAR (fuera el frame anterior,
##   dentro ahora). Al crear el jugador se considera que estaba fuera de todos.
## La capa es estado del jugador, no del mapa (regla 6c).
static func layer_switchers(p: Player) -> void:
	if p.collision_map == null or not p.use_map_switchers:
		return
	var n := p.collision_map.switcher_count()
	if p._switcher_inside.size() != n:
		p._switcher_inside.resize(n)
		p._switcher_inside.fill(0)
	var px := p.pixel_x()
	var py := p.pixel_y()
	for i in n:
		var r := p.collision_map.switcher_rects[i]
		var inside := px >= r.position.x and px < r.end.x and py >= r.position.y and py < r.end.y
		var kind := p.collision_map.switcher_kinds[i]
		if inside:
			if kind == LevelCollisionMap.SwitcherKind.TO_A:
				p.collision_layer_index = LevelCollisionMap.Layer.A
			elif kind == LevelCollisionMap.SwitcherKind.TO_B:
				p.collision_layer_index = LevelCollisionMap.Layer.B
			elif p._switcher_inside[i] == 0:
				p.collision_layer_index = LevelCollisionMap.Layer.B if p.collision_layer_index == LevelCollisionMap.Layer.A else LevelCollisionMap.Layer.A
		p._switcher_inside[i] = 1 if inside else 0
