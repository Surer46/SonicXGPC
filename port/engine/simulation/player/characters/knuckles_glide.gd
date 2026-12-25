class_name KnucklesGlide
extends RefCounted
## Planeo, caída tras el planeo y deslizamiento de Knuckles (A303; Sonic 3:
## Knux_Test_For_Glide, Knuckles_Move_Glide, Knuckles_Glide, Knuckles_Sliding).
## La velocidad sobre el suelo del planeo es la gsp del jugador, como en el
## original. El estado es de la instancia (una por KnucklesMoves).

const C = preload("res://engine/physics_constants.gd")

enum State { NONE, GLIDE, FALL, SLIDE }

## Choques de un tick de _move().
const _FLOOR := 1
const _WALL := 2

var state := State.NONE
## Ángulo de giro del planeo (double_jump_property).
var turn := 0
## Pose de recuperación mientras dura el move_lock: NONE, LAND o GET_UP.
var recover := CharacterMoves.Pose.NONE
## El que planea: cancel() y la pose no reciben jugador.
var _player: Player = null


## Knux_Test_For_Glide, con una pulsación nueva en el aire: solo durante un salto
## y sin subir más deprisa que el tope al soltar.
func try_start(p: Player) -> void:
	if state != State.NONE or not p.jumping:
		return
	var cap := C.UW_JUMP_RELEASE_CAP if p.underwater else C.JUMP_RELEASE_CAP
	if p.ysp < -cap:
		return
	_player = p
	state = State.GLIDE
	recover = CharacterMoves.Pose.NONE
	p.rolling = false
	p.rolljumping = false
	# La caja de planeo cabe en la de bola salvo a lo ancho: los sensores de
	# pared del primer tick la sacan.
	p.width_radius = C.GLIDE_WIDTH_RADIUS
	p.height_radius = C.GLIDE_HEIGHT_RADIUS
	p.ysp = maxi(p.ysp + C.GLIDE_START_Y_ADD, 0)
	p.gsp = C.GLIDE_START_SPEED
	p.xsp = -C.GLIDE_START_SPEED if p.facing_left else C.GLIDE_START_SPEED
	turn = C.GLIDE_TURN_LEFT if p.facing_left else 0
	p.ground_angle = 0


## Un tick completo (movimiento y colisión) de cualquiera de los tres estados.
func step(p: Player, input: InputState) -> void:
	match state:
		State.GLIDE:
			_glide_step(p, input)
		State.FALL:
			_fall_step(p, input)
		State.SLIDE:
			_slide_step(p, input)


## Termina sin velocidad propia: daño, resorte, rampa, objeto, suelo...
func stop(p: Player) -> void:
	if state == State.NONE:
		return
	state = State.NONE
	_restore_radii(p, p.grounded)


## stop() para quien no tiene al jugador (resortes, ahogo).
func cancel() -> void:
	if state != State.NONE:
		stop(_player)


## Deja de mostrar la recuperación cuando acaba el move_lock.
func expire_recover(p: Player) -> void:
	if not p.grounded or p.move_lock == 0 or p.dead or p.hurt:
		recover = CharacterMoves.Pose.NONE


## Como un personaje recién creado. No mueve al jugador.
func reset(p: Player) -> void:
	if state != State.NONE:
		p.set_stand_radii()
	state = State.NONE
	recover = CharacterMoves.Pose.NONE


## Planeando o deslizando golpea a badniks, monitores y jefes.
func attacking() -> bool:
	return state == State.GLIDE or state == State.SLIDE


func pose() -> CharacterMoves.Pose:
	match state:
		State.GLIDE:
			return CharacterMoves.Pose.GLIDE
		State.FALL:
			return CharacterMoves.Pose.GLIDE_FALL
		State.SLIDE:
			return CharacterMoves.Pose.SLIDE
	return recover


func _glide_step(p: Player, input: InputState) -> void:
	# Un jefe golpeado invierte las velocidades (Touch_Enemy): con la gsp
	# negativa, Knuckles rebota y cae.
	if p.gsp < 0:
		p.facing_left = p.xsp >= 0
		_fall(p)
		_fall_step(p, input)
		return
	_glide_speed(p, input)
	p.level_bound()
	var hits := _move(p, p.xsp, p.ysp)
	if hits & _FLOOR:
		_hit_floor(p)
	elif hits & _WALL:
		_hit_wall(p)
	elif not input.jump_held:
		p.facing_left = p.xsp < 0
		p.xsp >>= C.GLIDE_RELEASE_X_SHIFT
		_fall(p)


## Knuckles_Move_Glide: aceleración, giro, paracaídas y tope superior.
func _glide_speed(p: Player, input: InputState) -> void:
	if p.gsp < C.GLIDE_LOW_SPEED_LIMIT:
		p.gsp += C.GLIDE_ACCEL_LOW
	elif p.gsp < C.GLIDE_MAX_SPEED and turn & (C.GLIDE_TURN_LEFT - 1) == 0:
		p.gsp += C.GLIDE_ACCEL
	_turn(input)
	p.xsp = (MdTrig.cos_md(turn) * p.gsp) >> C.SUBPIXEL_SHIFT
	p.facing_left = p.xsp < 0
	if p.ysp >= C.GLIDE_SINK_SPEED:
		p.ysp -= C.GLIDE_SINK_ACCEL
	else:
		p.ysp += C.GLIDE_SINK_ACCEL
	if p.pixel_y() < p.camera_top + C.GLIDE_TOP_MARGIN_PX:
		p.xsp >>= 1
		p.gsp >>= 1


## Izquierda lleva el ángulo a $80 y derecha a 0, por el lado en que ya gira; sin
## dirección se completa la media vuelta empezada.
func _turn(input: InputState) -> void:
	var t := turn
	if input.left and t != C.GLIDE_TURN_LEFT:
		if t > C.GLIDE_TURN_LEFT:
			t = 0x100 - t
		t += C.GLIDE_TURN_STEP
	elif input.right and t != 0:
		if t < C.GLIDE_TURN_LEFT:
			t = 0x100 - t
		t += C.GLIDE_TURN_STEP
	elif t & (C.GLIDE_TURN_LEFT - 1) != 0:
		t += C.GLIDE_TURN_STEP
	turn = t & 0xFF


## Knux_Gliding_HitFloor: en llano se desliza; en pendiente aterriza corriendo.
func _hit_floor(p: Player) -> void:
	p.facing_left = p.xsp < 0
	if _is_flat(p.ground_angle):
		state = State.SLIDE
		return
	# S3K pone x_vel = ground_vel, que es positiva también hacia la izquierda:
	# aquí conserva el sentido del planeo.
	var run := p.gsp * signi(p.xsp)
	_stop_on_floor(p)
	p.xsp = run
	p.gsp = run


## Termina sobre el suelo, subiendo el centro para que los pies no se muevan.
func _stop_on_floor(p: Player) -> void:
	state = State.NONE
	_restore_radii(p, true)
	PlayerAir.reset_on_floor(p)


## Knuckles_Gliding_HitWall. Único punto donde se decide qué pasa en una pared:
## de momento, cae (el agarre es A304).
func _hit_wall(p: Player) -> void:
	_fall(p)


func _fall(p: Player) -> void:
	state = State.FALL
	p.jumping = false
	_restore_radii(p, false)


## Knuckles_Fall_From_Glide: se mueve con la velocidad anterior y choca con la
## nueva (control aéreo y gravedad).
func _fall_step(p: Player, input: InputState) -> void:
	p.level_bound()
	var dx := p.xsp
	var dy := p.ysp
	PlayerAir.chg_jump_dir(p, input)
	PlayerLook.reset_scr_part2(p)
	PlayerAir.jump_peak_decelerate(p)
	p.ysp = mini(p.ysp + PlayerAir.air_gravity(p), C.MAX_FALL_SPEED)
	if not _move(p, dx, dy) & _FLOOR:
		return
	var flat := _is_flat(p.ground_angle)
	state = State.NONE
	p.xsp = 0
	p.gsp = 0
	PlayerAir.reset_on_floor(p)
	if flat:
		_recover(p, CharacterMoves.Pose.LAND)


## Knuckles_Sliding: frena mientras se mantiene el salto.
func _slide_step(p: Player, input: InputState) -> void:
	p.level_bound()
	var dx := p.xsp
	var up := not input.jump_held
	if not up:
		if p.xsp >= 0:
			p.xsp -= C.GLIDE_SLIDE_DECEL
			up = p.xsp < 0
		else:
			p.xsp += C.GLIDE_SLIDE_DECEL
			up = p.xsp >= 0
	_move(p, dx, p.ysp)
	if up:
		_get_up(p)
		return
	var f := PlayerTerrain.check_floor(p)
	if f.x >= C.GLIDE_SLIDE_MAX_FLOOR_DIST:
		_fall(p)
		return
	p.y_sub += f.x << C.SUBPIXEL_SHIFT
	p.ground_angle = f.z


func _get_up(p: Player) -> void:
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	_stop_on_floor(p)
	_recover(p, CharacterMoves.Pose.GET_UP)


func _recover(p: Player, shown: CharacterMoves.Pose) -> void:
	p.move_lock = C.GLIDE_LAND_LOCK_FRAMES
	recover = shown


static func _is_flat(angle: int) -> bool:
	return (angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK == 0


## Mueve (dx, dy) en subpasos, chocando en cada uno. Devuelve _FLOOR y _WALL.
func _move(p: Player, dx: int, dy: int) -> int:
	var steps := PlayerSubsteps.substep_count(dx, dy)
	var hits := 0
	for i in steps:
		var x0 := p.x_sub
		p.x_sub += PlayerSubsteps.substep_delta(dx, i, steps)
		p.y_sub += PlayerSubsteps.substep_delta(dy, i, steps)
		hits = _collide(p, x0)
		if hits != 0:
			break
	return hits


## Knux_DoLevelCollision_CheckRet: los sensores dependen de hacia dónde va. El
## suelo no tiene el margen de aterrizaje de Sonic.
func _collide(p: Player, x0: int) -> int:
	if p.collision_map == null:
		return 0
	var q := (MdTrig.calc_angle(p.xsp, p.ysp) - C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	var hits := 0
	if q != C.ANGLE_QUADRANT_MASK:
		var dl := PlayerTerrain.wall_dist(p, -1)
		if dl < 0:
			p.x_sub -= dl << C.SUBPIXEL_SHIFT
			p.xsp = 0
			hits |= _WALL
	if q != C.ANGLE_RIGHT_ANGLE:
		var dr := PlayerTerrain.wall_dist(p, 1)
		if dr < 0:
			p.x_sub += dr << C.SUBPIXEL_SHIFT
			p.xsp = 0
			hits |= _WALL
	if q != 0:
		var c := _ceiling_dist(p)
		if c < 0:
			if not PlayerTerrain.push_down(p, -c):
				p.x_sub = x0
				p.xsp = 0
				hits |= _WALL
			p.ysp = maxi(p.ysp, 0)
			return hits
	if q == C.ANGLE_HALF_TURN or (q != 0 and p.ysp < 0):
		return hits
	var f := PlayerTerrain.check_floor(p)
	if f.x >= 0:
		return hits
	var angle := f.z
	if PlayerSurface.is_steep(angle) and not PlayerSurface.runnable(p, angle):
		angle = 0
	p.y_sub += f.x << C.SUBPIXEL_SHIFT
	p.ground_angle = angle
	p.ysp = 0
	return hits | _FLOOR


static func _ceiling_dist(p: Player) -> int:
	return p._sensors.check_ceiling(p.collision_map, p.collision_layer_index, p.pixel_x(),
			p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots).x


## Vuelve a los radios de pie sin meterse en el terreno. on_floor: los pies se
## quedan donde están; si no, se queda el centro y sale del suelo o del techo que
## alcance la caja mayor. Donde no cabe de pie, se hace bola.
func _restore_radii(p: Player, on_floor: bool) -> void:
	var grow := p.character.height_radius - p.height_radius
	if grow <= 0:
		return
	p.set_stand_radii()
	if on_floor:
		p.y_sub -= grow << C.SUBPIXEL_SHIFT
		if p.collision_map != null and _ceiling_dist(p) < 0:
			p.rolling = true
			p.set_roll_radii()
			p.y_sub += p.roll_y_shift() << C.SUBPIXEL_SHIFT
		return
	if p.collision_map == null or _fit(p, grow):
		return
	p.rolling = true
	p.set_roll_radii()
	_fit(p, grow)


## Saca la caja del suelo y del techo en los que se haya hundido reach px como
## mucho. false si sigue dentro de alguno.
static func _fit(p: Player, reach: int) -> bool:
	var f := PlayerTerrain.check_floor(p).x
	if f < 0 and f >= -reach:
		p.y_sub += f << C.SUBPIXEL_SHIFT
	var c := _ceiling_dist(p)
	if c < 0 and c >= -reach:
		PlayerTerrain.push_down(p, -c)
	f = PlayerTerrain.check_floor(p).x
	c = _ceiling_dist(p)
	return (f >= 0 or f < -reach) and (c >= 0 or c < -reach)
