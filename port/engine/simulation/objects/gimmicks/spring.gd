class_name Spring
extends LevelObject
## Resorte (Obj41 de Sonic 2, s2.asm L33892-L34500). Bloque A6.
##
## Colores: rojo y amarillo. La fuerza (objoff_30) depende del color y de la
## dirección y sale del original (C.SPRING_FORCES, A38), no de S2.
## Direcciones del layout -> rutina de Obj41:
## - up -> Obj41_Up; down -> Obj41_Down;
## - right / left -> Obj41_Horizontal sin / con x_flip;
## - diagonal_up_right / diagonal_up_left -> Obj41_DiagonallyUp sin / con
##   x_flip.
## El subtipo de los resortes del original es 0 (sin giros ni cambio de
## capa): las ramas de flip_angle y top_solid_bit de S2 no se portan.
##
## step() recorre a los jugadores en el orden de level.players (P1, P2, ...),
## igual que Obj41 llama SolidObject para MainCharacter y luego Sidekick, y
## termina con AnimateSprite (la animación del resorte importa a la física:
## mientras corre la anim 3 la zona de cercanía del horizontal no dispara).

const C = preload("res://engine/physics_constants.gd")

enum Dir { UP, DOWN, HORIZONTAL, DIAGONAL_UP }

var dir: Dir = Dir.UP
## render_flags.x_flip / status.npc.x_flip del resorte.
var flip := false
## objoff_30: fuerza (negativa) en subpíxeles/frame.
var force := C.SPRING_FORCE_YELLOW
## "red" o "yellow".
var color := "yellow"

## Estado de AnimateSprite (anim, prev_anim, anim_frame,
## anim_frame_duration, mapping_frame).
var anim := 0
var prev_anim := 0
var anim_frame := 0
var anim_frame_duration := 0
var mapping_frame := 0


## Crea un resorte con centro (px, py). direction es la del layout.
static func create(p_id: int, p_name: String, px: int, py: int, p_color: String, direction: String) -> Spring:
	var s := Spring.new()
	s.id = p_id
	s.object_name = p_name
	s.kind = "spring"
	s.x = px
	s.y = py
	s.color = p_color
	var forces: Dictionary = C.SPRING_FORCES["red" if p_color == "red" else "yellow"]
	s.force = forces.get(direction, 0)
	match direction:
		"up":
			s.dir = Dir.UP
		"down":
			s.dir = Dir.DOWN
		"right", "left":
			s.dir = Dir.HORIZONTAL
			s.flip = direction == "left"
			s.anim = C.SPRING_ANIM_H_IDLE
		"diagonal_up_right", "diagonal_up_left":
			s.dir = Dir.DIAGONAL_UP
			s.flip = direction == "diagonal_up_left"
			s.anim = C.SPRING_ANIM_D_IDLE
		_:
			return null
	# Obj41_Init: width_pixels 32/2; Obj41_Init_Horizontal: 16/2.
	if s.dir == Dir.HORIZONTAL:
		s.width_pixels = C.SPRING_H_WIDTH_PIXELS
	elif s.dir == Dir.DIAGONAL_UP:
		s.width_pixels = C.SPRING_D_WIDTH_PIXELS
	else:
		s.width_pixels = C.SPRING_V_WIDTH_PIXELS
	return s


## Direcciones del layout que este objeto sabe portar.
static func supports(direction: String) -> bool:
	return direction in ["up", "down", "right", "left", "diagonal_up_right", "diagonal_up_left"]


func step(level: Node) -> void:
	var players: Array = level.players
	match dir:
		Dir.UP:
			for p: Player in players:
				SolidObject.solid_always(self, p, C.SPRING_V_D1, C.SPRING_V_D2, C.SPRING_V_D3)
				if is_standing(p):
					_fire_up(p, level)
		Dir.DOWN:
			for p: Player in players:
				if SolidObject.solid_always(self, p, C.SPRING_V_D1, C.SPRING_V_D2, C.SPRING_V_D3) == SolidObject.BOTTOM:
					_fire_down(p, level)
		Dir.HORIZONTAL:
			for p: Player in players:
				SolidObject.solid_always(self, p, C.SPRING_H_D1, C.SPRING_H_D2, C.SPRING_H_D3)
				if is_pushing(p):
					# "sub.w x_pos(a1),d0 / bcs": jugador a la derecha (xo < xj)
					# dispara sin volteo; a la izquierda o igual, con volteo.
					var right_side := x < p.pixel_x()
					if right_side != flip:
						_fire_horizontal(p, players, level)
			_proximity(players, level)
		Dir.DIAGONAL_UP:
			for p: Player in players:
				SolidObject.sloped_solid(self, p, C.SPRING_D_D1, C.SPRING_D_D2, C.SPRING_DIAG_SLOPE, flip)
				if is_standing(p):
					_fire_diagonal(p, level)
	_animate()


## loc_189CA (Up). No borra el bit de standing: el SolidObject del frame
## siguiente suelta al jugador porque ya está en el aire.
func _fire_up(p: Player, level: Node) -> void:
	_regain_control(p)
	_set_anim(C.SPRING_ANIM_V_FIRE)
	request_sound(level, ObjectSampleNames.SPRING)
	p.y_sub += C.SPRING_V_PUSH << C.SUBPIXEL_SHIFT
	p.ysp = force
	p.grounded = false
	p.on_object = false
	# "move.b #AniIDSonAni_Spring,anim(a1)": solo dibujo (A12).
	p.spring_launched = true
	p.cancel_shield_move()


## "move.b #2,routine(a1)" (arriba, abajo y diagonal): quien cae herido en el
## resorte recupera el control. Sin esto, con una pared detrás, botaría siempre
## en el mismo sitio.
func _regain_control(p: Player) -> void:
	p.hurt = false


## loc_18CC6 (Down): golpe desde abajo.
func _fire_down(p: Player, level: Node) -> void:
	_regain_control(p)
	_set_anim(C.SPRING_ANIM_V_FIRE)
	request_sound(level, ObjectSampleNames.SPRING)
	p.y_sub -= C.SPRING_V_PUSH << C.SUBPIXEL_SHIFT
	p.ysp = -force
	p.grounded = false
	p.on_object = false
	p.cancel_shield_move()


## loc_18AEE (Horizontal). No cambia el bit in_air: en el suelo el jugador
## sigue en el suelo con inertia = x_vel y move_lock = $F.
func _fire_horizontal(p: Player, players: Array, level: Node) -> void:
	_set_anim(C.SPRING_ANIM_H_FIRE)
	request_sound(level, ObjectSampleNames.SPRING)
	p.xsp = force
	p.x_sub += C.SPRING_H_PUSH << C.SUBPIXEL_SHIFT
	p.facing_left = true
	if not flip:
		p.facing_left = false
		p.x_sub -= C.SPRING_H_PUSH_FLIP << C.SUBPIXEL_SHIFT
		p.xsp = -p.xsp
	p.move_lock = C.SPRING_H_MOVE_LOCK
	p.gsp = p.xsp
	p.cancel_shield_move()
	# "bclr #p1_pushing_bit / bclr #p2_pushing_bit": borra el empuje de
	# TODOS los jugadores en el objeto, y el pushing del que disparó.
	for q: Player in players:
		set_pushing(q, false)
	p.pushing = false


## loc_18BC6: dispara si el jugador camina en el suelo hacia el resorte dentro
## de la zona de delante, salvo durante la anim 3 (mira la anim una sola vez,
## antes de probar a P1).
func _proximity(players: Array, level: Node) -> void:
	if anim == C.SPRING_ANIM_H_FIRE:
		return
	var x0 := x
	var x1 := x + C.SPRING_H_ZONE_X
	if flip:
		x1 = x
		x0 = x - C.SPRING_H_ZONE_X
	var y0 := y - C.SPRING_H_ZONE_Y
	var y1 := y + C.SPRING_H_ZONE_Y
	for p: Player in players:
		if not p.grounded:
			continue
		var g := -p.gsp if flip else p.gsp
		if g < 0:
			continue
		var px := p.pixel_x()
		var py := p.pixel_y()
		if px < x0 or px >= x1 or py < y0 or py >= y1:
			continue
		_fire_horizontal(p, players, level)


## loc_18DB4 / loc_18DD8 (DiagonallyUp).
func _fire_diagonal(p: Player, level: Node) -> void:
	if not flip:
		if not (x - C.SPRING_D_TRIGGER_X < p.pixel_x()):
			return
	elif not (x + C.SPRING_D_TRIGGER_X >= p.pixel_x()):
		return
	_regain_control(p)
	_set_anim(C.SPRING_ANIM_D_FIRE)
	request_sound(level, ObjectSampleNames.SPRING)
	p.ysp = force
	p.xsp = force
	p.y_sub += C.SPRING_D_PUSH << C.SUBPIXEL_SHIFT
	p.x_sub += C.SPRING_D_PUSH << C.SUBPIXEL_SHIFT
	p.facing_left = true
	if not flip:
		p.facing_left = false
		p.x_sub -= C.SPRING_D_PUSH_FLIP << C.SUBPIXEL_SHIFT
		p.xsp = -p.xsp
	p.grounded = false
	p.on_object = false
	# ESTIMADO: lanza hacia arriba, así que usa la anim de resorte como
	# Obj41_Up (solo dibujo, A12; los laterales y el de abajo no la ponen).
	p.spring_launched = true
	p.cancel_shield_move()


## "move.w #(n<<8)|(0<<0),anim(a0)": anim = n y prev_anim = 0, así que la
## animación se reinicia aunque ya fuera la misma.
func _set_anim(n: int) -> void:
	anim = n
	prev_anim = 0


## AnimateSprite (comandos $FF y $FD, los únicos de Ani_obj41).
func _animate() -> void:
	if anim != prev_anim:
		prev_anim = anim
		anim_frame = 0
		anim_frame_duration = 0
	anim_frame_duration -= 1
	if anim_frame_duration >= 0:
		return
	var script: Array = C.SPRING_ANIMS[anim]
	anim_frame_duration = script[0]
	var b: int = script[1 + anim_frame]
	if b == C.ANIM_CMD_LOOP:
		anim_frame = 0
		b = script[1]
	elif b == C.ANIM_CMD_CHANGE:
		anim = script[2 + anim_frame]
		return
	mapping_frame = b
	anim_frame += 1
