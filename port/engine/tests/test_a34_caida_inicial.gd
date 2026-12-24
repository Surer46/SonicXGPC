extends RefCounted
## Pruebas del bloque A34: animación de la caída inicial de Final Fall 1.
##
## Comprueba:
## a) Al empezar Final Fall 1, durante toda la caída inicial el animador muestra
##    la animación 8 (ANIM_HURT) con la velocidad de animations.json (9).
## b) Al aterrizar vuelve a la animación de suelo (espera / caminar).
## c) El resto de estados no cambia: caminar en el suelo, saltar, bajar de un
##    borde sin salto y el aire tras un resorte (anim 14/20).
## d) El hash del replay de ejemplo (tests/replays/ff1-ejemplo.sxr) no cambia.

const H := preload("res://engine/tests/helpers.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SESSION := preload("res://engine/replay/replay_session.tscn")
const SCREEN := Vector2i(320, 224)


# a) Al empezar Final Fall 1, durante la caída, el animador muestra anim 8 con
# la velocidad de animations.json.
func test_a_caida_inicial_usa_animacion_8() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	if not sc.setup(SCREEN, false, ReplayInput.new()):
		sc.free()
		return "no se pudo armar final_fall_1"
	var p: Player = sc.player
	var a := p.get_node("Animator") as PlayerAnimator
	var fall_ticks := 0
	var wrong := []
	var bad_pace := false
	var speed_json := -1
	var speed_used := -1
	for f in range(1, 260):
		sc.level.tick()
		a.tick()
		if not p.grounded:
			fall_ticks += 1
			if a.anim != PlayerAnimator.ANIM_HURT:
				wrong.append([f, a.anim])
			if a.frame_hold != 0:
				bad_pace = true
			if speed_json < 0 and a.current_direction() != null:
				speed_json = a.current_direction().speed
				speed_used = PlayerAnimator.anim_speed(p, a.anim, speed_json)
		elif fall_ticks > 0:
			break
	sc.free()
	if fall_ticks < 100:
		return "muy pocos ticks de caída: %d" % fall_ticks
	if not wrong.is_empty():
		return "animación distinta de 8 durante la caída (primeros): %s" % str(wrong.slice(0, 5))
	if bad_pace:
		return "la caída inicial no debe usar ritmo de ticks (frame_hold != 0)"
	if speed_json != 9 or speed_used != 9:
		return "velocidad esperada 9 (animations.json), obtenido json=%d usada=%d" % [speed_json, speed_used]
	return true


# b) Al aterrizar vuelve a la animación de suelo (espera y luego caminar).
func test_b_al_aterrizar_vuelve_a_suelo() -> Variant:
	var inp := ReplayInput.new()
	inp.add(InputState.new(), 225)
	inp.add(InputState.make(false, true), 20)
	var sc: Node2D = SCENE.instantiate()
	if not sc.setup(SCREEN, false, inp):
		sc.free()
		return "no se pudo armar final_fall_1"
	var p: Player = sc.player
	var a := p.get_node("Animator") as PlayerAnimator
	var fell := false
	var land_tick := -1
	var land_anim := -1
	for f in range(1, 246):
		sc.level.tick()
		a.tick()
		if not p.grounded:
			fell = true
		elif fell and land_tick < 0:
			land_tick = f
			land_anim = a.anim
	var walk_anim := a.anim
	var grounded_end := p.grounded
	sc.free()
	if land_tick < 0:
		return "no aterrizó en 245 ticks"
	if land_anim != PlayerAnimator.ANIM_IDLE:
		return "al aterrizar (tick %d): anim %d, esperado %d" % [land_tick, land_anim, PlayerAnimator.ANIM_IDLE]
	if not grounded_end or walk_anim != PlayerAnimator.ANIM_WALK:
		return "al caminar tras aterrizar: grounded=%s anim=%d, esperado true y %d" % [str(grounded_end), walk_anim, PlayerAnimator.ANIM_WALK]
	return true


# c) El resto de estados no cambia: caminar en el suelo, saltar, bajar de un
# borde sin salto y el aire tras un resorte (anim 14/20).
func test_c_otros_estados_no_cambian() -> Variant:
	var map := H.flat_floor_map()
	var p := H.make_player(map, ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator

	# Caminar en el suelo.
	p.grounded = true
	p.gsp = 3 * 256
	a.tick()
	var walk := a.anim

	# Saltar (bola).
	p.grounded = false
	p.jumping = true
	a.tick()
	var jump := a.anim

	# Caída sin salto ni bloqueo inicial (bajar de un borde): sigue en caminar.
	p.jumping = false
	p.rolling = false
	p.gsp = 2 * 256
	a.tick()
	var ledge_fall := a.anim

	# Resorte: subiendo (14) y cayendo (20).
	p.spring_launched = true
	p.ysp = -0xA00
	a.tick()
	var spring_up := a.anim
	p.ysp = 0x200
	a.tick()
	var spring_fall := a.anim

	p.free()
	var got := [walk, jump, ledge_fall, spring_up, spring_fall]
	var want := [
		PlayerAnimator.ANIM_WALK,
		PlayerAnimator.ANIM_ROLL,
		PlayerAnimator.ANIM_WALK,
		PlayerAnimator.ANIM_SPRING_UP,
		PlayerAnimator.ANIM_SPRING_FALL,
	]
	if got != want:
		return "estados: %s, esperado %s" % [str(got), str(want)]
	return true


# d) El hash del replay de ejemplo no cambia.
func test_d_hash_replay_ejemplo_no_cambia() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		return why
	var a := s.player.get_node("Animator") as PlayerAnimator
	var saw_fall_anim := false
	for i in s.file.frames.size():
		s.level.tick()
		a.tick()
		if not s.player.grounded and s.level.triggers.is_player_intro_locked(s.player):
			saw_fall_anim = saw_fall_anim or a.anim == PlayerAnimator.ANIM_HURT
	var got := [s.result, s.player.pixel_x(), s.player.pixel_y(), saw_fall_anim]
	s.free()
	if got != ["REPLAY OK", 1186, 2032, true]:
		return "replay: %s" % str(got)
	return true
