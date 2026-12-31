class_name PlayerGround
extends RefCounted
## Movimiento en el suelo (Obj01_MdNormal): andar, frenar, pendientes y avance
## sobre el terreno. Funciones estáticas sobre un jugador; el estado es suyo.

const C = preload("res://engine/physics_constants.gd")


## Orden de Obj01_MdNormal: Sonic_CheckSpindash (si carga o suelta, termina
## el frame) -> Sonic_Jump (si salta, termina el frame) -> Sonic_SlopeResist ->
## Sonic_Move (MoveLeft, MoveRight, fricción, Traction, CheckWallsOnGround) ->
## Sonic_Roll -> Sonic_LevelBound -> ObjectMove -> AnglePos -> SlopeRepel.
static func ground_step(p: Player, input: InputState) -> void:
	if p.character.ground_action(p, input):
		return
	# Cosmic Engine hace el resto del tick (movimiento_suelo.h).
	if CosmicMoves.ground_step(p, input):
		return
	if PlayerRoll.check_spindash(p, input):
		return
	if input.jump_pressed and PlayerAir.jump(p):
		return
	slope_resist(p)
	_move(p, input)
	PlayerRoll.roll(p, input)
	p.level_bound()
	var x0 := p.x_sub
	var y0 := p.y_sub
	var angle0 := p.ground_angle
	var sink0 := head_sink(p)
	var dx := p.xsp
	var dy := p.ysp
	p.x_sub += dx
	p.y_sub += dy
	if PlayerRamps.try_ramp(p):
		return
	follow_ground(p, x0, y0, angle0, dx, dy, false)
	floor_under_wall(p, x0, y0, angle0)
	body_clip_guard(p, x0, y0, angle0, sink0)
	slope_repel(p)


## AnglePos tras moverse desde (x0, y0, angle0), con sus dos repeticiones en
## pasos cortos: si queda hundido (A51) y si aun así se suelta o se para en una
## curva (A507).
static func follow_ground(p: Player, x0: int, y0: int, angle0: int, dx: int, dy: int, cap_roll_xsp: bool) -> void:
	var gsp0 := p.gsp
	if PlayerTerrain.angle_pos(p):
		ground_substep_retry(p, x0, y0, angle0, dx, dy, cap_roll_xsp)
	if not p.grounded or (p.gsp == 0 and gsp0 != 0):
		TrackFollow.keep_on_track(p, x0, y0, angle0, gsp0)


## A51: si angle_pos descartó el ajuste por dist < GROUND_SNAP_MIN_DISTANCE
## (Sonic quedó hundido tras un paso grande, p. ej. al pasar de rampa rápida a
## suelo plano), repite el desplazamiento desde (x0, y0, angle0) en subpasos de
## a lo sumo SUBSTEP_MAX_PX, recalculando xsp/ysp desde gsp si cambia el ángulo.
static func ground_substep_retry(p: Player, x0: int, y0: int, angle0: int, dx: int, dy: int, cap_roll_xsp: bool) -> void:
	var steps := PlayerSubsteps.substep_count(dx, dy)
	p.x_sub = x0
	p.y_sub = y0
	p.ground_angle = angle0
	var cur_dx := dx
	var cur_dy := dy
	for i in steps:
		var good_x := p.x_sub
		var good_y := p.y_sub
		var good_angle := p.ground_angle
		p.x_sub += PlayerSubsteps.substep_delta(cur_dx, i, steps)
		p.y_sub += PlayerSubsteps.substep_delta(cur_dy, i, steps)
		var prev_angle := p.ground_angle
		if PlayerTerrain.angle_pos(p):
			if PlayerTerrain.center_in_solid(p):
				p.x_sub = good_x
				p.y_sub = good_y
				p.ground_angle = good_angle
				p.gsp = 0
				p.xsp = 0
				p.ysp = 0
				return
			continue
		if not p.grounded:
			return
		if p.ground_angle != prev_angle:
			traction(p)
			if cap_roll_xsp:
				p.xsp = clampi(p.xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
			cur_dx = p.xsp
			cur_dy = p.ysp


## A257: bajando por una pared, sus sensores miran de lado y no ven el suelo que
## hay delante. Si queda más cerca del centro que de pie, pasa a modo suelo.
## A556: en una esquina de pared a piso plano, Sonic se detiene (y se desenrolla
## si iba rodando). En una curva continua (cuarto de tubo, giro) conserva la
## velocidad.
static func floor_under_wall(p: Player, x0: int = 0, y0: int = 0, angle0: int = -1) -> void:
	if not p.grounded or p.collision_map == null:
		return
	var mode := PlayerTerrain.round_quadrant(p.ground_angle)
	if mode != C.ANGLE_RIGHT_ANGLE and mode != C.ANGLE_QUADRANT_MASK:
		return
	# El sentido lo da gsp: ysp ya puede venir recortada por el propio suelo.
	if (p.gsp >= 0) if mode == C.ANGLE_QUADRANT_MASK else (p.gsp <= 0):
		return
	var saved: int = p._angle_slots[PlayerSensors.SLOT_PRIMARY]
	var d := p._sensors.sense_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y() + p.width_radius, PlayerSensors.SLOT_PRIMARY, false, p._angle_slots)
	p._angle_slots[PlayerSensors.SLOT_PRIMARY] = saved
	# Sobre una curva seguida (más de 45°) el suelo bajo el centro queda a más
	# de height_radius; más cerca, es un suelo atravesado en el camino.
	if d >= p.height_radius - p.width_radius:
		return
	var start_x := x0 if angle0 >= 0 else p.x_sub
	var start_y := y0 if angle0 >= 0 else p.y_sub
	var start_angle := angle0 if angle0 >= 0 else p.ground_angle
	var floor_y := p.pixel_y() + p.width_radius + d
	var curved := TrackFollow.curves_to_floor(p, start_x, start_y, start_angle, p.gsp, floor_y)
	# De pie el centro queda a height_radius del suelo.
	p.y_sub += (d + p.width_radius - p.height_radius) << C.SUBPIXEL_SHIFT
	p.ground_angle = 0
	if curved:
		traction(p)
		return
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	if p.rolling:
		PlayerRoll.roll_stop_if_still(p)


## A50: defecto del original que no se migra (S2 no mira el techo en el suelo).
## Si tras moverse y ajustarse al suelo (modo suelo) un techo o saliente deja el
## centro del cuerpo dentro del sólido, se deshace el avance de este tick y se
## detiene como contra una pared. Una cabeza que apenas roza un techo bajo (menos
## de height_radius - BODY_CLIP_MARGIN px) sigue permitida, como en S2.
## A507: si el paso largo se ha metido en una curva cerrada y en pasos cortos la
## pista sigue, no se detiene.
static func body_clip_guard(p: Player, x0: int, y0: int, angle0: int, sink0: int) -> void:
	if not _clips_body(p, sink0):
		return
	if TrackFollow.keep_on_track(p, x0, y0, angle0, p.gsp) and not _clips_body(p, sink0):
		return
	p.x_sub = x0
	p.y_sub = y0
	p.ground_angle = angle0
	p.grounded = true
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.pushing = true


static func _clips_body(p: Player, sink0: int) -> bool:
	if not p.grounded or p.on_object or PlayerTerrain.round_quadrant(p.ground_angle) != 0:
		return false
	var sink := head_sink(p)
	# Solo si se hunde más que antes de moverse: así, ya dentro, puede salir.
	return sink >= p.height_radius - C.BODY_CLIP_MARGIN and sink > sink0


## Píxeles que la cabeza está hundida en el sólido (<= 0 si no). No toca _angle_slots.
static func head_sink(p: Player) -> int:
	var saved := p._angle_slots.duplicate()
	var c := p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
	p._angle_slots = saved
	return -c.x


## Sonic_Move. Con move_lock no se lee izquierda/derecha ni se agacha, pero la
## fricción sí mira los botones sostenidos (Obj01_UpdateSpeedOnGround usa
## Ctrl_1_Held_Logical sin mirar move_lock).
## Bias de cámara (A5): move_lock, pendiente o gsp != 0 -> Obj01_ResetScr;
## quieto en plano -> Sonic_Lookup / Sonic_Duck.
static func _move(p: Player, input: InputState) -> void:
	_update_skid(p, input)
	if p.move_lock != 0:
		PlayerLook.reset_scr(p)
	else:
		if input.left:
			move_left(p)
		if input.right:
			move_right(p)
		if input.left or input.right:
			p.ducking = false
		# Quieto en suelo plano: anim Wait; con abajo (y sin arriba), Duck
		# (Sonic_Lookup / Sonic_Duck). Sonic_Balance (s2.asm, Sonic_Move)
		# corre ANTES, con la posición previa al movimiento, igual que en
		# S2: en el borde (balance != 0) salta Sonic_Lookup / Sonic_Duck y
		# llama a Obj01_ResetScr, así que no se agacha (sin ducking no hay
		# spindash) y la cámara no se mueve con arriba/abajo. El equilibrio
		# sigue siendo solo dibujo; lo único que afecta a la física es ese
		# salto de Lookup/Duck.
		if ((p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) == 0 and p.gsp == 0:
			PlayerTerrain.update_balance(p)
			if p.balance != 0:
				p.ducking = false
				PlayerLook.reset_scr(p)
			else:
				p.ducking = input.down and not input.up
				PlayerLook.lookup(p, input)
		else:
			PlayerLook.reset_scr(p)
	if not input.left and not input.right and not p.board.riding:
		friction(p)
	traction(p)
	PlayerTerrain.check_walls_on_ground(p)


## Empieza a frenar al pulsar contra el movimiento a velocidad alta y sigue
## mientras se mantenga.
static func _update_skid(p: Player, input: InputState) -> void:
	var against := (p.gsp > 0 and input.left and not input.right) or (p.gsp < 0 and input.right and not input.left)
	var now := p.move_lock == 0 and against and (p.skidding or absi(p.gsp) >= C.SKID_MIN_SPEED)
	if now and not p.skidding:
		p.sound_requested.emit(SampleNames.SKID)
	p.skidding = now


## Sonic_SlopeRepel: con move_lock activo solo lo descuenta. Si no, en pared o
## techo ((ángulo + $20) & $C0 != 0) con |gsp| < $280 se suelta del suelo:
## gsp = 0, en el aire, move_lock = 30. Corre aunque AnglePos ya lo haya
## soltado (como el original).
static func slope_repel(p: Player) -> void:
	if p.move_lock != 0:
		p.move_lock -= 1
		return
	if ((p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) == 0:
		return
	if absi(p.gsp) >= C.SLOPE_REPEL_MIN_SPEED:
		return
	p.gsp = 0
	p.grounded = false
	p.move_lock = C.MOVE_LOCK_FRAMES


## Sonic_SlopeResist: gsp += (sin(ángulo) * 0x20) >> 8. No actúa en techos
## (((ángulo + 0x60) & 0xFF) >= 0xC0) ni con gsp == 0 (quieto).
static func slope_resist(p: Player) -> void:
	if ((p.ground_angle + C.SLOPE_RESIST_OFFSET) & 0xFF) >= C.SLOPE_RESIST_LIMIT:
		return
	if p.gsp == 0:
		return
	p.gsp += (MdTrig.sin_md(p.ground_angle) * C.SLOPE_FACTOR_NORMAL) >> C.SUBPIXEL_SHIFT


## Sonic_MoveLeft / Sonic_TurnLeft.
static func move_left(p: Player) -> void:
	if p.gsp > 0:
		# TurnLeft: sub.w d4,d0 / bcc: solo si el resultado es < 0 pasa a -0x80.
		p.gsp -= PlayerSpeeds.decel(p)
		if p.gsp < 0:
			p.gsp = -C.DECEL_QUIRK_SPEED
		return
	if not p.facing_left:
		p.facing_left = true
		p.pushing = false
	var g := p.gsp - PlayerSpeeds.accel(p)
	if g <= -PlayerSpeeds.top_speed(p):
		# Por encima de la velocidad máxima se conserva (no se acelera más).
		g += PlayerSpeeds.accel(p)
		if g > -PlayerSpeeds.top_speed(p):
			g = -PlayerSpeeds.top_speed(p)
	p.gsp = g


## Sonic_MoveRight / Sonic_TurnRight.
static func move_right(p: Player) -> void:
	if p.gsp < 0:
		# TurnRight: add.w d4,d0 / bcc: si el resultado es >= 0 pasa a +0x80.
		p.gsp += PlayerSpeeds.decel(p)
		if p.gsp >= 0:
			p.gsp = C.DECEL_QUIRK_SPEED
		return
	if p.facing_left:
		p.facing_left = false
		p.pushing = false
	var g := p.gsp + PlayerSpeeds.accel(p)
	if g >= PlayerSpeeds.top_speed(p):
		g -= PlayerSpeeds.accel(p)
		if g < PlayerSpeeds.top_speed(p):
			g = PlayerSpeeds.top_speed(p)
	p.gsp = g


## Sonic_Move sin izquierda ni derecha: fricción hacia 0 sin cruzarlo.
static func friction(p: Player) -> void:
	if p.gsp > 0:
		p.gsp = maxi(p.gsp - PlayerSpeeds.friction_value(p), 0)
	elif p.gsp < 0:
		p.gsp = mini(p.gsp + PlayerSpeeds.friction_value(p), 0)


## Obj01_Traction: xsp = (gsp * cos) >> 8, ysp = (gsp * sin) >> 8 (asr.l #8).
static func traction(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.TRACCION) != CosmicOrders.NONE:
		return
	p.xsp = (p.gsp * MdTrig.cos_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
	p.ysp = (p.gsp * MdTrig.sin_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
