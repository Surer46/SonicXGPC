class_name PlayerAir
extends RefCounted
## Salto, aire y aterrizaje (Obj01_MdAir / Obj01_MdJump, Sonic_DoLevelCollision,
## Sonic_ResetOnFloor). Funciones estáticas sobre un jugador; el estado es suyo.

const C = preload("res://engine/physics_constants.gd")


## Sonic_Jump. Devuelve false si no salta (techo a menos de 6 px).
static func jump(p: Player) -> bool:
	var crossed := CosmicOrders.run(p, CosmicOrders.Kind.SALTA)
	if crossed != CosmicOrders.NONE:
		return crossed != 0
	var room := PlayerTerrain.calc_room_over_head(p, (p.ground_angle + C.ANGLE_HALF_TURN) & 0xFF)
	if room < C.JUMP_MIN_CEILING_ROOM:
		return false
	var a := (p.ground_angle - C.ANGLE_RIGHT_ANGLE) & 0xFF
	# Se SUMA a la velocidad que ya tenía (add.w d1,x_vel / add.w d0,y_vel).
	# Sonic_Jump: d2 = $680; bajo el agua $380 ("btst #6,status / move.w #$380,d2").
	var force := p.character.super_jump_force() if p.super_form.active else p.character.jump_force
	if p.underwater:
		force = p.character.uw_jump_force
	p.xsp += (MdTrig.cos_md(a) * force) >> C.SUBPIXEL_SHIFT
	p.ysp += (MdTrig.sin_md(a) * force) >> C.SUBPIXEL_SHIFT
	p.grounded = false
	p.pushing = false
	p.jumping = true
	p.ducking = false
	p.sound_requested.emit(SampleNames.JUMP)
	# Sonic_Jump pone primero los radios de pie (19/9). Si ya rodaba solo marca
	# rolljumping (Sonic_RollJump) y CONSERVA 19/9 sin y += 5; al caer,
	# Player.stand_up() no lo sube, porque la caja ya es la de pie (A362).
	p.set_stand_radii()
	if p.rolling:
		p.rolljumping = true
		return true
	p.rolling = true
	p.set_roll_radii()
	p.y_sub += p.roll_y_shift() << C.SUBPIXEL_SHIFT
	return true


## Orden: Sonic_JumpHeight -> Sonic_ChgJumpDir (con JumpPeakDecelerate al
## final) -> Sonic_LevelBound -> ObjectMoveAndFall (+ tope MAX_FALL_SPEED) ->
## Sonic_JumpAngle -> DoLevelCollision.
static func air_step(p: Player, input: InputState) -> void:
	if input.swap_pressed:
		p.character.swap_action(p)
	var start := p.character.air_begin(p, input)
	if start == CharacterMoves.AirStep.TAKEN:
		return
	# Cosmic Engine hace el resto del tick (movimiento_aire.h).
	if CosmicMoves.air_step(p, input, start):
		return
	# POWERED (vuelo): la velocidad vertical ya está puesta.
	var powered := start == CharacterMoves.AirStep.POWERED
	if not powered:
		_jump_height(p, input)
		# Sonic_JumpHeight llama aquí a la habilidad del personaje en el aire.
		if start != CharacterMoves.AirStep.LEAPT and input.jump_pressed:
			p.character.air_action(p, input)
	chg_jump_dir(p, input)
	PlayerLook.reset_scr_part2(p)   # Obj01_Jump_ResetScr (también tras rolljumping)
	jump_peak_decelerate(p)
	p.level_bound()
	# ObjectMoveAndFall: mueve con la velocidad vieja y luego suma gravedad.
	var dx := p.xsp
	var dy := p.ysp
	var steps := PlayerSubsteps.substep_count(dx, dy)
	# Bajo el agua S2 suma $38 y luego resta $28 ("btst #6,status / subi.w
	# #$28,y_vel" en Obj01_MdAir/MdJump): neto UW_GRAVITY = $10. Con pluma usa
	# FEATHER_GRAVITY o FEATHER_UW_GRAVITY sin acumular cambios.
	if not powered:
		p.ysp += air_gravity(p)
	if p.ysp > C.MAX_FALL_SPEED:
		p.ysp = C.MAX_FALL_SPEED
	_jump_angle(p)
	if steps == 1:
		var x0 := p.x_sub
		p.x_sub += dx
		p.y_sub += dy
		do_level_collision(p, x0)
		return
	for i in steps:
		var x0 := p.x_sub
		if dx != 0:
			p.x_sub += PlayerSubsteps.substep_delta(dx, i, steps)
		if dy != 0:
			p.y_sub += PlayerSubsteps.substep_delta(dy, i, steps)
		do_level_collision(p, x0)
		if p.grounded:
			break
		if p.xsp == 0:
			dx = 0
		if p.ysp == 0:
			dy = 0
		if dx == 0 and dy == 0:
			break


## Gravedad del aire según estado (agua y pluma). Se calcula en cada tick para
## no acumular restas/sumas al recoger dos plumas o cruzar el agua.
static func air_gravity(p: Player) -> int:
	if p.underwater:
		return C.FEATHER_UW_GRAVITY if p.feather else C.UW_GRAVITY
	return C.FEATHER_GRAVITY if p.feather else C.GRAVITY


## Sonic_JumpAngle: el ángulo vuelve hacia 0 de 2 en 2 ($01..$7F baja,
## $80..$FF sube; si cruza 0 queda en 0).
static func _jump_angle(p: Player) -> void:
	if p.ground_angle == 0:
		return
	if p.ground_angle < C.ANGLE_HALF_TURN:
		p.ground_angle = maxi(p.ground_angle - C.JUMP_ANGLE_STEP, 0)
	else:
		p.ground_angle += C.JUMP_ANGLE_STEP
		if p.ground_angle > 0xFF:
			p.ground_angle = 0


## Sonic_JumpHeight / Sonic_UpVelCap. d1 = -$400; bajo el agua -$200.
static func _jump_height(p: Player, input: InputState) -> void:
	if p.jumping:
		var cap := C.UW_JUMP_RELEASE_CAP if p.underwater else C.JUMP_RELEASE_CAP
		if p.ysp < -cap and not input.jump_held:
			p.ysp = -cap
	elif p.ysp < -C.UP_VEL_CAP:
		p.ysp = -C.UP_VEL_CAP


## Sonic_ChgJumpDir: aceleración en el aire con regla S3K/Mania (decisión de
## Zuy, 2026-12-08, docs/DECISIONES.md, A44). En la dirección del movimiento:
## si xsp ya está en o por encima de PlayerSpeeds.top_speed(), no se acelera ni
## se recorta; si está por debajo, se suma acc y se recorta al tope. La
## aceleración contraria (frenar en el aire) no cambia. Tras un salto desde rodar
## (rolljumping) no hay control (bne.s Obj01_Jump_ResetScr); JumpPeakDecelerate
## sí corre. d6 = Sonic_top_speed, d5 = Sonic_acceleration asl 1 ($300 y $C
## bajo el agua).
static func chg_jump_dir(p: Player, input: InputState) -> void:
	if p.rolljumping:
		return
	var acc := PlayerSpeeds.air_accel(p)
	var top := PlayerSpeeds.top_speed(p)
	if input.left:
		p.facing_left = true
		if p.xsp > -top:
			p.xsp = maxi(p.xsp - acc, -top)
	if input.right:
		p.facing_left = false
		if p.xsp < top:
			p.xsp = mini(p.xsp + acc, top)


## Sonic_JumpPeakDecelerate: con -1024 <= ysp <= -1, xsp -= xsp asr 5 sin
## cruzar 0.
static func jump_peak_decelerate(p: Player) -> void:
	if p.ysp < -C.AIR_DRAG_YSP_LIMIT or p.ysp >= 0:
		return
	var d := p.xsp >> C.AIR_DRAG_SHIFT
	if d == 0:
		return
	if p.xsp > 0:
		p.xsp = maxi(p.xsp - d, 0)
	else:
		var r := p.xsp - d
		p.xsp = r if r < 0 else 0


## Sonic_DoLevelCollision: elige qué sensores mirar según la dirección de
## movimiento ((CalcAngle(xsp, ysp) - 0x20) & 0xC0).
## x0 es la x antes de este paso: a ella vuelve si un saliente no le deja sitio.
static func do_level_collision(p: Player, x0 := p.x_sub) -> void:
	if CosmicMoves.level_collision(p, x0):
		return
	var q := (MdTrig.calc_angle(p.xsp, p.ysp) - C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	if q == C.ANGLE_RIGHT_ANGLE:
		var dl := p._sensors.check_left_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p._angle_slots)
		if dl < 0:
			p.x_sub -= dl << C.SUBPIXEL_SHIFT
			p.xsp = 0
			p.gsp = p.ysp
			return
		_hit_ceiling_or_floor(p, x0)
	elif q == C.ANGLE_HALF_TURN:
		_air_walls(p)
		var c := p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
		if c.x < 0:
			_push_out_of_ceiling(p, -c.x, x0)
			if ((c.z + C.LANDING_STEEP_OFFSET) & C.LANDING_STEEP_MASK) == 0 or not PlayerSurface.runnable(p, c.z):
				p.ysp = 0
			else:
				# Sonic_HitCeiling2: techo empinado -> aterriza en él.
				p.ground_angle = c.z
				reset_on_floor(p)
				p.gsp = p.ysp if c.z < C.ANGLE_HALF_TURN else -p.ysp
	elif q == C.ANGLE_QUADRANT_MASK:
		var dr := p._sensors.check_right_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p._angle_slots)
		if dr < 0:
			p.x_sub += dr << C.SUBPIXEL_SHIFT
			p.xsp = 0
			p.gsp = p.ysp
			return
		_hit_ceiling_or_floor(p, x0)
	else:
		_air_walls(p)
		var f := p._sensors.check_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
		if f.x >= 0:
			return
		var lim := PlayerTerrain.sbyte(-(PlayerTerrain.sbyte(p.ysp >> C.SUBPIXEL_SHIFT) + C.LANDING_SANITY_MARGIN))
		if PlayerTerrain.sbyte(f.x) < lim and PlayerTerrain.sbyte(f.y) < lim:
			return
		land(p, f.x, f.z)


## Paredes izquierda y derecha en el aire (caída o subida).
static func _air_walls(p: Player) -> void:
	var dl := p._sensors.check_left_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p._angle_slots)
	if dl < 0:
		p.x_sub -= dl << C.SUBPIXEL_SHIFT
		p.xsp = 0
	var dr := p._sensors.check_right_wall_dist(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p._angle_slots)
	if dr < 0:
		p.x_sub += dr << C.SUBPIXEL_SHIFT
		p.xsp = 0


## A257: baja de un techo; si no cabe entre él y el suelo, es una pared.
static func _push_out_of_ceiling(p: Player, pixels: int, x0: int) -> void:
	if not PlayerTerrain.push_down(p, pixels):
		p.x_sub = x0
		p.xsp = 0


## Sonic_HitCeiling / Sonic_HitFloor (movimiento casi horizontal).
static func _hit_ceiling_or_floor(p: Player, x0: int) -> void:
	var c := p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
	if c.x < 0:
		_push_out_of_ceiling(p, -c.x, x0)
		if p.ysp < 0:
			p.ysp = 0
		return
	if p.ysp < 0:
		return
	var f := p._sensors.check_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
	if f.x >= 0:
		return
	var angle := f.z
	if PlayerSurface.is_steep(angle) and not PlayerSurface.runnable(p, angle):
		# A257: no es una superficie para correr; como suelo llano solo si lo
		# tocado está dentro del margen de un aterrizaje.
		if -f.x > (p.ysp >> C.SUBPIXEL_SHIFT) + C.LANDING_SANITY_MARGIN:
			return
		angle = 0
	p.y_sub += f.x << C.SUBPIXEL_SHIFT
	p.ground_angle = angle
	reset_on_floor(p)
	p.ysp = 0
	p.gsp = p.xsp


## Aterrizaje (rama de caída de DoLevelCollision): gsp según el rango del ángulo.
static func land(p: Player, dist: int, angle: int) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.ATERRIZA, dist, angle) != CosmicOrders.NONE:
		return
	# A257: un ángulo empinado solo vale si el terreno es de verdad así ahí.
	if PlayerSurface.is_steep(angle) and not PlayerSurface.runnable(p, angle):
		if PlayerTerrain.push_off_wall_ledge(p):
			return
		angle = 0
	p.y_sub += dist << C.SUBPIXEL_SHIFT
	p.ground_angle = angle
	reset_on_floor(p)
	if ((angle + C.LANDING_STEEP_OFFSET) & C.LANDING_STEEP_MASK) != 0:
		p.xsp = 0
		if p.ysp > C.LANDING_STEEP_YSP_CAP:
			p.ysp = C.LANDING_STEEP_YSP_CAP
		p.gsp = p.ysp if angle < C.ANGLE_HALF_TURN else -p.ysp
		_slide_down_wall(p)
	elif ((angle + C.LANDING_SLOPE_OFFSET) & C.LANDING_SLOPE_MASK) != 0:
		p.ysp >>= 1
		p.gsp = p.ysp if angle < C.ANGLE_HALF_TURN else -p.ysp
	else:
		p.ysp = 0
		p.gsp = p.xsp


## A354: cayó en la curva de una pared apretando hacia ella: baja resbalando sin
## que esa dirección lo frene, y mira hacia donde va.
static func _slide_down_wall(p: Player) -> void:
	var against := p.last_input.right if p.gsp < 0 else p.last_input.left
	if p.gsp == 0 or not against:
		return
	p.move_lock = maxi(p.move_lock, C.LANDING_WALL_SLIDE_LOCK)
	p.facing_left = p.gsp < 0


## Sonic_ResetOnFloor: vuelve a los radios de pie y limpia el estado de salto.
static func reset_on_floor(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.POSA) != CosmicOrders.NONE:
		return
	# A257: si no cabe de pie, sigue rodando.
	if p.rolling and not p.in_roll_tunnel and PlayerTerrain.can_stand(p):
		p.stand_up()
	p.grounded = true
	p.pushing = false
	p.jumping = false
	p.rolljumping = false
	p.chain_bonus = 0
	# Sonic_ResetOnFloor reinicia la animación (Walk) al aterrizar, también
	# sobre un objeto: el resorte deja de dibujarse. Solo dibujo.
	p.spring_launched = false
	p.character.land(p)
