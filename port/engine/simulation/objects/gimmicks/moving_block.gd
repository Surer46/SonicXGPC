class_name MovingBlock
extends LevelObject
## Bloques móviles verticales (MovingBlock1 y MovingBlock 2 de Final Fall 1, bloque A11).
##
## Eventos del original (frame 9, Grupo 186 #1727-#1735; calificadores [14, 33]
## -> sólido por todos lados):
## - #1727: guarda Y inicial en AltVal A.
## - #1728: si B < 60 -> B += 1 (pausa de 59 ticks; en el tick 60 llega a 60).
## - #1729: si B == 60 -> D += 1, C = (C + 1) mod 360.
## - #1730: si D >= 180 -> B = 0, D = 0 (otra pausa en el extremo opuesto).
## - #1731: si el jugador no está muerto (M != 9):
##     MovingBlock1: Y = A + Cos(C) * 27 (phase_sign = +1)
##     MovingBlock 2: Y = A - Cos(C) * 27 (phase_sign = -1)
## - #1732/#1734: aplastamiento contra el techo estando encima del bloque
##   (sondeo de techo con TileSensor tras SolidObject.solid_always).
## - #1733/#1735: aplastamiento contra el suelo debajo del bloque
##   (lo cubre SolidObject_Squash en SolidObject).

const C = preload("res://engine/physics_constants.gd")

## +1 para MovingBlock1, -1 para MovingBlock 2.
var phase_sign := 1
var pause_timer := 0
var angle_deg := 0
var move_steps := 0


static func cos_offset(deg: int, p_phase_sign: int) -> int:
	return (p_phase_sign * int(C.MOVING_BLOCK_COS_27[deg])) >> C.MOVING_BLOCK_COS_SHIFT


static func create(p_id: int, p_name: String, px: int, py: int, p_phase_sign: int = 1) -> MovingBlock:
	var mb := MovingBlock.new()
	mb.id = p_id
	mb.object_name = p_name
	mb.kind = "platform"
	mb.phase_sign = 1 if p_phase_sign >= 0 else -1
	mb.x = px
	mb.spawn_x = px
	mb.spawn_y = py
	mb.y = py + cos_offset(0, mb.phase_sign)
	mb.width_pixels = C.MOVING_BLOCK_WIDTH_PIXELS
	return mb


func reset_spawn() -> void:
	super.reset_spawn()
	pause_timer = 0
	angle_deg = 0
	move_steps = 0
	y = spawn_y + cos_offset(0, phase_sign)
	active = true


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true


func step(level: Node) -> void:
	if not active:
		return

	# #1728, #1729, #1730: pausa y avance de ángulo en orden exacto del original.
	# El ciclo corre siempre (cargado o no) como en Fusion para mantener en fase
	# opuesta a bloques separados por tramos de mark_obj_gone.
	if pause_timer < C.MOVING_BLOCK_PAUSE_TICKS:
		pause_timer += 1
	if pause_timer == C.MOVING_BLOCK_PAUSE_TICKS:
		move_steps += 1
		angle_deg = (angle_deg + 1) % C.MOVING_BLOCK_COS_27.size()
	if move_steps >= C.MOVING_BLOCK_HALF_CYCLE:
		pause_timer = 0
		move_steps = 0

	# #1731: actualiza Y salvo que todos los jugadores presentes estén muertos.
	var any_alive: bool = level.players.is_empty()
	for p: Player in level.players:
		if not p.dead:
			any_alive = true
			break
	if any_alive:
		y = spawn_y + cos_offset(angle_deg, phase_sign)

	if not loaded:
		return

	var d1 := width_pixels + C.PLATFORM_SOLID_EXTRA_W
	var d2 := C.MOVING_BLOCK_Y_RADIUS
	var d3 := C.MOVING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	for p: Player in level.players:
		SolidObject.solid_always(self, p, d1, d2, d3)
		# #1732, #1734: aplastamiento contra el techo estando encima del bloque.
		if not p.dead and is_standing(p) and p.standing_on == self and _head_in_ceiling(level.collision_map, p):
			p.on_object = false
			p.standing_on = null
			p.grounded = false
			set_standing(p, false)
			PlayerHealth.kill(p)


func _head_in_ceiling(map: LevelCollisionMap, p: Player) -> bool:
	if map == null:
		return false
	var sy := p.pixel_y() - p.height_radius
	var along := sy ^ C.TILE_MASK
	var ang := [0]
	var d_left := TileSensor.find_floor(map, p.collision_layer_index, true, along, p.pixel_x() - p.width_radius, -C.TILE_SIZE, true, false, ang)
	var d_right := TileSensor.find_floor(map, p.collision_layer_index, true, along, p.pixel_x() + p.width_radius, -C.TILE_SIZE, true, false, ang)
	return mini(d_left, d_right) < 0
