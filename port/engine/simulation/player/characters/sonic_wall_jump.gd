class_name SonicWallJump
extends RefCounted
## Salto de pared de Sonic (A17; G75 #595/#596 y G85 #707-#714).
##
## Funciones estáticas sobre un Player: el estado permanece en el jugador
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")


static func reset(p: Player) -> void:
	p.wall_stuck = false
	p.walljump_counter = 0
	p.wall_side = 0
	p.wall_gap = 0


## El sensor del lado side toca el borde izquierdo o derecho de la cámara, donde
## el original recorta los sensores (#365, #375) y está el marco "Active 27".
static func _at_camera_edge(p: Player, side: int) -> bool:
	return p.wall_edge_query.is_valid() and bool(p.wall_edge_query.call(PlayerTerrain.wall_sensor_rect(p, side)))


## #595/#596 (decisión de Zuy, 2026-12-08, A32): en el aire, en salto, con una
## pulsación nueva del salto (jump_pressed) y un sensor lateral tocando una
## pared fuera del borde de cámara (!overlapping Active 27): se pega
## (B = G = 0, M = 49) y el contador "walljump" = 30. El original no filtra el
## ángulo de la pared.
static func try_wall_stick(p: Player, input: InputState) -> bool:
	if not p.jumping or not input.jump_pressed:
		return false
	var dl := PlayerTerrain.wall_dist(p, -1)
	var dr := PlayerTerrain.wall_dist(p, 1)
	var left := dl <= C.WALLJUMP_SENSOR_MARGIN and not _at_camera_edge(p, -1)
	var right := dr <= C.WALLJUMP_SENSOR_MARGIN and not _at_camera_edge(p, 1)
	if not (left or right):
		return false
	# Mira a la pared desde este tick (#708/#709; con las dos, gana la derecha).
	p.wall_side = 1 if right else -1
	p.wall_gap = dr if right else dl
	p.facing_left = not right
	p.wall_stuck = true
	p.walljump_counter = C.WALLJUMP_STICK_TICKS
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.sound_requested.emit(C.WALLJUMP_STICK_SOUND)
	return true


## #707-#714, un tick pegado. Devuelve true si el tick termina aquí (sigue pegado
## sin gravedad, o resbaló hasta el suelo y aterrizó); false si saltó o se soltó
## en el aire (el resto del tick es el aire normal). Orden del original:
## B = G = 0; Q según el lado (#708/#709); salto con el contador en 1..28 (#710
## derecha, #711 izquierda); contador - 1 y resbala 1 px (#712); contador 0 ->
## cae (#713); sin pared en ningún lado -> cae (#714).
static func wall_stuck_step(p: Player, input: InputState) -> bool:
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	var dl := PlayerTerrain.wall_dist(p, -1)
	var dr := PlayerTerrain.wall_dist(p, 1)
	var left := dl <= C.WALLJUMP_SENSOR_MARGIN
	var right := dr <= C.WALLJUMP_SENSOR_MARGIN
	if left:
		p.wall_side = -1
		p.wall_gap = dl
		p.facing_left = true
	if right:
		p.wall_side = 1
		p.wall_gap = dr
		p.facing_left = false
	var c := p.walljump_counter
	if c >= 1 and c <= C.WALLJUMP_LEAP_MAX_COUNTER and input.jump_pressed and (left or right):
		_wall_leap(p, -1 if right else 1)
		return false
	if c > 0:
		p.walljump_counter -= 1
		p.y_sub += C.WALLJUMP_SLIDE_SPEED
		var f := p._sensors.check_floor(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y(), p.width_radius, p.height_radius, p._angle_slots)
		if f.x < 0:
			release_wall(p)
			PlayerAir.land(p, f.x, f.z)
			return true
	if p.walljump_counter == 0 or (not left and not right):
		release_wall(p)
		return false
	PlayerLook.reset_scr_part2(p)
	return true


## #710/#711: G = -5, B = ±3 alejándose de la pared, estado de salto (rodando,
## sin rolljump), Sound_Jump.
static func _wall_leap(p: Player, away: int) -> void:
	release_wall(p)
	p.xsp = away * C.WALLJUMP_LEAP_XSP
	p.ysp = C.WALLJUMP_LEAP_YSP
	p.jumping = true
	p.rolljumping = false
	if not p.rolling:
		p.rolling = true
		p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
		p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
		p.y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	p.sound_requested.emit(C.WALLJUMP_LEAP_SOUND)


## Deja de estar pegado (cae con gravedad normal: M = 39, #713/#714). Como
## M deja de ser 1 (salto), no puede volver a pegarse (#595/#596) hasta tocar
## el suelo y saltar de nuevo. _wall_leap() vuelve a marcar el salto.
static func release_wall(p: Player) -> void:
	p.jumping = false
	reset(p)
