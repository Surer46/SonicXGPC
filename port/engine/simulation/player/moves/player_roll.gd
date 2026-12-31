class_name PlayerRoll
extends RefCounted
## Rodar y spindash (Obj01_MdRoll, Sonic_Roll, Sonic_CheckSpindash) y túneles de
## rodar (A191, A253).
##
## Funciones estáticas sobre un Player: el estado (rolling, spindash,
## spindash_counter, in_roll_tunnel) permanece en el jugador (regla 6c).

const C = preload("res://engine/physics_constants.gd")


## Orden de Obj01_MdRoll: Sonic_Jump -> Sonic_RollRepel -> Sonic_RollSpeed
## (frenado, fricción, desenrollar, SetRollSpeeds, CheckWallsOnGround) ->
## Sonic_LevelBound -> ObjectMove -> AnglePos -> SlopeRepel.
static func roll_step(p: Player, input: InputState) -> void:
	if CosmicMoves.roll_step(p, input):
		return
	if input.jump_pressed and PlayerAir.jump(p):
		return
	roll_repel(p)
	_roll_speed(p, input)
	p.level_bound()
	var x0 := p.x_sub
	var y0 := p.y_sub
	var angle0 := p.ground_angle
	var sink0 := PlayerGround.head_sink(p)
	var dx := p.xsp
	var dy := p.ysp
	p.x_sub += dx
	p.y_sub += dy
	if PlayerRamps.try_ramp(p):
		return
	PlayerGround.follow_ground(p, x0, y0, angle0, dx, dy, true)
	PlayerGround.floor_under_wall(p, x0, y0, angle0)
	PlayerGround.body_clip_guard(p, x0, y0, angle0, sink0)
	PlayerGround.slope_repel(p)


## SonicKnux_Roll (Sonic 3): sin izquierda/derecha y con abajo, en el suelo y
## sin rodar: con |gsp| >= $100 empieza a rodar (radios 14/7, y += 5); con
## |gsp| < $100 se agacha aunque se siga moviendo (salvo con move_lock o en
## equilibrio en un borde). Al soltar abajo deja de estar agachado.
static func roll(p: Player, input: InputState) -> void:
	if input.left or input.right or not input.down:
		if p.move_lock == 0:
			p.ducking = false
		return
	if p.rolling:
		return
	if absi(p.gsp) < C.ROLL_MIN_SPEED:
		if p.move_lock == 0 and (p.gsp != 0 or p.balance == 0):
			p.ducking = not input.up
		return
	start_rolling(p)
	p._restart_sound(SampleNames.SPIN)


## Como en S2 (Sonic_Roll, Spin Dash): el centro baja en y, con cualquier ángulo.
static func start_rolling(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.RUEDA) != CosmicOrders.NONE:
		return
	p.y_sub += _curl(p)


## Cuando es un objeto el que hace rodar (tubo curvo, túnel), el centro va hacia
## la superficie según el modo del suelo (se aparta de S2). Bajarlo en y en una
## pared lo separa de ella y las sondas lo sueltan en el tick siguiente. En el
## aire, como start_rolling.
static func start_rolling_on_surface(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.RUEDA_EN_SUPERFICIE) != CosmicOrders.NONE:
		return
	var mode := PlayerTerrain.round_quadrant(p.ground_angle) if p.grounded else 0
	var shift := _curl(p)
	match mode:
		C.ANGLE_RIGHT_ANGLE:
			p.x_sub -= shift
		C.ANGLE_QUADRANT_MASK:
			p.x_sub += shift
		C.ANGLE_HALF_TURN:
			p.y_sub -= shift
		_:
			p.y_sub += shift


## Pasa a rodar sin mover el centro; devuelve lo que hay que moverlo (subpíxeles)
## para que los pies sigan en su sitio.
static func _curl(p: Player) -> int:
	p.rolling = true
	p.ducking = false
	p.set_roll_radii()
	return p.roll_y_shift() << C.SUBPIXEL_SHIFT


## Sonic_RollRepel: d0 = (sin * $50) >> 8; si va contra el movimiento
## (cuesta arriba) se divide con asr 2. No actúa en techos. No mira gsp == 0.
static func roll_repel(p: Player) -> void:
	if ((p.ground_angle + C.SLOPE_RESIST_OFFSET) & 0xFF) >= C.SLOPE_RESIST_LIMIT:
		return
	var d := (MdTrig.sin_md(p.ground_angle) * C.SLOPE_FACTOR_ROLL_DOWN) >> C.SUBPIXEL_SHIFT
	if p.gsp >= 0:
		if d < 0:
			d >>= C.ROLL_REPEL_UP_SHIFT
	elif d >= 0:
		d >>= C.ROLL_REPEL_UP_SHIFT
	p.gsp += d


## Sonic_RollSpeed + Sonic_SetRollSpeeds.
static func _roll_speed(p: Player, input: InputState) -> void:
	roll_input_friction(p, input)
	roll_stop_if_still(p)
	_push_under_low_ceiling(p, input)
	PlayerLook.reset_scr_part2(p)   # Obj01_Roll_ResetScr, antes de Sonic_SetRollSpeeds
	p.ysp = (p.gsp * MdTrig.sin_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
	p.xsp = clampi((p.gsp * MdTrig.cos_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)
	PlayerTerrain.check_walls_on_ground(p)


## Frenado con la dirección contraria y fricción de rodar.
static func roll_input_friction(p: Player, input: InputState) -> void:
	if p.move_lock == 0:
		if input.left:
			_roll_left(p)
		if input.right:
			_roll_right(p)
	# Fricción de rodar ($6 = aceleración / 2; bajo el agua 3) hacia 0, siempre.
	var rf := PlayerSpeeds.roll_friction(p)
	if p.gsp > 0:
		p.gsp = maxi(p.gsp - rf, 0)
	elif p.gsp < 0:
		p.gsp = mini(p.gsp + rf, 0)


static func roll_stop_if_still(p: Player) -> void:
	if p.gsp == 0 and not p.in_roll_tunnel and PlayerTerrain.can_stand(p):
		# Sonic_CheckRollStop: se desenrolla (radios de pie, y -= shift).
		p.stand_up()


## A257: parado y sin sitio para ponerse de pie sigue rodando; la dirección le
## da un empujón para salir (S2: "inertia = $200" al rodar parado).
static func _push_under_low_ceiling(p: Player, input: InputState) -> void:
	if p.gsp != 0 or not p.rolling or p.in_roll_tunnel or p.move_lock != 0:
		return
	if input.left != input.right:
		p.gsp = -C.ROLL_LOW_CEILING_PUSH if input.left else C.ROLL_LOW_CEILING_PUSH
		p.facing_left = input.left


## Sonic_RollLeft: rodando a la derecha, frena $20; si gsp < $20 (sub.w con
## acarreo) pasa a -$80. Quieto o a la izquierda: solo mira a la izquierda.
static func _roll_left(p: Player) -> void:
	if p.gsp <= 0:
		p.facing_left = true
		return
	if p.gsp < C.ROLL_DECEL:
		p.gsp = -C.ROLL_DECEL_QUIRK_SPEED
	else:
		p.gsp -= C.ROLL_DECEL


## Sonic_RollRight: rodando a la izquierda, frena $20; si gsp >= -$20 (add.w
## con acarreo) pasa a +$80. Quieto o a la derecha: solo mira a la derecha.
static func _roll_right(p: Player) -> void:
	if p.gsp >= 0:
		p.facing_left = false
		return
	if p.gsp >= -C.ROLL_DECEL:
		p.gsp = C.ROLL_DECEL_QUIRK_SPEED
	else:
		p.gsp += C.ROLL_DECEL


## Sonic_CheckSpindash / Sonic_UpdateSpindash. Devuelve true si el frame
## termina aquí (addq.l #4,sp): solo corren Sonic_LevelBound y AnglePos.
## Al soltar pone el retraso de cámara de la rama original (sin fixBugs):
## Horiz_scroll_delay_val = $2000 - (((gsp - $800) * 2) & $1F00), con gsp
## antes de negarlo. Cargando y soltando corre Obj01_Spindash_ResetScr; al
## empezar a cargar no.
static func check_spindash(p: Player, input: InputState) -> bool:
	if p.spindash:
		if not input.down:
			# Soltar: radios de rodar, y += 5, gsp de SpindashSpeeds.
			p.spindash = false
			start_rolling(p)
			p.gsp = C.SPINDASH_BASE_SPEED + C.SPINDASH_SPEED_STEP * (p.spindash_counter >> C.SPINDASH_CHARGE_INDEX_SHIFT)
			p.horiz_scroll_delay = C.SPINDASH_CAMERA_DELAY_BASE - (((p.gsp - C.SPINDASH_BASE_SPEED) * 2) & C.SPINDASH_CAMERA_DELAY_MASK)
			if p.facing_left:
				p.gsp = -p.gsp
			p.sound_stopped.emit(SampleNames.SPINDASH)
			p.sound_requested.emit(SampleNames.SPINDASH_RELEASE)
		else:
			# Cargando: decae (lsr #5) y cada salto suma $200 (tope $800).
			if p.spindash_counter != 0:
				p.spindash_counter -= p.spindash_counter >> C.SPINDASH_DECAY_SHIFT
			if input.jump_pressed:
				p.spindash_counter = mini(p.spindash_counter + C.SPINDASH_CHARGE_ADD, C.SPINDASH_CHARGE_MAX)
				p._restart_sound(SampleNames.SPINDASH)
		PlayerLook.reset_scr_part2(p)   # Obj01_Spindash_ResetScr
	else:
		if not p.ducking or not input.jump_pressed:
			return false
		p.spindash = true
		p.spindash_counter = 0
		p.ducking = false
		p._restart_sound(SampleNames.SPINDASH)
	p.level_bound()
	PlayerTerrain.angle_pos(p)
	return true


## A191 (#2043/#2045/#2046): entra en un túnel. Se cancela la carga en curso y
## queda rodando.
static func enter_roll_tunnel(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.ENTRA_TUNEL) != CosmicOrders.NONE:
		return
	p.in_roll_tunnel = true
	p.character.cancel_charge()
	p.spindash = false
	p.spindash_counter = 0
	p.ducking = false
	p.skidding = false
	if not p.rolling:
		start_rolling_on_surface(p)
	p.sound_requested.emit(SampleNames.SPINDASH)


## A191 (#2042): sale del túnel y recupera el control; sigue rodando.
static func exit_roll_tunnel(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.SALE_TUNEL) != CosmicOrders.NONE:
		return
	p.in_roll_tunnel = false
	p.sound_requested.emit(SampleNames.DASH)
