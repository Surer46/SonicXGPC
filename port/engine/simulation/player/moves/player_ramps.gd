class_name PlayerRamps
extends RefCounted
## Sacacorchos y rampas del jugador (A35; F9 G218, F10 G214; A53).
##
## Funciones estáticas sobre un Player: el estado (ramp, ramp_pos, ramp_query)
## permanece en el jugador porque también lo leen y escriben Level,
## PlayerAnimator y las pruebas.

const C = preload("res://engine/physics_constants.gd")


## Tras moverse en el suelo y antes de AnglePos: si el jugador entra en una
## rampa, ella pone la posición en lugar del mapa.
static func try_ramp(p: Player) -> bool:
	if not p.ramp_query.is_valid() or p.on_object:
		return false
	var entry: Array = p.ramp_query.call(p)
	if entry.is_empty():
		return false
	p.ramp = entry[0]
	p.ramp_pos = entry[1]
	p.pushing = false
	_ramp_force_roll(p)
	ramp_place(p)
	if p.ramp.is_horizontal_corkscrew():
		if p.move_lock != 0:
			p.move_lock -= 1
	else:
		PlayerGround.slope_repel(p)
		_ramp_check_detach(p)
	return true


## En las cintas a cuadros Sonic va hecho bolita (A200): al entrar en una pieza
## y al pasar a otra encadenada (next o prev), sin mirar la dirección.
static func _ramp_force_roll(p: Player) -> void:
	if p.ramp.forces_roll() and not p.rolling:
		PlayerRoll.start_rolling(p)


## Un tick sobre una rampa: la física de pendiente de correr o de rodar, sin
## sensores del mapa, y el avance por la trayectoria. En el sacacorchos
## horizontal ('Active 54', A45b) avanza en X sin pendiente ni fricción.
static func ramp_step(p: Player, input: InputState) -> void:
	if input.jump_pressed and p.ramp.allows_jump() and PlayerAir.jump(p):
		p.ramp = null
		return
	if p.ramp.is_horizontal_corkscrew():
		_corkscrew_step(p, input)
		return
	if p.rolling:
		PlayerRoll.roll_repel(p)
		PlayerRoll.roll_input_friction(p, input)
		PlayerRoll.roll_stop_if_still(p)
		PlayerLook.reset_scr_part2(p)
	else:
		PlayerGround.slope_resist(p)
		if p.move_lock == 0:
			if input.left:
				PlayerGround.move_left(p)
			if input.right:
				PlayerGround.move_right(p)
		if not input.left and not input.right:
			PlayerGround.friction(p)
		PlayerLook.reset_scr(p)
		PlayerRoll.roll(p, input)
	# Flag 0 encendido: la máscara deja de ser sólida y Sonic cae.
	if not p.ramp.accepts(p.gsp):
		PlayerGround.traction(p)
		_ramp_leave(p, false)
		p.x_sub += p.xsp
		p.y_sub += p.ysp
		return
	p.ramp_pos += p.gsp
	if p.ramp_pos > p.ramp.length():
		if p.ramp.next != null and p.ramp.next.accepts(p.gsp):
			p.ramp_pos -= p.ramp.length()
			p.ramp = p.ramp.next
			_ramp_force_roll(p)
		else:
			_ramp_exit(p, p.ramp.length(), p.ramp_pos - p.ramp.length(), p.ramp.end_is_ground())
			return
	elif p.ramp_pos < 0:
		if p.ramp.prev != null and p.ramp.prev.accepts(p.gsp):
			p.ramp = p.ramp.prev
			p.ramp_pos += p.ramp.length()
			_ramp_force_roll(p)
		else:
			_ramp_exit(p, 0, p.ramp_pos, p.ramp.start_is_ground())
			return
	ramp_place(p)
	p.level_bound()
	PlayerGround.slope_repel(p)
	_ramp_check_detach(p)


## Sacacorchos horizontal ('Active 54', A45b): sin pendiente ni fricción; avanza
## en X exactamente gsp subpíxeles por tick y la altura sigue la máscara.
static func _corkscrew_step(p: Player, input: InputState) -> void:
	if p.move_lock == 0:
		if input.left:
			PlayerGround.move_left(p)
		if input.right:
			PlayerGround.move_right(p)
	if p.rolling:
		PlayerRoll.roll_stop_if_still(p)
		PlayerLook.reset_scr_part2(p)
	else:
		PlayerLook.reset_scr(p)
		PlayerRoll.roll(p, input)
	if not p.ramp.accepts(p.gsp):
		PlayerGround.traction(p)
		_ramp_leave(p, false)
		p.x_sub += p.xsp
		p.y_sub += p.ysp
		return
	p.ramp_pos += p.gsp
	var span := p.ramp.horizontal_length()
	if p.ramp_pos > span:
		_ramp_exit(p, span, p.ramp_pos - span, p.ramp.end_is_ground())
		return
	elif p.ramp_pos < 0:
		_ramp_exit(p, 0, p.ramp_pos, p.ramp.start_is_ground())
		return
	ramp_place(p)
	p.level_bound()
	if p.move_lock != 0:
		p.move_lock -= 1


## Suelta la rampa si slope_repel perdió el suelo o si la rampa exige velocidad
## mínima incluso en el cuadrante de suelo ('Active 23' / 'Active 71').
static func _ramp_check_detach(p: Player) -> void:
	if p.grounded and p.ramp.detaches_when_slow() and absi(p.gsp) < C.SLOPE_REPEL_MIN_SPEED:
		_ramp_leave(p, false)
	elif not p.grounded:
		p.ramp = null


## Coloca al jugador sobre la rampa en ramp_pos: la superficie más radio + 1 px
## sobre la normal (o verticalmente en el sacacorchos horizontal), con su ángulo
## y las velocidades de Obj01_Traction.
static func ramp_place(p: Player) -> void:
	if p.ramp.is_horizontal_corkscrew():
		var s := clampi(p.ramp_pos, 0, p.ramp.horizontal_length())
		var point := p.ramp.surface_at_x(s)
		p.ground_angle = p.ramp.angle_at_x(s)
		var radius := p.height_radius + 1
		p.x_sub = point.x
		p.y_sub = point.y - (radius << C.SUBPIXEL_SHIFT)
		PlayerGround.traction(p)
		return
	var s := clampi(p.ramp_pos, 0, p.ramp.length())
	var point := p.ramp.surface_at(s)
	p.ground_angle = p.ramp.angle_at(s)
	var radius := p.height_radius + 1
	p.x_sub = point.x + MdTrig.sin_md(p.ground_angle) * radius
	p.y_sub = point.y - MdTrig.cos_md(p.ground_angle) * radius
	PlayerGround.traction(p)


## Pasa un extremo sin pieza que siga: queda en el extremo más lo que sobra
## (over, con signo) sobre la tangente (o en X en el sacacorchos horizontal);
## apoyado en el terreno o en el aire.
static func _ramp_exit(p: Player, at: int, over: int, to_ground: bool) -> void:
	var horizontal := p.ramp.is_horizontal_corkscrew()
	p.ramp_pos = at
	ramp_place(p)
	if horizontal:
		p.x_sub += over
	else:
		p.x_sub += (over * MdTrig.cos_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
		p.y_sub += (over * MdTrig.sin_md(p.ground_angle)) >> C.SUBPIXEL_SHIFT
	_ramp_leave(p, to_ground)


static func _ramp_leave(p: Player, to_ground: bool) -> void:
	p.ramp = null
	if not to_ground:
		p.grounded = false
		p.jumping = false
