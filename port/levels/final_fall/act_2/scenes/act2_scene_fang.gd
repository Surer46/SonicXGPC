class_name FinalFallAct2SceneFang
extends FinalFallAct2SceneCommon
## Escena 2 de Final Fall Acto 2 (frame 10, A158/A230): Fang y la bomba
## (G3 #71-#86).

const SCENE_ID := "fang"

const FANG_TRIGGER_RECT := Rect2i(9308, 1204, 86, 54) ## Active 15 id 226, hotspot (42,28)
const FANG_SHIP_START_X := 9472 ## Active object 13 id 280
const FANG_SHIP_START_Y := 1458
const FANG_JUMP_START_X := 9415 ## Active object 14 id 320
const FANG_JUMP_START_Y := 1527
const FANG_BOX_POS := Vector2i(9375, 1519) ## Active 16 id 317
const FANG_JUMP_TRIGGER_TICK := 70
## Salto ajustado sobre el original (-380, +1 px/tick, 63 ticks caía 45 px bajo
## el asiento). Con -442, grav 10 y vx 31/40 px/tick, la cima queda en y=1407
## y en el tick 66 aterriza exacto en el asiento (9466, 1438).
const FANG_JUMP_INIT_VY := -442
const FANG_JUMP_GRAV := 10 ## +0.25 * 40 (#76)
const FANG_JUMP_VX := 31 ## unidades de 1/40 px por tick
const FANG_JUMP_END_TICK := 66
const FANG_SHIP_BOB_STEP := 2 ## grados/tick (#72)
const FANG_SHIP_BOB_AMP := 2.0 ## px (#72)
const FANG_SHIP_ACCEL_TICK := 30
const FANG_SHIP_MAX_VX := 120 ## 3.0 * 40 (#80)
const FANG_SHIP_ACCEL := 4 ## +0.1 * 40 (#80)
const FANG_SHIP_EXIT_MARGIN := 30 ## view_right + 30 (#81)
## Ancho con el que se decide cuándo sale la nave (16:9). El original usaba el de
## la vista: en una pantalla más ancha la bomba tardaba más en explotar.
const FANG_REFERENCE_VIEW_WIDTH := 427
const FANG_RELEASE_TICK := 60 ## (#86)
const FANG_BOX_EXPLODE_TICK := 60 ## (#83)
const FANG_BOX_SHAKE := 25
const FANG_BOMB_OFFSET := Vector2i(1, -12)
const FANG_BOMB_LIFE := 10 ## (#84)
const FANG_BOMB_HALF_W := 42
const FANG_BOMB_HALF_H := 39
const FANG_EXPLOSIONS: Array[Vector2i] = [
	Vector2i(21, 34),
	Vector2i(16, -25),
	Vector2i(-10, 11),
	Vector2i(21, 12),
]

var fang_started := false
var fang_done := false
var fang_released := false
var f15_alive := true
var f15_flag0 := false
var f15_a := 0
var f13_alive := true
var f13_flag0 := false
var f13_base_y := FANG_SHIP_START_Y
var f13_x40 := FANG_SHIP_START_X * SCALE
var f13_y := FANG_SHIP_START_Y
var f13_angle := 0
var f13_c := 0
var f13_vx40 := 0
var f13_anim := 0
var f14_alive := true
var f14_flag0 := false
var f14_x40 := FANG_JUMP_START_X * SCALE
var f14_y40 := FANG_JUMP_START_Y * SCALE
var f14_vy40 := 0
var f14_b := 0
var f14_anim := 0
var f14_jump_sound_emitted := false
var f16_alive := true
var f16_flag0 := false
var f16_a := 0
var f16_exploded := false
## fangbomb vivas: {x, y, a}
var fang_bombs: Array[Dictionary] = []


## Reinicia la escena al estado inicial del frame (#71).
func reset() -> void:
	fang_started = false
	fang_done = false
	fang_released = false
	f15_alive = true
	f15_flag0 = false
	f15_a = 0
	f13_alive = true
	f13_flag0 = false
	f13_base_y = FANG_SHIP_START_Y
	f13_x40 = FANG_SHIP_START_X * SCALE
	f13_y = FANG_SHIP_START_Y
	f13_angle = 0
	f13_c = 0
	f13_vx40 = 0
	f13_anim = 0
	f14_alive = true
	f14_flag0 = false
	f14_x40 = FANG_JUMP_START_X * SCALE
	f14_y40 = FANG_JUMP_START_Y * SCALE
	f14_vy40 = 0
	f14_b = 0
	f14_anim = 0
	f14_jump_sound_emitted = false
	f16_alive = true
	f16_flag0 = false
	f16_a = 0
	f16_exploded = false
	fang_bombs.clear()


func step(level: Level, players: Array, view_rect: Rect2i, locks: FinalFallAct2SceneCommon.Locks) -> void:
	_step_always()
	_step_trigger(players, locks)
	_step_jump()
	_step_ship(view_rect, locks)
	_step_box()
	_step_bombs(level, players)


## #72: Always - vaivén y avance de Active object 13, edad de fangbomb.
func _step_always() -> void:
	if f13_alive:
		f13_angle = (f13_angle + FANG_SHIP_BOB_STEP) % 360
		f13_y = f13_base_y + int(cos(deg_to_rad(float(f13_angle))) * FANG_SHIP_BOB_AMP)
		f13_x40 += f13_vx40
	for bomb in fang_bombs:
		bomb["a"] = int(bomb["a"]) + 1


## #73: disparador Active 15.
func _step_trigger(players: Array, locks: FinalFallAct2SceneCommon.Locks) -> void:
	if not f15_alive or f15_flag0 or fang_done:
		return
	for raw in players:
		var p := raw as Player
		if p == null or not is_instance_valid(p) or p.dead or p.drowning:
			continue
		if _player_overlaps(p, FANG_TRIGGER_RECT):
			f15_flag0 = true
			fang_started = true
			locks.lock(SCENE_ID, p)
			break


## #74-#77: contador A, salto de Active object 14 y su física.
func _step_jump() -> void:
	if f15_alive and f15_flag0:
		f15_a += 1
	if f15_a > FANG_JUMP_TRIGGER_TICK and not f14_jump_sound_emitted:
		f14_jump_sound_emitted = true
		f14_vy40 = FANG_JUMP_INIT_VY
		f14_flag0 = true
		sound_requested.emit("Sound_Jump")
	if f14_alive and f14_flag0:
		f14_vy40 += FANG_JUMP_GRAV
		@warning_ignore("integer_division")
		f14_y40 += f14_vy40 / 2
		f14_anim = 1
		f14_x40 += FANG_JUMP_VX
		f14_b += 1
	if f14_alive and f14_flag0 and f14_b > FANG_JUMP_END_TICK:
		f14_alive = false
		f13_anim = 1
		f13_flag0 = true


## #78-#81 y #86: contador, aceleración, salida por la derecha y liberación.
func _step_ship(view_rect: Rect2i, locks: FinalFallAct2SceneCommon.Locks) -> void:
	if f13_alive and f13_flag0:
		f13_c += 1
	if f13_alive and f13_c > FANG_SHIP_ACCEL_TICK:
		f13_anim = 2
		if f13_vx40 < FANG_SHIP_MAX_VX:
			f13_vx40 += FANG_SHIP_ACCEL
	if f13_c > FANG_RELEASE_TICK and not fang_released:
		fang_released = true
		locks.unlock_scene(SCENE_ID)
	if not f13_alive or f13_c <= FANG_SHIP_ACCEL_TICK:
		return
	var ship_left := _to_px(f13_x40) - FANG_SHIP_EXIT_MARGIN
	@warning_ignore("integer_division")
	var reference_right := view_rect.get_center().x + FANG_REFERENCE_VIEW_WIDTH / 2
	if ship_left > reference_right:
		f16_flag0 = true
	if ship_left > maxi(view_rect.end.x, reference_right):
		f13_alive = false
		f14_alive = false
		f15_alive = false
		# Defecto del original: si Active 13 sale antes de C > 60, #86 ya no se cumple.
		if not fang_released:
			fang_released = true
			locks.unlock_scene(SCENE_ID)


## #82-#83: contador de Active 16 y su explosión con A > 60.
func _step_box() -> void:
	if f16_alive and f16_flag0:
		f16_a += 1
	if f16_alive and f16_a > FANG_BOX_EXPLODE_TICK and not f16_exploded:
		f16_exploded = true
		shake_requested.emit(FANG_BOX_SHAKE)
		for offset in FANG_EXPLOSIONS:
			effect_requested.emit("Effects_Explosion01", FANG_BOX_POS + offset)
		f16_alive = false
		fang_done = true
		sound_requested.emit("39lo")
		fang_bombs.append({
			"x": FANG_BOX_POS.x + FANG_BOMB_OFFSET.x,
			"y": FANG_BOX_POS.y + FANG_BOMB_OFFSET.y,
			"a": 0,
		})


## #85: daño por fangbomb (antes de #84 para que exista durante sus 10 ticks)
## y #84: destruir fangbomb con A > 10.
func _step_bombs(level: Level, players: Array) -> void:
	for bomb in fang_bombs:
		var bx := int(bomb["x"])
		var by := int(bomb["y"])
		var rect := Rect2i(bx - FANG_BOMB_HALF_W, by - FANG_BOMB_HALF_H, FANG_BOMB_HALF_W * 2, FANG_BOMB_HALF_H * 2)
		for raw in players:
			var p := raw as Player
			if p == null or not is_instance_valid(p) or not PlayerHealth.can_be_hurt(p):
				continue
			if _player_overlaps(p, rect):
				PlayerHealth.hurt(p, bx, level)
	var keep_bombs: Array[Dictionary] = []
	for bomb in fang_bombs:
		if int(bomb["a"]) <= FANG_BOMB_LIFE:
			keep_bombs.append(bomb)
	fang_bombs = keep_bombs


## Piezas visibles de esta escena, en el orden en que las dibuja la vista.
func pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if f13_alive:
		out.append({
			"object": "Active object 13",
			"x": _to_px(f13_x40),
			"y": f13_y,
			"anim": f13_anim,
			"direction": 0,
			"front": false,
		})
	if f14_alive:
		out.append({
			"object": "Active object 14",
			"x": _to_px(f14_x40),
			"y": _to_px(f14_y40),
			"anim": f14_anim,
			"direction": 0,
			"front": false,
		})
	if f16_alive:
		out.append({
			"object": "Active 16",
			"x": FANG_BOX_POS.x,
			"y": FANG_BOX_POS.y,
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	return out


## Las escenas cuyo disparador quedó atrás de un punto de control no se repiten.
func mark_passed_checkpoint(checkpoint_x: int) -> void:
	if checkpoint_x > FANG_TRIGGER_RECT.end.x:
		fang_done = true
		fang_released = true
		f13_alive = false
		f14_alive = false
		f15_alive = false
		f16_alive = false


## Estado completo de la escena en este tick (A230).
func snapshot() -> Array:
	return [
		fang_started, fang_done, fang_released, f15_alive, f15_flag0, f15_a,
		f13_alive, f13_flag0, f13_base_y, f13_x40, f13_y, f13_angle, f13_c, f13_vx40,
		f13_anim, f14_alive, f14_flag0, f14_x40, f14_y40, f14_vy40, f14_b, f14_anim,
		f14_jump_sound_emitted, f16_alive, f16_flag0, f16_a, f16_exploded,
		str(fang_bombs),
	]
