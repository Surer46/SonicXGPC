class_name FinalFallAct2Scenes
extends RefCounted
## Simulación de las tres escenas de Final Fall Acto 2 (frame 10 del .mfa, A158):
##   1. Persecución de Eggman (G221 #2131, #2135-#2161)
##   2. Fang y la bomba (G3 #71-#86)
##   3. Metal Sonic y las esmeraldas (G221 #2130, #2132-#2134, #2162-#2168, #2287)
##
## No conoce el dibujo ni el audio: avisa con señales y expone `get_pieces()`
## con las piezas visibles (object, x, y, anim, direction, front) y
## `visible_parts()` con las mismas piezas en orden de dibujo (A160).
## Tiempos, posiciones y velocidades son de la escena (no física del jugador),
## con aritmética entera escalada por `SCALE := 40` para que 0.5, 0.25, 0.2, 0.1
## y 9.5/2 sean exactos sin acumular coma flotante.

signal sound_requested(sample_name: String)
signal music_requested(action: String, sample_name: String, value: int)
signal effect_requested(effect_name: String, pos: Vector2i)
signal shake_requested(amount: int)
signal background_requested(state: int)

## Factor entero para posiciones y velocidades exactas de la escena.
## En base 40: 1.0 = 40, 0.5 = 20, 0.25 = 10, 0.2 = 8, 0.1 = 4, 9.5 = 380.
const SCALE := 40

## Identificadores internos de escena para el bloqueo de control.
const SCENE_EGGMAN := "eggman"
const SCENE_FANG := "fang"
const SCENE_METAL := "metal"

## Caja de colisión por defecto del jugador (28x28 alrededor de su centro).
const PLAYER_HALF_W := 14
const PLAYER_HALF_H := 14

## --- Constantes de freno de jugador (#2133-#2136) ---
const BRAKE_THRESHOLD_PX := 5
const BRAKE_FAST_SUB := 128 ## 0.5 px/tick en subpíxeles (1/256)
const BRAKE_SLOW_SUB := 26 ## ~0.1 px/tick en subpíxeles (25.6 -> 26)
const BRAKE_MAX_TICKS := 300

## --- Escena 1: Persecución de Eggman (G221 #2131, #2135-#2161) ---
const EGG_TRIGGER_RECT := Rect2i(1166, 750, 32, 450) ## cutscebe id 121, hotspot (0,0)
const EGG_START_X := 1406 ## eggman chase big id 232
const EGG_START_Y := 1271
const EGG_FOLLOW_OFFSET_X := 100
const EGG_VY_LIFT := -160 ## -4.0 * 40 (#2140)
## A188 (decisión de Zuy): la nave entra desde fuera de la vista. La subida de
## #2140 (tick 61) se adelanta estos ticks y sale de tantos pasos más abajo, así
## que desde el tick 61 va como en el original. Antes de subir no se muestra.
const EGG_ENTRY_LEAD_TICKS := 7
const EGG_VY_LIFT_START := 60 - EGG_ENTRY_LEAD_TICKS
const EGG_ENTRY_Y40 := EGG_START_Y * SCALE - EGG_ENTRY_LEAD_TICKS * (EGG_VY_LIFT + EGG_VY_GRAV_STEP)
const EGG_VY_LIFT_END := 95
const EGG_VY_GRAV_END := 360
const EGG_VY_GRAV_STEP := 8 ## +0.2 * 40 (#2141)
const EGG_VY_EXIT_STEP := 4 ## -0.1 * 40 (#2146)
const EGG_LOOK_UP_START := 120
const EGG_LOOK_UP_END := 340
const EGG_FACE_RIGHT_START := 80
const EGG_SHOT_TICKS: Array[int] = [150, 200, 250, 300]
const EGG_SHOT_OFFSET_1 := Vector2i(-25, -11)
const EGG_SHOT_OFFSET_2 := Vector2i(10, -6)
const EGG_SHOT_ACCEL := 10 ## -0.25 * 40 (#2147)
const EGG_SHOT_MAX_VY := -800 ## -20.0 * 40 (#2148)
const EGG_SHOT_CULL_MARGIN := 100 ## view_top - 100 (#2149)
const EGG_CONTROL_RELEASE_TICK := 340
const EGG_SHAKE_AMOUNT := 20
const EGG_BOOM_TICKS: Array[int] = [450, 470, 500, 540, 569, 580, 630, 645, 675]
const EGG_BOOM_LONG_TICK := 470
const EGG_MUSIC_VOLUME := 64
const EGG_MUSIC_TRANSITION := "Music transition"
const EGG_MUSIC_MAIN := "Final Fall Zone (2007)"
const EGG_BG_AFTER_CHASE := 1

## --- Escena 2: Fang (G3 #71-#86) ---
const FANG_TRIGGER_RECT := Rect2i(9308, 1204, 86, 54) ## Active 15 id 226, hotspot (42,28)
const FANG_SHIP_START_X := 9472 ## Active object 13 id 280
const FANG_SHIP_START_Y := 1458
const FANG_JUMP_START_X := 9415 ## Active object 14 id 320
const FANG_JUMP_START_Y := 1527
const FANG_BOX_POS := Vector2i(9375, 1519) ## Active 16 id 317
const FANG_JUMP_TRIGGER_TICK := 70
const FANG_JUMP_INIT_VY := -380 ## -9.5 * 40 (#75)
const FANG_JUMP_GRAV := 10 ## +0.25 * 40 (#76)
const FANG_JUMP_END_TICK := 63
const FANG_SHIP_BOB_STEP := 2 ## grados/tick (#72)
const FANG_SHIP_BOB_AMP := 2.0 ## px (#72)
const FANG_SHIP_ACCEL_TICK := 30
const FANG_SHIP_MAX_VX := 120 ## 3.0 * 40 (#80)
const FANG_SHIP_ACCEL := 4 ## +0.1 * 40 (#80)
const FANG_SHIP_EXIT_MARGIN := 30 ## view_right + 30 (#81)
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

## --- Escena 3: Metal Sonic (G221 #2130, #2132-#2134, #2162-#2168, #2287) ---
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

## --- Objetos del .mfa que las escenas mueven (A160) ---
## Salen de lo inerte: la vista los dibuja desde visible_parts().
const PIECE_NAMES: Array[String] = [
	"eggman chase big", "Active object 13", "Active object 14", "Active 16",
	"Active object 8", "Master Emerald", "Active 19",
]
## 'fangbomb' del layout: su entrada solo presta el objeto a las creadas (#83).
const BOMB_NAME := "fangbomb"
## Piezas que pueden no tener entrada en el nivel: nombre -> object_handle y capa
## del .mfa. 'Active 8' (frame 10) lo crean #2142-#2145; 'Master Emerald' y las
## 'Active 19' esperan bajo el borde del mapa y el cargador las descarta.
const OFF_MAP_PARTS := {
	"Active 8": {"handle": 1222, "layer": 1},
	"Master Emerald": {"handle": 334, "layer": 1},
	"Active 19": {"handle": 1290, "layer": 1},
}
## Puesto de la Master Emerald al dibujar: su id del layout, delante de Metal
## Sonic ('Active object 8', 351) como en el .mfa.
const MASTER_EMERALD_RANK := 365
## Disparadores de fondo que #2160 destruye ('outside 2' e 'inside 2').
const BG_TRIGGERS_REMOVED: Array[String] = ["bg_outside_2", "bg_inside_2"]


## #2138 (Player_Input A = 1): sustituye la entrada por «arriba». Sigue leyendo
## la fuente original para que un replay no se desfase.
class _LookUpInput:
	extends InputSource
	var inner: InputSource

	func _init(p_inner: InputSource = null) -> void:
		inner = p_inner

	func poll() -> InputState:
		if inner != null:
			inner.poll()
		var s := InputState.new()
		s.up = true
		return s


## Nombre de pieza -> ids del layout, en orden.
var _layout_ids := {}
## Jugador con la entrada sustituida por _LookUpInput (null si ninguno).
var _looker: Player = null
## true si los disparadores BG_TRIGGERS_REMOVED están desactivados.
var _bg_triggers_off := false

## Estado de bloqueo de control por jugador: id -> {player: Player, scenes: Array[String]}.
var _locks: Dictionary = {}

## --- Estado escena 1: Eggman ---
var egg_flag0 := false
var egg_done := false
var egg_a := 0
var egg_x := EGG_START_X
var egg_y40 := EGG_ENTRY_Y40
var egg_vy40 := 0
var egg_visible := false
var egg_front := false
var egg_actor_id := -1
var egg_shots_fired: Array[bool] = [false, false, false, false]
var egg_booms_fired: Array[bool] = []
var egg_transition_started := false
var egg_main_music_requested := false
var egg_bg_removed := false
## Active 8 vivos: {x, y40, vy40}
var egg_projectiles: Array[Dictionary] = []

## --- Estado escena 2: Fang ---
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
var f14_x := FANG_JUMP_START_X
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

## --- Estado escena 3: Metal Sonic ---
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
## Esmeraldas Active 19: {idx, angle, x, y, front}
var metal_emeralds: Array[Dictionary] = []


func _init() -> void:
	reset()


## Las escenas del nivel: se queda con las entradas inertes que mueve (las quita
## de la lista) y anota sus ids.
static func create(inert: Array) -> FinalFallAct2Scenes:
	var scenes := FinalFallAct2Scenes.new()
	var keep: Array = []
	for e: Dictionary in inert:
		var oname := str(e["object"])
		if oname in PIECE_NAMES or oname == BOMB_NAME:
			if not scenes._layout_ids.has(oname):
				scenes._layout_ids[oname] = []
			scenes._layout_ids[oname].append(int(e["id"]))
		if not oname in PIECE_NAMES:
			keep.append(e)
	inert.assign(keep)
	return scenes


## Ids del layout que pueden salir en visible_parts().
func layout_ids() -> Array[int]:
	var ids: Array[int] = []
	for list: Array in _layout_ids.values():
		ids.append_array(list)
	return ids


## Objetos que se dibujan sin entrada en el layout.
func extra_handles() -> Array[int]:
	var handles: Array[int] = []
	for spec: Dictionary in OFF_MAP_PARTS.values():
		handles.append(int(spec["handle"]))
	return handles


## Piezas visibles de atrás hacia delante: {key, id (-1 sin layout), handle y
## layer (solo si id es -1), x, y, anim, direction}. El orden sigue los ids del
## layout; #2142 (Eggman) y #2164 / #2165 (esmeraldas) mandan al frente o al fondo.
func visible_parts() -> Array[Dictionary]:
	var back: Array[Dictionary] = []
	var ranked: Array = []
	var front: Array[Dictionary] = []
	var count := {}
	for piece: Dictionary in get_pieces():
		var oname := str(piece["object"])
		var n := int(count.get(oname, 0))
		count[oname] = n + 1
		var ids: Array = _layout_ids.get(oname, [])
		var part := piece.duplicate()
		part["key"] = "%s#%d" % [oname, n]
		part["id"] = -1 if ids.is_empty() else int(ids[n % ids.size()])
		if ids.is_empty():
			if not OFF_MAP_PARTS.has(oname):
				push_warning("FinalFallAct2Scenes: '%s' sin objeto conocido, no se dibuja" % oname)
				continue
			part.merge(OFF_MAP_PARTS[oname])
		if oname == "Active 19":
			(front if piece["front"] else back).append(part)
			continue
		# Disparos y bombas se crean en juego: encima de lo que ya estaba.
		var rank: int = part["id"]
		if oname == "Master Emerald":
			rank = MASTER_EMERALD_RANK
		elif oname == "Active 8" or oname == BOMB_NAME:
			rank = 1 << 20
		if oname == "eggman chase big" and piece["front"]:
			rank = 1 << 21
		ranked.append([rank, ranked.size(), part])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for r: Array in ranked:
		back.append(r[2])
	back.append_array(front)
	return back


## true mientras el acto conserva la música de entrada: la escena de Eggman aún
## no terminó (#2160) ni quedó atrás de un punto de control.
func is_intro_music_pending() -> bool:
	return not egg_transition_started and not is_intro_skipped()


## true si la escena de Eggman se consumió sin reproducirse (punto de control).
func is_intro_skipped() -> bool:
	return egg_done and not egg_flag0


## p reaparece. Si no queda otro jugador en juego, el frame vuelve a empezar como
## en el original y solo se consumen las escenas anteriores al punto de reaparición.
func on_player_respawn(p: Player, level: Level) -> void:
	for q: Player in level.players:
		if q != p and not q.dead and not q.gone:
			return
	reset()
	mark_passed_checkpoint(p.pixel_x())
	if egg_bg_removed:
		background_requested.emit(EGG_BG_AFTER_CHASE)


## p sale del nivel: se le devuelve la entrada y el control.
func on_player_removed(p: Player) -> void:
	if p == _looker:
		_release_look_up()
	if _locks.erase(p.get_instance_id()):
		p.control_locked = false


## Reinicia las tres escenas al estado inicial del frame (#71, #2162) y libera
## cualquier bloqueo de control pendiente.
func reset() -> void:
	_release_look_up()
	_unlock_all()

	egg_flag0 = false
	egg_done = false
	egg_a = 0
	egg_x = EGG_START_X
	egg_y40 = EGG_ENTRY_Y40
	egg_vy40 = 0
	egg_visible = false
	egg_front = false
	egg_actor_id = -1
	egg_shots_fired = [false, false, false, false]
	egg_booms_fired = []
	egg_booms_fired.resize(EGG_BOOM_TICKS.size())
	for i in egg_booms_fired.size():
		egg_booms_fired[i] = false
	egg_transition_started = false
	egg_main_music_requested = false
	egg_bg_removed = false
	egg_projectiles.clear()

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
	f14_x = FANG_JUMP_START_X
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


## true mientras la escena de introducción de Eggman está activa y todavía no
## ha pedido la transición musical (#2160).
func is_intro_scene_active() -> bool:
	return egg_flag0 and not egg_transition_started


## ID de instancia del jugador que debe mirar hacia arriba (#2138: M = 2,
## Player_Input A = 1) durante la escena de Eggman, o -1 si ninguno.
## Player solo alcanza ese estado por entrada: _sync_look_up() la sustituye.
func looking_up_player_id() -> int:
	if egg_flag0 and egg_actor_id != -1 and egg_a > EGG_LOOK_UP_START and egg_a < EGG_LOOK_UP_END:
		return egg_actor_id
	return -1


## Avisa que terminó una pista musical (para #2161: tras "Music transition").
func notify_music_finished(sample_name: String) -> void:
	if sample_name == EGG_MUSIC_TRANSITION and egg_transition_started and not egg_main_music_requested:
		egg_main_music_requested = true
		music_requested.emit("play", EGG_MUSIC_MAIN, EGG_MUSIC_VOLUME)


## Marca como consumidas las escenas cuyo disparador quedó atrás de un punto
## de control, para que no se repitan al reaparecer en ese checkpoint.
func mark_passed_checkpoint(checkpoint_x: int) -> void:
	if checkpoint_x > EGG_TRIGGER_RECT.end.x:
		egg_done = true
		egg_bg_removed = true
	if checkpoint_x > METAL_TRIGGER_RECT.end.x:
		metal_done = true
		m11_alive = false
		metal_alive = false
		metal_emeralds_alive = false
	if checkpoint_x > FANG_TRIGGER_RECT.end.x:
		fang_done = true
		fang_released = true
		f13_alive = false
		f14_alive = false
		f15_alive = false
		f16_alive = false


## Avanza un tick (60 Hz) las tres escenas.
## `view_rect` representa Storyboard.expr_2..5 (izquierda, arriba, ancho, alto).
func step(level: Level, players: Array, view_rect: Rect2i) -> void:
	_prune_invalid_locks(players)
	_step_eggman(players, view_rect)
	_step_fang(level, players, view_rect)
	_step_metal(players)
	# Sin nivel (pruebas de la escena) no hay a quién darle entrada ni fondo.
	if level != null:
		_sync_look_up(players)
		_sync_bg_triggers(level)


func _sync_look_up(players: Array) -> void:
	var p := _find_player_by_id(players, looking_up_player_id())
	if p != _looker:
		_release_look_up()
		if p != null:
			p.input_source = _LookUpInput.new(p.input_source)
			p.look_moves_camera = false
			_looker = p
	# La entrada ya está sustituida; control_locked la dejaría vacía.
	if _looker != null:
		_looker.control_locked = false


func _release_look_up() -> void:
	if is_instance_valid(_looker):
		_looker.look_moves_camera = true
	if is_instance_valid(_looker) and _looker.input_source is _LookUpInput:
		_looker.input_source = (_looker.input_source as _LookUpInput).inner
		_looker.control_locked = _locks.has(_looker.get_instance_id())
	_looker = null


## #2160 destruye 'outside 2' e 'inside 2'; al reiniciar la escena vuelven.
func _sync_bg_triggers(level: Level) -> void:
	if _bg_triggers_off == egg_bg_removed:
		return
	_bg_triggers_off = egg_bg_removed
	for t: LevelTriggers.Trigger in level.triggers.triggers:
		if t.trigger_type in BG_TRIGGERS_REMOVED:
			t.active = not _bg_triggers_off


## Devuelve las piezas visibles actuales para que presentation/ las dibuje.
func get_pieces() -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	if egg_visible:
		pieces.append({
			"object": "eggman chase big",
			"x": egg_x,
			"y": _to_px(egg_y40),
			"anim": 0,
			"direction": 0,
			"front": egg_front,
		})
	for proj in egg_projectiles:
		pieces.append({
			"object": "Active 8",
			"x": int(proj["x"]),
			"y": _to_px(int(proj["y40"])),
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	if f13_alive:
		pieces.append({
			"object": "Active object 13",
			"x": _to_px(f13_x40),
			"y": f13_y,
			"anim": f13_anim,
			"direction": 0,
			"front": false,
		})
	if f14_alive:
		pieces.append({
			"object": "Active object 14",
			"x": f14_x,
			"y": _to_px(f14_y40),
			"anim": f14_anim,
			"direction": 0,
			"front": false,
		})
	if f16_alive:
		pieces.append({
			"object": "Active 16",
			"x": FANG_BOX_POS.x,
			"y": FANG_BOX_POS.y,
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	for bomb in fang_bombs:
		pieces.append({
			"object": "fangbomb",
			"x": int(bomb["x"]),
			"y": int(bomb["y"]),
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	if metal_alive:
		var my := _to_px(metal_y40)
		pieces.append({
			"object": "Active object 8",
			"x": metal_x,
			"y": my,
			"anim": 0,
			"direction": 0,
			"front": false,
		})
		pieces.append({
			"object": "Master Emerald",
			"x": metal_x,
			"y": my + METAL_MASTER_OFFSET_Y,
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	if metal_emeralds_alive:
		for em in metal_emeralds:
			pieces.append({
				"object": "Active 19",
				"x": int(em["x"]),
				"y": int(em["y"]),
				"anim": int(em["idx"]),
				"direction": 0,
				"front": bool(em["front"]),
			})
	return pieces


# --- Escena 1: Eggman (G221 #2131, #2135-#2161) --------------------------------

func _step_eggman(players: Array, view_rect: Rect2i) -> void:
	# #2131: disparador cutscebe
	if not egg_flag0 and not egg_done:
		for raw in players:
			var p := raw as Player
			if p == null or not is_instance_valid(p) or p.dead or p.drowning:
				continue
			if _player_overlaps(p, EGG_TRIGGER_RECT):
				egg_flag0 = true
				egg_done = true
				egg_actor_id = p.get_instance_id()
				_lock(SCENE_EGGMAN, p)
				break

	if egg_flag0:
		var actor := _find_player_by_id(players, egg_actor_id)
		if actor != null and (actor.dead or actor.drowning):
			_unlock_scene(SCENE_EGGMAN)
			egg_actor_id = -1
			actor = null

		# #2135, #2136, #2159: frenado y bloqueo antes de tick 300
		if egg_a < BRAKE_MAX_TICKS and actor != null:
			_apply_brake(actor)
			_lock(SCENE_EGGMAN, actor)

		# #2137: contador, Y de Eggman, X = jugador + 100, mostrar (A188: al subir)
		egg_a += 1
		egg_y40 += egg_vy40
		if actor != null:
			egg_x = actor.pixel_x() + EGG_FOLLOW_OFFSET_X
		egg_visible = egg_a > EGG_VY_LIFT_START

		# #2139: girar a la derecha una vez entre 81 y 299
		if actor != null and egg_a > EGG_FACE_RIGHT_START and egg_a < BRAKE_MAX_TICKS and actor.facing_left:
			actor.facing_left = false

		# #2138: entre 121 y 339 el jugador queda mirando hacia arriba (M = 2,
		# Player_Input A = 1); se expone vía looking_up_player_id() para A160.

		# #2140: impulso hacia arriba entre 61 (A188: antes) y 95
		if egg_a > EGG_VY_LIFT_START and egg_a <= EGG_VY_LIFT_END:
			egg_vy40 = EGG_VY_LIFT

		# #2141: recuperación hacia 0 antes de 360
		if egg_a < EGG_VY_GRAV_END and egg_vy40 < 0:
			egg_vy40 += EGG_VY_GRAV_STEP

		# #2142-#2145: 4 tandas de Active 8 (ticks 151, 201, 251, 301)
		for i in EGG_SHOT_TICKS.size():
			if not egg_shots_fired[i] and egg_a > EGG_SHOT_TICKS[i]:
				egg_shots_fired[i] = true
				_spawn_egg_shot_pair()
				sound_requested.emit("dash")
				egg_front = true
				if i == EGG_SHOT_TICKS.size() - 1:
					background_requested.emit(EGG_BG_AFTER_CHASE)

		# #2146: salida hacia arriba después de 360
		if egg_a > EGG_VY_GRAV_END and egg_vy40 > EGG_VY_LIFT:
			egg_vy40 -= EGG_VY_EXIT_STEP

		# #2160: liberar control y pedir transición musical
		if egg_a > EGG_CONTROL_RELEASE_TICK and not egg_transition_started:
			egg_transition_started = true
			egg_bg_removed = true
			music_requested.emit("channel_volume", "", EGG_MUSIC_VOLUME)
			_unlock_scene(SCENE_EGGMAN)
			music_requested.emit("play", EGG_MUSIC_TRANSITION, EGG_MUSIC_VOLUME)

		# #2150-#2158: sacudidas y explosiones de 450 a 675
		for i in EGG_BOOM_TICKS.size():
			var t := EGG_BOOM_TICKS[i]
			if not egg_booms_fired[i] and egg_a > t:
				egg_booms_fired[i] = true
				shake_requested.emit(EGG_SHAKE_AMOUNT)
				var sample := "39lo" if t == EGG_BOOM_LONG_TICK else "39short"
				sound_requested.emit(sample)

	# #2147-#2149: movimiento, tope y descarte de Active 8
	var view_top := view_rect.position.y
	var keep: Array[Dictionary] = []
	for proj in egg_projectiles:
		var vy40 := int(proj["vy40"])
		var y40 := int(proj["y40"]) + vy40
		vy40 -= EGG_SHOT_ACCEL
		if vy40 <= EGG_SHOT_MAX_VY:
			vy40 = EGG_SHOT_MAX_VY
		if _to_px(y40) >= view_top - EGG_SHOT_CULL_MARGIN:
			proj["y40"] = y40
			proj["vy40"] = vy40
			keep.append(proj)
	egg_projectiles = keep


func _spawn_egg_shot_pair() -> void:
	var ey := _to_px(egg_y40)
	egg_projectiles.append({
		"x": egg_x + EGG_SHOT_OFFSET_1.x,
		"y40": (ey + EGG_SHOT_OFFSET_1.y) * SCALE,
		"vy40": 0,
	})
	egg_projectiles.append({
		"x": egg_x + EGG_SHOT_OFFSET_2.x,
		"y40": (ey + EGG_SHOT_OFFSET_2.y) * SCALE,
		"vy40": 0,
	})


# --- Escena 2: Fang (G3 #71-#86) -----------------------------------------------

func _step_fang(level: Level, players: Array, view_rect: Rect2i) -> void:
	# #72: Always - vaivén y avance de Active object 13, edad de fangbomb
	if f13_alive:
		f13_angle = (f13_angle + FANG_SHIP_BOB_STEP) % 360
		f13_y = f13_base_y + int(cos(deg_to_rad(float(f13_angle))) * FANG_SHIP_BOB_AMP)
		f13_x40 += f13_vx40

	for bomb in fang_bombs:
		bomb["a"] = int(bomb["a"]) + 1

	# #73: disparador Active 15
	if f15_alive and not f15_flag0 and not fang_done:
		for raw in players:
			var p := raw as Player
			if p == null or not is_instance_valid(p) or p.dead or p.drowning:
				continue
			if _player_overlaps(p, FANG_TRIGGER_RECT):
				f15_flag0 = true
				fang_started = true
				_lock(SCENE_FANG, p)
				break

	# #74: mantener control bloqueado y contar A
	if f15_alive and f15_flag0:
		f15_a += 1

	# #75: salto de Active object 14 tras A > 70
	if f15_a > FANG_JUMP_TRIGGER_TICK and not f14_jump_sound_emitted:
		f14_jump_sound_emitted = true
		f14_vy40 = FANG_JUMP_INIT_VY
		f14_flag0 = true
		sound_requested.emit("Sound_Jump")

	# #76: física del salto de Active object 14
	if f14_alive and f14_flag0:
		f14_vy40 += FANG_JUMP_GRAV
		@warning_ignore("integer_division")
		f14_y40 += f14_vy40 / 2
		f14_anim = 1
		f14_x += 1
		f14_b += 1

	# #77: destruir Active object 14 al llegar B > 63 y arrancar Active object 13
	if f14_alive and f14_flag0 and f14_b > FANG_JUMP_END_TICK:
		f14_alive = false
		f13_anim = 1
		f13_flag0 = true

	# #78: contador C de Active object 13
	if f13_alive and f13_flag0:
		f13_c += 1

	# #79 y #80: animación 2 y aceleración hacia la derecha con C > 30
	if f13_alive and f13_c > FANG_SHIP_ACCEL_TICK:
		f13_anim = 2
		if f13_vx40 < FANG_SHIP_MAX_VX:
			f13_vx40 += FANG_SHIP_ACCEL

	# #86: devolver el control con C > 60 (una vez)
	if f13_c > FANG_RELEASE_TICK and not fang_released:
		fang_released = true
		_unlock_scene(SCENE_FANG)

	# #81: salir por la derecha -> destruir 13/14/15 y activar Active 16
	var view_right := view_rect.position.x + view_rect.size.x
	if f13_alive and f13_c > FANG_SHIP_ACCEL_TICK and _to_px(f13_x40) > view_right + FANG_SHIP_EXIT_MARGIN:
		f13_alive = false
		f14_alive = false
		f15_alive = false
		f16_flag0 = true
		# Defecto del original: si Active 13 sale antes de C > 60, #86 ya no se cumple.
		if not fang_released:
			fang_released = true
			_unlock_scene(SCENE_FANG)

	# #82: contador de Active 16
	if f16_alive and f16_flag0:
		f16_a += 1

	# #83: explosión de Active 16 con A > 60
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

	# #85: daño por fangbomb (antes de #84 para que exista durante sus 10 ticks)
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

	# #84: destruir fangbomb con A > 10
	var keep_bombs: Array[Dictionary] = []
	for bomb in fang_bombs:
		if int(bomb["a"]) <= FANG_BOMB_LIFE:
			keep_bombs.append(bomb)
	fang_bombs = keep_bombs


# --- Escena 3: Metal Sonic (G221 #2130, #2132-#2134, #2162-#2168, #2287) -------

func _step_metal(players: Array) -> void:
	# #2287: con Knuckles (GlobalVal 1 == 2) al tocar cutscebe 5 se retira todo
	if metal_alive or metal_emeralds_alive or m11_alive:
		for raw in players:
			var p := raw as Player
			if p == null or not is_instance_valid(p):
				continue
			if KnuxRock.is_knuckles(p) and _player_overlaps(p, METAL_KNUX_RECT):
				metal_emeralds_alive = false
				m11_alive = false
				metal_alive = false
				metal_done = true
				_unlock_scene(SCENE_METAL)
				break

	# #2163-#2165: órbita de las esmeraldas y ascenso de Metal Sonic
	if metal_alive:
		metal_y40 -= metal_vy40
	var metal_y := _to_px(metal_y40)
	if metal_emeralds_alive:
		for em in metal_emeralds:
			var angle := (int(em["angle"]) + METAL_EMERALD_ANGLE_STEP) % 360
			em["angle"] = angle
			em["x"] = metal_x + _emerald_offset_x(angle)
			em["y"] = metal_y + METAL_EMERALD_OFFSET_Y + _emerald_offset_y(angle)
			if angle > 270:
				em["front"] = true
			elif angle > 90:
				em["front"] = false

	# #2130: disparador Active 11
	if m11_alive and not m11_flag0 and not metal_done:
		for raw in players:
			var p := raw as Player
			if p == null or not is_instance_valid(p) or p.dead or p.drowning:
				continue
			if _player_overlaps(p, METAL_TRIGGER_RECT):
				m11_flag0 = true
				metal_started = true
				_lock(SCENE_METAL, p)
				break

	# #2132-#2134: bloqueo y frenado
	if m11_alive and m11_flag0:
		m11_a += 1
		if m11_a < BRAKE_MAX_TICKS:
			for pid: int in _locks.keys():
				var entry: Dictionary = _locks[pid]
				var scenes: Array = entry["scenes"]
				if SCENE_METAL in scenes:
					var p: Player = entry["player"]
					if is_instance_valid(p):
						_apply_brake(p)

		# #2166 y #2168: despega con A > 80
		if m11_a > METAL_RISE_START_TICK:
			metal_vy40 += METAL_RISE_ACCEL
			if not m11_dash_sound_emitted:
				m11_dash_sound_emitted = true
				sound_requested.emit("dash")

		# #2167: destruir disparador y devolver control con A > 100
		if m11_a > METAL_RELEASE_TICK:
			m11_alive = false
			metal_done = true
			_unlock_scene(SCENE_METAL)


# --- Auxiliares ----------------------------------------------------------------

func _emerald_offset_x(angle_deg: int) -> int:
	return int(sin(deg_to_rad(float(angle_deg))) * METAL_EMERALD_RADIUS_X)


func _emerald_offset_y(angle_deg: int) -> int:
	return int(cos(deg_to_rad(float(angle_deg))) * METAL_EMERALD_RADIUS_Y)


func _to_px(scaled_value: int) -> int:
	@warning_ignore("integer_division")
	return scaled_value / SCALE


func _player_overlaps(p: Player, rect: Rect2i) -> bool:
	var pr := Rect2i(
		p.pixel_x() - PLAYER_HALF_W,
		p.pixel_y() - PLAYER_HALF_H,
		PLAYER_HALF_W * 2,
		PLAYER_HALF_H * 2,
	)
	return pr.intersects(rect)


func _apply_brake(p: Player) -> void:
	var thresh := BRAKE_THRESHOLD_PX * 256
	if p.grounded:
		if p.gsp > thresh:
			p.gsp -= BRAKE_FAST_SUB
		elif p.gsp > 0:
			p.gsp = maxi(0, p.gsp - BRAKE_SLOW_SUB)
	else:
		if p.xsp > thresh:
			p.xsp -= BRAKE_FAST_SUB
		elif p.xsp > 0:
			p.xsp = maxi(0, p.xsp - BRAKE_SLOW_SUB)


func _find_player_by_id(players: Array, pid: int) -> Player:
	if pid == -1:
		return null
	for raw in players:
		var p := raw as Player
		if p != null and is_instance_valid(p) and p.get_instance_id() == pid:
			return p
	return null


func _lock(scene_id: String, p: Player) -> void:
	if p == null or not is_instance_valid(p):
		return
	var pid := p.get_instance_id()
	if not _locks.has(pid):
		_locks[pid] = {"player": p, "scenes": []}
	var scenes: Array = _locks[pid]["scenes"]
	if not (scene_id in scenes):
		scenes.append(scene_id)
	p.control_locked = true


func _unlock_scene(scene_id: String) -> void:
	var done_ids: Array[int] = []
	for pid: int in _locks.keys():
		var entry: Dictionary = _locks[pid]
		var scenes: Array = entry["scenes"]
		scenes.erase(scene_id)
		if scenes.is_empty():
			var p: Variant = entry["player"]
			if is_instance_valid(p):
				p.control_locked = false
			done_ids.append(pid)
	for pid in done_ids:
		_locks.erase(pid)


func _unlock_all() -> void:
	for pid: int in _locks.keys():
		var entry: Dictionary = _locks[pid]
		var p: Variant = entry["player"]
		if is_instance_valid(p):
			p.control_locked = false
	_locks.clear()


func _prune_invalid_locks(players: Array) -> void:
	var remove_ids: Array[int] = []
	for pid: int in _locks.keys():
		var entry: Dictionary = _locks[pid]
		var p: Variant = entry["player"]
		if not is_instance_valid(p):
			remove_ids.append(pid)
			continue
		var in_level := false
		for raw in players:
			if raw == p:
				in_level = true
				break
		if not in_level or p.dead or p.drowning:
			p.control_locked = false
			remove_ids.append(pid)
	for pid in remove_ids:
		_locks.erase(pid)
