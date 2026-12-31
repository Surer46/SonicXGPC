class_name PlayerLook
extends RefCounted
## Estado de cámara del jugador (A5, A252).
##
## Nivel y cámara: dentro de un Level, driven_by_level = true y solo el tick
## del nivel llama a step() (agua -> jugadores -> cámara). El jugador lleva el
## estado de cámara de S2 que es suyo: Sonic_RecordPos (pos_record),
## Camera_Y_pos_bias (camera_bias_offset) con Sonic_Lookup / Sonic_Duck /
## Obj01_ResetScr, y Horiz_scroll_delay_val del spindash.
##
## Funciones estáticas sobre un Player: ese estado permanece en el jugador
## (regla 6c) y la cámara lo lee del target.

const C = preload("res://engine/physics_constants.gd")


## Llena el registro de posiciones con la posición actual e índice 0, como
## Obj01_Init (s2.asm: "move.w #0,(Sonic_Pos_Record_Index)" y 64 llamadas a
## Sonic_RecordPos). Se llama al colocar al jugador (aparecer o teletransporte).
static func reset_pos_record(p: Player) -> void:
	fill_pos_record(p, p.pixel_x(), p.pixel_y())
	p.horiz_scroll_delay = 0


## Todo el registro en (x, y), sin tocar el retraso de la cámara.
static func fill_pos_record(p: Player, x: int, y: int) -> void:
	p.pos_record.resize(C.POS_RECORD_ENTRIES * 2)
	for i in C.POS_RECORD_ENTRIES:
		p.pos_record[i * 2] = x
		p.pos_record[i * 2 + 1] = y
	p.pos_record_index = 0


## x del registro de hace n frames (0 = la de este frame). Solo válida
## después del step() del frame.
static func recorded_x(p: Player, n: int) -> int:
	var i := (p.pos_record_index - 1 - n) & (C.POS_RECORD_ENTRIES - 1)
	return p.pos_record[i * 2]


## Sonic_RecordPos (s2.asm L36409): Obj01_Control la llama después del modo y
## antes de Sonic_Water, también ahogándose (obj_control solo salta el modo).
static func record_pos(p: Player) -> void:
	record_at(p, p.pixel_x(), p.pixel_y())


## record_pos con la posición que tenía en ese punto del tick.
static func record_at(p: Player, x: int, y: int) -> void:
	if p.pos_record.size() != C.POS_RECORD_ENTRIES * 2:
		fill_pos_record(p, x, y)
		p.horiz_scroll_delay = 0
	p.pos_record[p.pos_record_index * 2] = x
	p.pos_record[p.pos_record_index * 2 + 1] = y
	p.pos_record_index = (p.pos_record_index + 1) & (C.POS_RECORD_ENTRIES - 1)


# --- Bias de cámara (Sonic_Lookup / Sonic_Duck / *_ResetScr) -----------------

## Obj01_ResetScr_Part2 (y Roll_/Jump_/Spindash_ResetScr): el bias vuelve 2 px
## por frame hacia el de defecto. No toca el contador.
static func reset_scr_part2(p: Player) -> void:
	if p.camera_bias_offset > 0:
		p.camera_bias_offset -= C.LOOK_BIAS_STEP
	elif p.camera_bias_offset < 0:
		p.camera_bias_offset += C.LOOK_BIAS_STEP


## Obj01_ResetScr: contador a 0 y bias hacia el de defecto.
static func reset_scr(p: Player) -> void:
	p.look_delay_counter = 0
	reset_scr_part2(p)


## Sonic_Lookup / Sonic_Duck (s2.asm L36797 / L36811): con arriba (o abajo)
## sostenido cuenta hasta $78 frames y luego mueve el bias 2 px por frame
## hasta +104 (o -88). Antes de llegar a $78 el bias sigue volviendo
## (ResetScr_Part2). Sin arriba ni abajo: Obj01_ResetScr.
static func lookup(p: Player, input: InputState) -> void:
	if not p.look_moves_camera or (not input.up and not input.down):
		reset_scr(p)
		return
	p.look_delay_counter += 1
	if p.look_delay_counter < C.LOOK_DELAY_FRAMES:
		reset_scr_part2(p)
		return
	p.look_delay_counter = C.LOOK_DELAY_FRAMES
	if input.up:
		if p.camera_bias_offset != C.LOOK_UP_MAX_OFFSET:
			p.camera_bias_offset += C.LOOK_BIAS_STEP
	elif p.camera_bias_offset != C.LOOK_DOWN_MIN_OFFSET:
		p.camera_bias_offset -= C.LOOK_BIAS_STEP
