class_name KnucklesClimb
extends RefCounted
## Agarre, escalada, subida al borde y salto desde la pared de Knuckles (A304;
## Sonic 3: Knuckles_Gliding_HitWall, Knuckles_Wall_Climb y Knuckles_Climb_Ledge).
## El estado es de la instancia (una por KnucklesMoves).
##
## Solo se agarra a terreno: los sólidos que son objetos no pasan por el choque
## del planeo (como en S3K), y si uno lo empuja o lo recoge (Status_OnObj) se
## suelta. S3K suma 1 px a x al agarrarse a la izquierda y lo resta al acabar el
## borde, porque sus sensores no son simétricos; los del port sí lo son.

const C = preload("res://engine/physics_constants.gd")

enum State { NONE, CLIMB, LEDGE }

## Qué dejó el tick: LET_GO pide a la ficha que siga cayendo.
enum Result { KEEP, LET_GO }

var state := State.NONE
## Lado de la pared: -1 izquierda, 1 derecha.
var side := 0
## Cuadro de escalada (0..CLIMB_ANIM_FRAMES - 1) y sentido: -1 baja, 0 quieto,
## 1 sube. Solo dibujo.
var frame := 0
var moving := 0
## Paso de la subida al borde (índice de CLIMB_LEDGE_STEPS).
var ledge_step := 0
var _latch_x := 0
var _anim_timer := 0
var _ledge_ticks := 0
## Corrección de altura del último paso, para acabar apoyado en el borde.
var _ledge_fix := 0
var _player: Player = null


## Knuckles_Gliding_HitWall, con el planeo chocando contra la pared del lado
## at_side. false: no hay de dónde agarrarse y el planeo cae.
func try_grab(p: Player, at_side: int) -> bool:
	if p.collision_map == null or p.on_object:
		return false
	var top := _wall_dist(p, at_side, -p.width_radius)
	var bottom := _wall_dist(p, at_side, p.width_radius)
	var drop := 0
	if top != 0 or bottom != 0:
		# Borde justo por debajo del sensor de arriba: baja hasta él.
		var above := p.pixel_y() - C.CLIMB_WALL_PROBE_Y
		drop = _floor_dist(p, p.pixel_x() + at_side * (p.width_radius + 1), above)
		if drop < 0 or drop >= C.CLIMB_LEDGE_SNAP_MAX:
			return false
	if _is_running_surface(p, at_side):
		return false
	var y := p.y_sub
	p.y_sub += drop << C.SUBPIXEL_SHIFT
	if PlayerTerrain.center_in_solid(p) or PlayerTerrain.check_floor(p).x < 0:
		p.y_sub = y
		return false
	_player = p
	state = State.CLIMB
	side = at_side
	frame = 0
	moving = 0
	_anim_timer = C.CLIMB_ANIM_RELOAD
	_latch_x = p.pixel_x()
	p.facing_left = side < 0
	p.jumping = false
	p.pushing = false
	p.ground_angle = 0
	_halt(p)
	p.sound_requested.emit(C.CLIMB_GRAB_SOUND)
	return true


func step(p: Player, input: InputState) -> Result:
	if state == State.LEDGE:
		_ledge_tick(p)
		return Result.KEEP
	return _climb_tick(p, input)


## Termina sin velocidad propia: daño, resorte, objeto, suelo...
func stop(p: Player) -> void:
	if state == State.NONE:
		return
	state = State.NONE
	KnucklesBox.restore_radii(p, p.grounded)


## stop() para quien no tiene al jugador (resortes, ahogo).
func cancel() -> void:
	if state != State.NONE:
		stop(_player)


## Como un personaje recién creado. No mueve al jugador.
func reset(p: Player) -> void:
	if state != State.NONE:
		p.set_stand_radii()
	state = State.NONE
	side = 0


func pose() -> CharacterMoves.Pose:
	match state:
		State.CLIMB:
			if moving > 0:
				return CharacterMoves.Pose.CLIMB_UP
			if moving < 0:
				return CharacterMoves.Pose.CLIMB_DOWN
			return CharacterMoves.Pose.CLIMB_HOLD
		State.LEDGE:
			return CharacterMoves.Pose.CLIMB_LEDGE
	return CharacterMoves.Pose.NONE


## Cuadro de la pose: fase de escalada o paso de la subida al borde.
## Como en S3K, el último paso no se llega a ver: termina en el mismo tick.
func pose_frame() -> int:
	match state:
		State.CLIMB:
			return frame
		State.LEDGE:
			return ledge_step
	return 0


## Lo que falta por mover para acabar la subida al borde.
func rest_offset() -> Vector2i:
	var rest := Vector2i.ZERO
	if state != State.LEDGE:
		return rest
	for i in range(ledge_step + 1, C.CLIMB_LEDGE_STEPS.size()):
		rest += Vector2i(side * C.CLIMB_LEDGE_STEPS[i].x, C.CLIMB_LEDGE_STEPS[i].y)
	return rest + Vector2i(0, _ledge_fix)


## Knuckles_Wall_Climb.
func _climb_tick(p: Player, input: InputState) -> Result:
	moving = 0
	# Algo lo ha empujado fuera de la pared.
	if p.pixel_x() != _latch_x:
		return _let_go()
	_halt(p)
	p.level_bound()
	if input.up:
		var d := _wall_dist(p, side, -C.CLIMB_WALL_PROBE_Y)
		if d >= C.CLIMB_LEDGE_GAP:
			if _start_ledge(p):
				return Result.KEEP
		elif d == 0:
			_climb_up(p)
	elif input.down:
		if _wall_dist(p, side, C.CLIMB_WALL_PROBE_Y) != 0:
			return _let_go()
		if _land_on_floor(p):
			return Result.KEEP
		p.y_sub += C.CLIMB_SPEED_PX << C.SUBPIXEL_SHIFT
		moving = -1
	# Suelo que sube hasta él sin pulsar nada.
	elif _land_on_floor(p):
		return Result.KEEP
	_animate()
	if input.jump_pressed:
		_jump(p)
	return Result.KEEP


func _climb_up(p: Player) -> void:
	moving = 1
	var c := PlayerTerrain.sense_ceiling(p, p.pixel_x(), p.pixel_y() - C.CLIMB_CEILING_PROBE_Y,
			PlayerSensors.SLOT_PRIMARY, false)
	if c < 0:
		p.y_sub -= c << C.SUBPIXEL_SHIFT
		return
	p.y_sub -= C.CLIMB_SPEED_PX << C.SUBPIXEL_SHIFT
	var limit := p.camera_top + C.CLIMB_TOP_MARGIN_PX
	if p.pixel_y() < limit:
		p.set_pixel_y_keep_sub(limit)


func _animate() -> void:
	if moving == 0:
		return
	_anim_timer -= 1
	if _anim_timer >= 0:
		return
	_anim_timer = C.CLIMB_ANIM_RELOAD
	frame = posmod(frame + moving, C.CLIMB_ANIM_FRAMES)


## Si el suelo ha llegado a sus pies de pie, aterriza.
func _land_on_floor(p: Player) -> bool:
	var slots := p._angle_slots.duplicate()
	var d := p._sensors.sense_floor(p.collision_map, p.collision_layer_index, p.pixel_x(),
			p.pixel_y() + C.CLIMB_FLOOR_PROBE_Y, PlayerSensors.SLOT_PRIMARY, true, p._angle_slots)
	var angle: int = p._angle_slots[PlayerSensors.SLOT_PRIMARY]
	p._angle_slots = slots
	if d >= 0:
		return false
	state = State.NONE
	p.y_sub += d << C.SUBPIXEL_SHIFT
	p.ground_angle = 0 if angle == C.FLAGGED_ANGLE else angle
	p.set_stand_radii()
	if KnucklesBox.ceiling_dist(p) < 0:
		p.rolling = true
		p.set_roll_radii()
		p.y_sub += p.roll_y_shift() << C.SUBPIXEL_SHIFT
	PlayerAir.reset_on_floor(p)
	return true


func _jump(p: Player) -> void:
	state = State.NONE
	p.xsp = -side * C.CLIMB_JUMP_XSP
	p.ysp = C.CLIMB_JUMP_YSP
	p.facing_left = side > 0
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()


func _let_go() -> Result:
	state = State.NONE
	return Result.LET_GO


## Knuckles_ClimbUp: solo si de pie en el borde cabe y queda apoyado, y ningún
## paso mete el centro en el terreno. false: se queda en la pared.
func _start_ledge(p: Player) -> bool:
	var x := p.x_sub
	var y := p.y_sub
	var free := true
	for offset: Vector2i in C.CLIMB_LEDGE_STEPS:
		p.x_sub += (side * offset.x) << C.SUBPIXEL_SHIFT
		p.y_sub += offset.y << C.SUBPIXEL_SHIFT
		if offset != C.CLIMB_LEDGE_STEPS[-1]:
			free = free and not PlayerTerrain.center_in_solid(p)
	p.set_stand_radii()
	var slots := p._angle_slots.duplicate()
	var fix := PlayerTerrain.check_floor(p).x
	free = free and absi(fix) <= C.CLIMB_LEDGE_FIT_PX
	if free:
		p.y_sub += fix << C.SUBPIXEL_SHIFT
		free = not PlayerTerrain.center_in_solid(p) and KnucklesBox.ceiling_dist(p) >= 0
	p._angle_slots = slots
	p.x_sub = x
	p.y_sub = y
	p.width_radius = C.GLIDE_WIDTH_RADIUS
	p.height_radius = C.GLIDE_HEIGHT_RADIUS
	if not free:
		return false
	state = State.LEDGE
	_ledge_fix = fix
	ledge_step = 0
	_ledge_ticks = C.CLIMB_LEDGE_STEP_TICKS
	_move_ledge(p)
	return true


## Knuckles_Climb_Ledge: un paso cada CLIMB_LEDGE_STEP_TICKS; con el último
## acaba en el mismo tick.
func _ledge_tick(p: Player) -> void:
	_halt(p)
	_ledge_ticks -= 1
	if _ledge_ticks > 0:
		return
	_ledge_ticks = C.CLIMB_LEDGE_STEP_TICKS
	ledge_step += 1
	_move_ledge(p)
	if ledge_step < C.CLIMB_LEDGE_STEPS.size() - 1:
		return
	state = State.NONE
	p.set_stand_radii()
	p.y_sub += _ledge_fix << C.SUBPIXEL_SHIFT
	p.ground_angle = 0
	PlayerAir.reset_on_floor(p)


func _move_ledge(p: Player) -> void:
	var offset := C.CLIMB_LEDGE_STEPS[ledge_step]
	p.x_sub += (side * offset.x) << C.SUBPIXEL_SHIFT
	p.y_sub += offset.y << C.SUBPIXEL_SHIFT


static func _halt(p: Player) -> void:
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0


## GetDistanceFromWall: píxeles libres hasta la pared del lado at_side, a dy del
## centro. No cambia las ranuras de ángulo.
static func _wall_dist(p: Player, at_side: int, dy: int) -> int:
	var slots := p._angle_slots.duplicate()
	var d := _sense_wall(p, at_side, dy)
	p._angle_slots = slots
	return d


static func _sense_wall(p: Player, at_side: int, dy: int) -> int:
	var sx := p.pixel_x() + at_side * p.width_radius
	var sy := p.pixel_y() + dy
	if at_side < 0:
		return PlayerTerrain.sense_left_wall(p, sx, sy, PlayerSensors.SLOT_PRIMARY, false)
	return p._sensors.sense_right_wall(p.collision_map, p.collision_layer_index, sx, sy,
			PlayerSensors.SLOT_PRIMARY, false, p._angle_slots)


## Distancia desde (x, y) hacia abajo hasta el suelo (ChkFloorEdge, top_solid).
static func _floor_dist(p: Player, x: int, y: int) -> int:
	var slots := p._angle_slots.duplicate()
	var d := p._sensors.sense_floor(p.collision_map, p.collision_layer_index, x, y,
			PlayerSensors.SLOT_PRIMARY, true, p._angle_slots)
	p._angle_slots = slots
	return d


## Costado de loop, tubo o cuesta por el que el juego corre: no es pared (la
## misma regla que al aterrizar, PlayerSurface.runnable).
static func _is_running_surface(p: Player, at_side: int) -> bool:
	var slots := p._angle_slots.duplicate()
	_sense_wall(p, at_side, 0)
	var angle: int = p._angle_slots[PlayerSensors.SLOT_PRIMARY]
	p._angle_slots = slots
	var cardinal := C.ANGLE_QUADRANT_MASK if at_side > 0 else C.ANGLE_RIGHT_ANGLE
	var gap := absi(PlayerTerrain.sbyte(angle - cardinal))
	if angle == C.FLAGGED_ANGLE or gap >= C.ANGLE_RIGHT_ANGLE or not PlayerSurface.is_steep(angle):
		angle = cardinal
	return PlayerSurface.runnable(p, angle)
