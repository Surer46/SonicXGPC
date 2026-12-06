class_name LevelTriggers
extends RefCounted
## Disparadores del layout de un acto (kind == "trigger", bloque A16).
##
## Estado y paso de los disparadores de Final Fall (frames 9 y 10):
## - Estado de fondo para A17 (parallax): bg_outside, bg_inside, bg_inside_2,
##   bg_outside_2 (frame 9 G225 #2203/#2211-#2213/#2331; frame 10 G222
##   #2186-#2190). Emite background_changed(state) cuando cambia el valor del
##   contador `background`.

const C = preload("res://engine/physics_constants.gd")

signal background_changed(state: int)

const BG_TYPES := ["bg_outside", "bg_inside", "bg_inside_2", "bg_outside_2"]


class Trigger:
	extends RefCounted
	var id := 0
	var object_name := ""
	var trigger_type := ""
	## Rectángulo de activación AABB en píxeles enteros: (x - hx, y - hy, w, h).
	var rect := Rect2i()
	var active := true

	static func create(p_id: int, p_name: String, p_type: String, p_rect: Rect2i) -> Trigger:
		var t := Trigger.new()
		t.id = p_id
		t.object_name = p_name
		t.trigger_type = p_type
		t.rect = p_rect
		return t


var triggers: Array = []
var frame_index := -1
## Valor actual del contador `background` de Fusion (para A17).
var background_state := C.BG_STATE_DEFAULT
var _initialized := false


## Tipos de disparador soportados por este módulo.
static func supports(trigger_type: String) -> bool:
	return trigger_type in BG_TYPES


## Caja del objeto `Player` de Fusion (28x28 con hotspot (14, 14), igual que LayerSwitcher).
static func player_box(p: Player) -> Rect2i:
	return Rect2i(
		p.pixel_x() - C.FUSION_PLAYER_BOX_HALF,
		p.pixel_y() - C.FUSION_PLAYER_BOX_HALF,
		C.FUSION_PLAYER_BOX_SIZE,
		C.FUSION_PLAYER_BOX_SIZE
	)


## Valor del contador `background` que asigna un trigger bg_* según el frame.
## Devuelve -1 si el tipo no aplica.
static func bg_state_for(trigger_type: String, p_frame_index: int) -> int:
	if p_frame_index == C.FRAME_FINAL_FALL_2:
		match trigger_type:
			"bg_outside_2":
				return C.BG_STATE_FF2_OUTSIDE_2
			"bg_outside":
				return C.BG_STATE_FF2_OUTSIDE
			"bg_inside", "bg_inside_2":
				return C.BG_STATE_FF2_INSIDE
	else:
		match trigger_type:
			"bg_outside", "bg_outside_2":
				return C.BG_STATE_FF1_OUTSIDE
			"bg_inside", "bg_inside_2":
				return C.BG_STATE_FF1_INSIDE
	return -1


## Orden de evaluación de los tipos bg_* en Fusion dentro de cada tick:
## Frame 9: #2211 outside -> #2212 inside -> #2213 inside 2.
## Frame 10: #2186 outside -> #2187 inside -> #2188 outside 2 -> #2189 inside 2.
static func _bg_order(p_frame_index: int) -> Array[String]:
	if p_frame_index == C.FRAME_FINAL_FALL_2:
		return ["bg_outside", "bg_inside", "bg_outside_2", "bg_inside_2"]
	return ["bg_outside", "bg_inside", "bg_inside_2", "bg_outside_2"]


func setup(p_triggers: Array, p_frame_index: int = -1) -> void:
	triggers = p_triggers
	frame_index = p_frame_index
	background_state = C.BG_STATE_DEFAULT
	_initialized = false
	for t: Trigger in triggers:
		t.active = true


func clear() -> void:
	triggers = []
	frame_index = -1
	background_state = C.BG_STATE_DEFAULT
	_initialized = false


func step(level: Node) -> void:
	var players: Array = level.players
	if not _initialized:
		_initialized = true
		_apply_start_of_frame_bg(players)
	_step_bg(players, level.tick_count)


func _apply_start_of_frame_bg(players: Array) -> void:
	# Frame 9 G225 #2203: Start of frame, si Player_MovementValues.Y > 2814 -> background = 1.
	if frame_index == C.FRAME_FINAL_FALL_1:
		for p: Player in players:
			if p.pixel_y() > C.BG_FF1_START_INSIDE_Y:
				_set_background_state(C.BG_STATE_FF1_INSIDE)


func _step_bg(players: Array, tick_count: int) -> void:
	var order := _bg_order(frame_index)
	for p: Player in players:
		var box := player_box(p)
		for tt: String in order:
			for t: Trigger in triggers:
				if not t.active or t.trigger_type != tt:
					continue
				if t.rect.intersects(box):
					var st := bg_state_for(tt, frame_index)
					if st >= 0:
						_set_background_state(st)
		# Frame 10 G222 #2190: X > 1500 y Timer < 500 ms (30 ticks) -> background = 1.
		if frame_index == C.FRAME_FINAL_FALL_2 and tick_count < C.BG_FF2_CHECKPOINT_TICKS and p.pixel_x() > C.BG_FF2_CHECKPOINT_X:
			_set_background_state(C.BG_STATE_FF2_OUTSIDE)


func _set_background_state(new_state: int) -> void:
	if new_state == background_state:
		return
	background_state = new_state
	background_changed.emit(background_state)
