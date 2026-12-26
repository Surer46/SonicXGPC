class_name FinalFallAct2SceneMetal
extends FinalFallAct2SceneCommon
## Escena 3 de Final Fall Acto 2 (frame 10, A158/A230): Metal Sonic y las
## esmeraldas (G221 #2130, #2132-#2134, #2162-#2168, #2287).

const SCENE_ID := "metal"

const METAL_TRIGGER_RECT := Rect2i(6059, 1551, 32, 450) ## Active 11 id 325, hotspot (0,0)
const METAL_KNUX_RECT := Rect2i(7313, 1650, 32, 164) ## cutscebe 5 id 341, hotspot (0,0)
const METAL_START_X := 6181 ## Active object 8 id 351
const METAL_START_Y := 1798
const METAL_MASTER_OFFSET_Y := -18 ## Decisión de Zuy (2026-12-05): Metal carga la Master Emerald
const METAL_RISE_START_TICK := 80
const METAL_RELEASE_TICK := 100
const METAL_RISE_ACCEL := 8 ## +0.2 * 40 (#2166)
const METAL_EMERALD_COUNT := 7
const METAL_EMERALD_ANGLE_GAP := 50 ## (#2162)
const METAL_EMERALD_ANGLE_STEP := 5 ## grados/tick (#2163)
const METAL_EMERALD_RADIUS_X := 20.0
const METAL_EMERALD_RADIUS_Y := 5.0
const METAL_EMERALD_OFFSET_Y := 13

var metal_started := false
var metal_done := false
var m11_alive := true
var m11_flag0 := false
var m11_a := 0
var m11_dash_sound_emitted := false
var metal_alive := true
var metal_x := METAL_START_X
var metal_y40 := METAL_START_Y * SCALE
var metal_vy40 := 0
var metal_emeralds_alive := true
## false: se lleva solo la Master Emerald (HYPER: las siete son de piedra).
var carries_emeralds := true
## Esmeraldas Active 19: {idx, angle, x, y, front}
var metal_emeralds: Array[Dictionary] = []


## Reinicia la escena al estado inicial del frame (#2162).
func reset() -> void:
	metal_started = false
	metal_done = false
	m11_alive = true
	m11_flag0 = false
	m11_a = 0
	m11_dash_sound_emitted = false
	metal_alive = true
	metal_x = METAL_START_X
	metal_y40 = METAL_START_Y * SCALE
	metal_vy40 = 0
	metal_emeralds_alive = true
	metal_emeralds.clear()
	for idx in METAL_EMERALD_COUNT:
		var angle := idx * METAL_EMERALD_ANGLE_GAP
		metal_emeralds.append({
			"idx": idx,
			"angle": angle,
			"x": metal_x + _emerald_offset_x(angle),
			"y": METAL_START_Y + METAL_EMERALD_OFFSET_Y + _emerald_offset_y(angle),
			"front": angle > 270 or angle <= 90,
		})


func step(players: Array, locks: FinalFallAct2SceneCommon.Locks) -> void:
	_step_knuckles(players, locks)
	_step_orbit()
	_step_trigger(players, locks)
	_step_chase(locks)


## #2287: con Knuckles (GlobalVal 1 == 2) al tocar cutscebe 5 se retira todo.
func _step_knuckles(players: Array, locks: FinalFallAct2SceneCommon.Locks) -> void:
	if not (metal_alive or metal_emeralds_alive or m11_alive):
		return
	for raw in players:
		var p := raw as Player
		if p == null or not is_instance_valid(p):
			continue
		if KnuxRock.is_knuckles(p) and _player_overlaps(p, METAL_KNUX_RECT):
			metal_emeralds_alive = false
			m11_alive = false
			metal_alive = false
			metal_done = true
			locks.unlock_scene(SCENE_ID)
			break


## #2163-#2165: órbita de las esmeraldas y ascenso de Metal Sonic.
func _step_orbit() -> void:
	if metal_alive:
		metal_y40 -= metal_vy40
	var metal_y := _to_px(metal_y40)
	if not metal_emeralds_alive:
		return
	for em in metal_emeralds:
		var angle := (int(em["angle"]) + METAL_EMERALD_ANGLE_STEP) % 360
		em["angle"] = angle
		em["x"] = metal_x + _emerald_offset_x(angle)
		em["y"] = metal_y + METAL_EMERALD_OFFSET_Y + _emerald_offset_y(angle)
		if angle > 270:
			em["front"] = true
		elif angle > 90:
			em["front"] = false


## #2130: disparador Active 11.
func _step_trigger(players: Array, locks: FinalFallAct2SceneCommon.Locks) -> void:
	if not m11_alive or m11_flag0 or metal_done:
		return
	for raw in players:
		var p := raw as Player
		if p == null or not is_instance_valid(p) or p.dead or p.drowning:
			continue
		if _player_overlaps(p, METAL_TRIGGER_RECT):
			m11_flag0 = true
			metal_started = true
			locks.lock(SCENE_ID, p)
			break


## #2132-#2134: bloqueo y frenado; #2166-#2168: despega y devuelve el control.
func _step_chase(locks: FinalFallAct2SceneCommon.Locks) -> void:
	if not m11_alive or not m11_flag0:
		return
	m11_a += 1
	if m11_a < BRAKE_MAX_TICKS:
		for p: Player in locks.players_locked_by(SCENE_ID):
			_apply_brake(p)
	if m11_a > METAL_RISE_START_TICK:
		metal_vy40 += METAL_RISE_ACCEL
		if not m11_dash_sound_emitted:
			m11_dash_sound_emitted = true
			sound_requested.emit("dash")
	if m11_a > METAL_RELEASE_TICK:
		m11_alive = false
		metal_done = true
		locks.unlock_scene(SCENE_ID)


## Piezas visibles de esta escena, en el orden en que las dibuja la vista.
func pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if metal_alive:
		var my := _to_px(metal_y40)
		out.append({
			"object": "Active object 8",
			"x": metal_x,
			"y": my,
			"anim": 0,
			"direction": 0,
			"front": false,
		})
		out.append({
			"object": "Master Emerald",
			"x": metal_x,
			"y": my + METAL_MASTER_OFFSET_Y,
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	if metal_emeralds_alive and carries_emeralds:
		for em in metal_emeralds:
			out.append({
				"object": "Active 19",
				"x": int(em["x"]),
				"y": int(em["y"]),
				"anim": int(em["idx"]),
				"direction": 0,
				"front": bool(em["front"]),
			})
	return out


## Las escenas cuyo disparador quedó atrás de un punto de control no se repiten.
func mark_passed_checkpoint(checkpoint_x: int) -> void:
	if checkpoint_x > METAL_TRIGGER_RECT.end.x:
		metal_done = true
		m11_alive = false
		metal_alive = false
		metal_emeralds_alive = false


func _emerald_offset_x(angle_deg: int) -> int:
	return int(sin(deg_to_rad(float(angle_deg))) * METAL_EMERALD_RADIUS_X)


func _emerald_offset_y(angle_deg: int) -> int:
	return int(cos(deg_to_rad(float(angle_deg))) * METAL_EMERALD_RADIUS_Y)


## Estado completo de la escena en este tick (A230).
func snapshot() -> Array:
	return [
		metal_started, metal_done, m11_alive, m11_flag0, m11_a,
		m11_dash_sound_emitted, metal_alive, metal_x, metal_y40, metal_vy40,
		metal_emeralds_alive, str(metal_emeralds),
	]
