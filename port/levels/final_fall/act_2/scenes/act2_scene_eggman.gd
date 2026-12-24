class_name FinalFallAct2SceneEggman
extends FinalFallAct2SceneCommon
## Escena 1 de Final Fall Acto 2 (frame 10, A158/A230): persecución de Eggman
## (G221 #2131, #2135-#2161). La nave entra desde fuera de la vista (A188) y la
## mirada del jugador se sustituye por «arriba» (#2138).

const SCENE_ID := "eggman"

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


## Reinicia la escena al estado inicial del frame (#71).
func reset() -> void:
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


func step(players: Array, view_rect: Rect2i, locks: FinalFallAct2SceneCommon.Locks) -> void:
	_step_trigger(players, locks)
	if egg_flag0:
		_step_chase(players, locks)
	_step_projectiles(view_rect)


## #2131: disparador cutscebe.
func _step_trigger(players: Array, locks: FinalFallAct2SceneCommon.Locks) -> void:
	if egg_flag0 or egg_done:
		return
	for raw in players:
		var p := raw as Player
		if p == null or not is_instance_valid(p) or p.dead or p.drowning:
			continue
		if _player_overlaps(p, EGG_TRIGGER_RECT):
			egg_flag0 = true
			egg_done = true
			egg_actor_id = p.get_instance_id()
			locks.lock(SCENE_ID, p)
			break


## #2135-#2161: persecución, frenado y salida de la nave.
func _step_chase(players: Array, locks: FinalFallAct2SceneCommon.Locks) -> void:
	var actor := _find_player_by_id(players, egg_actor_id)
	if actor != null and (actor.dead or actor.drowning):
		locks.unlock_scene(SCENE_ID)
		egg_actor_id = -1
		actor = null

	# #2135, #2136, #2159: frenado y bloqueo antes de tick 300
	if egg_a < BRAKE_MAX_TICKS and actor != null:
		_apply_brake(actor)
		locks.lock(SCENE_ID, actor)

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
		locks.unlock_scene(SCENE_ID)
		music_requested.emit("play", EGG_MUSIC_TRANSITION, EGG_MUSIC_VOLUME)

	# #2150-#2158: sacudidas y explosiones de 450 a 675
	for i in EGG_BOOM_TICKS.size():
		var t := EGG_BOOM_TICKS[i]
		if not egg_booms_fired[i] and egg_a > t:
			egg_booms_fired[i] = true
			shake_requested.emit(EGG_SHAKE_AMOUNT)
			var sample := "39lo" if t == EGG_BOOM_LONG_TICK else "39short"
			sound_requested.emit(sample)


## #2147-#2149: movimiento, tope y descarte de Active 8.
func _step_projectiles(view_rect: Rect2i) -> void:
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


## Estado completo de la escena en este tick (A230).
func snapshot() -> Array:
	return [
		egg_flag0, egg_done, egg_a, egg_x, egg_y40, egg_vy40, egg_visible, egg_front,
		egg_shots_fired.duplicate(), egg_booms_fired.duplicate(),
		egg_transition_started, egg_main_music_requested, egg_bg_removed,
		str(egg_projectiles),
	]


## Piezas visibles de esta escena, en el orden en que las dibuja la vista.
func pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if egg_visible:
		out.append({
			"object": "eggman chase big",
			"x": egg_x,
			"y": _to_px(egg_y40),
			"anim": 0,
			"direction": 0,
			"front": egg_front,
		})
	for proj in egg_projectiles:
		out.append({
			"object": "Active 8",
			"x": int(proj["x"]),
			"y": _to_px(int(proj["y40"])),
			"anim": 0,
			"direction": 0,
			"front": false,
		})
	return out


## Las escenas cuyo disparador quedó atrás de un punto de control no se repiten.
func mark_passed_checkpoint(checkpoint_x: int) -> void:
	if checkpoint_x > EGG_TRIGGER_RECT.end.x:
		egg_done = true
		egg_bg_removed = true


## true mientras el acto conserva la música de entrada: la escena de Eggman aún
## no terminó (#2160) ni quedó atrás de un punto de control.
func is_intro_music_pending() -> bool:
	return not egg_transition_started and not is_intro_skipped()


## true si la escena de Eggman se consumió sin reproducirse (punto de control).
func is_intro_skipped() -> bool:
	return egg_done and not egg_flag0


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


## Jugador con la mirada sustituida (null si ninguno).
func looking_up_player(players: Array) -> Player:
	return _find_player_by_id(players, looking_up_player_id())


## Avisa que terminó una pista musical (para #2161: tras "Music transition").
func notify_music_finished(sample_name: String) -> void:
	if sample_name == EGG_MUSIC_TRANSITION and egg_transition_started and not egg_main_music_requested:
		egg_main_music_requested = true
		music_requested.emit("play", EGG_MUSIC_MAIN, EGG_MUSIC_VOLUME)
