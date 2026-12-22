extends RefCounted
## A189: Sonic mantiene la animación de empujar contra una pared aunque gsp
## acumule subpíxeles entre dos choques.

const H := preload("res://engine/tests/helpers.gd")
const SCENE_2 := preload("res://levels/final_fall/final_fall_2.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const T_ARENA := preload("res://engine/tests/test_a159_jefe_en_nivel.gd")
const TICKS := 120


## Mapa plano (suelo en y = 160) con muros verticales a izquierda y derecha.
static func _walled_map() -> LevelCollisionMap:
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	# Muro izquierdo en cx = 4 (x = 64..79) y muro derecho en cx = 20 (x = 320..335).
	m.fill_rect(4, 0, 1, 10, full)
	m.fill_rect(20, 0, 1, 10, full)
	return m


## Comprueba durante ticks pasos que la animación sea siempre expected_anim y
## que los cuadros avancen en orden cíclico (nunca vuelvan a 0 antes de acabar).
static func _check_push_stream(step_fn: Callable, a: PlayerAnimator, expected_anim: int, ticks: int, label: String) -> Variant:
	var d := a.current_direction()
	if d == null:
		return "%s: sin datos de animación" % label
	var count := d.frame_count()
	var repeat_frame := clampi(d.repeat_frame, 0, count - 1)
	var prev_frame := a.frame
	var saw_advance := false
	for t in ticks:
		step_fn.call()
		a.tick()
		if a.anim != expected_anim:
			return "%s tick %d: anim %d, esperado %d" % [label, t, a.anim, expected_anim]
		if a.frame != prev_frame:
			var expected_next := (prev_frame + 1) if prev_frame + 1 < count else repeat_frame
			if a.frame != expected_next:
				return "%s tick %d: salto de cuadro %d -> %d (esperado %d)" % [label, t, prev_frame, a.frame, expected_next]
			saw_advance = true
			prev_frame = a.frame
	if not saw_advance:
		return "%s: la animación no avanzó ningún cuadro en %d ticks" % [label, ticks]
	return true


func _run_terrain_push(go_left: bool, shoes: bool) -> Variant:
	var map := _walled_map()
	var p := H.make_player(map, H.hold(not go_left, go_left, 300))
	p.speed_shoes = shoes
	if go_left:
		p.set_pixel_position(92, 140)
	else:
		p.set_pixel_position(308, 140)
	var a: PlayerAnimator = p.get_node("Animator")
	# Acercar a la pared y dejar que entre en empuje.
	for i in 30:
		p.step()
		a.tick()
	var expected := PlayerAnimator.ANIM_PUSH_LEFT if go_left else PlayerAnimator.ANIM_PUSH_RIGHT
	var label := "%s%s" % ["izq" if go_left else "der", " zapatillas" if shoes else ""]
	var res: Variant = _check_push_stream(func() -> void: p.step(), a, expected, TICKS, label)
	p.free()
	return res


func test_empujar_terreno_120_ticks() -> Variant:
	for go_left in [false, true]:
		for shoes in [false, true]:
			var res: Variant = _run_terrain_push(go_left, shoes)
			if typeof(res) != TYPE_BOOL or not res:
				return res
	return true


func test_empujar_objeto_solido() -> Variant:
	var map := H.flat_floor_map()
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(map)
	var m := Monitor.create(1, "Monitor_1up", 200, 144, "1up")
	lv.set_objects([], [], [], [], [m])
	var p := lv.add_player(H.hold(true, false, 300), 170, 140)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	var a: PlayerAnimator = p.get_node("Animator")
	for i in 30:
		lv.tick()
		a.tick()
	var pushing_now := p.pushing
	var res: Variant = _check_push_stream(func() -> void: lv.tick(), a, PlayerAnimator.ANIM_PUSH_RIGHT, TICKS, "monitor")
	lv.free()
	if not pushing_now:
		return "el jugador no llegó a empujar el monitor"
	return res


func test_correr_terreno_libre_no_empuja() -> Variant:
	for go_left in [false, true]:
		var p := H.make_player(H.flat_floor_map(), H.hold(not go_left, go_left, TICKS))
		if go_left:
			p.set_pixel_position(1500, 140)
		else:
			p.set_pixel_position(100, 140)
		var a: PlayerAnimator = p.get_node("Animator")
		var bad := -1
		var bad_anim := -1
		for t in TICKS:
			p.step()
			a.tick()
			if a.anim == PlayerAnimator.ANIM_PUSH_LEFT or a.anim == PlayerAnimator.ANIM_PUSH_RIGHT:
				bad = t
				bad_anim = a.anim
				break
		p.free()
		if bad != -1:
			return "terreno libre %s tick %d: anim %d" % ["izq" if go_left else "der", bad, bad_anim]
	return true


func test_salir_de_empujar() -> Variant:
	# 1) Soltar la dirección.
	var map := _walled_map()
	var inp := ReplayInput.new()
	inp.add(InputState.make(false, true), 40)
	inp.add(InputState.make(false, false), 5)
	var p := H.make_player(map, inp)
	p.set_pixel_position(308, 140)
	var a: PlayerAnimator = p.get_node("Animator")
	for i in 40:
		p.step()
		a.tick()
	var during := a.anim
	for i in 5:
		p.step()
		a.tick()
	var after_release := a.anim
	p.free()
	if during != PlayerAnimator.ANIM_PUSH_RIGHT or after_release == PlayerAnimator.ANIM_PUSH_RIGHT:
		return "soltar dirección: durante=%d después=%d" % [during, after_release]

	# 2) Girar.
	inp = ReplayInput.new()
	inp.add(InputState.make(false, true), 40)
	inp.add(InputState.make(true, false), 2)
	p = H.make_player(map, inp)
	p.set_pixel_position(308, 140)
	a = p.get_node("Animator")
	for i in 40:
		p.step()
		a.tick()
	for i in 2:
		p.step()
		a.tick()
	var after_turn := a.anim
	p.free()
	if after_turn == PlayerAnimator.ANIM_PUSH_RIGHT or after_turn == PlayerAnimator.ANIM_PUSH_LEFT:
		return "girar: anim=%d" % after_turn

	# 3) Saltar.
	inp = ReplayInput.new()
	inp.add(InputState.make(false, true), 40)
	inp.add(InputState.make(false, false, false, false, true, true), 2)
	p = H.make_player(map, inp)
	p.set_pixel_position(308, 140)
	a = p.get_node("Animator")
	for i in 40:
		p.step()
		a.tick()
	for i in 2:
		p.step()
		a.tick()
	var after_jump := a.anim
	var grounded_after_jump := p.grounded
	p.free()
	if grounded_after_jump or (after_jump != PlayerAnimator.ANIM_ROLL and after_jump != PlayerAnimator.ANIM_WALL):
		return "saltar: grounded=%s anim=%d" % [str(grounded_after_jump), after_jump]

	# 4) La pared deja de estar.
	map = _walled_map()
	p = H.make_player(map, H.hold(true, false, 60))
	p.set_pixel_position(308, 140)
	a = p.get_node("Animator")
	for i in 40:
		p.step()
		a.tick()
	map.fill_rect(20, 0, 1, 10, LevelCollisionMap.EMPTY)
	for i in 20:
		p.step()
		a.tick()
	var after_gone := a.anim
	p.free()
	if after_gone == PlayerAnimator.ANIM_PUSH_RIGHT:
		return "sin pared: siguió en anim de empuje"
	return true


func test_final_fall_2_muro_1750_884() -> Variant:
	var inp := ReplayInput.new()
	inp.add(InputState.make(true, false), 300)
	var sc: Node = SCENE_2.instantiate()
	sc.setup(Vector2i(427, 240), true, inp)
	var lv: Level = sc.level
	var p: Player = sc.player
	var a: PlayerAnimator = p.get_node("Animator")
	var floor_y := 884
	while Signpost.solid_at(lv.collision_map, 1750, floor_y):
		floor_y -= 1
	T_ARENA._stand(p, 1750, floor_y + 1)
	lv.camera.reset_to_target()
	for i in 60:
		lv.tick()
		a.tick()
	var px_before := p.pixel_x()
	var res: Variant = _check_push_stream(func() -> void: lv.tick(), a, PlayerAnimator.ANIM_PUSH_LEFT, TICKS, "FF2 1750,884")
	var px_after := p.pixel_x()
	var msg := ""
	if typeof(res) != TYPE_BOOL or not res:
		msg = str(res)
	elif absi(px_after - px_before) > 1:
		msg = "el jugador se movió del muro: %d -> %d" % [px_before, px_after]
	sc.free()
	if msg != "":
		return msg
	return true
