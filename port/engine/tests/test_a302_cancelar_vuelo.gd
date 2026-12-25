extends RefCounted
## A302: el botón de cambio cancela el vuelo de Tails (simulación, entrada,
## botón táctil, CONTROLS y ajustes guardados).

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")


static func _flying(underwater := false, moves: CharacterMoves = TailsMoves.new()) -> Player:
	var map := LevelCollisionMap.create(200, 200)
	var p := H.make_player(map, ReplayInput.new())
	p.character = moves
	p.set_roll_radii()
	p.rolling = true
	p.jumping = true
	p.grounded = false
	p.underwater = underwater
	p.set_pixel_position(1000, 1000)
	p.camera_top = 0
	p.character.air_action(p, InputState.make(false, false, false, false, true, true))
	return p


static func _step(p: Player, swap := false, jump := false) -> void:
	PlayerAir.air_step(p, InputState.make(false, false, false, false, jump, jump, swap))


static func _flight(p: Player) -> TailsFlight:
	return (p.character as TailsMoves).flight


## Subiendo, cayendo, cansado y bajo el agua: bola, ysp 0 más la gravedad del
## tick, xsp intacta, y ningún vuelo más hasta aterrizar.
func test_a_cancelar() -> Variant:
	var cases := [["subiendo", -200, false, false], ["cayendo", 400, false, false],
			["cansado", 100, true, false], ["bajo el agua", -100, false, true]]
	for c: Array in cases:
		var p := _flying(c[3])
		var stopped: Array = []
		p.sound_stopped.connect(func(s: String) -> void: stopped.append(s))
		if c[2]:
			_flight(p).ticks_left = 0
		p.frame_count = C.TAILS_FLY_SFX_INTERVAL - C.TAILS_FLY_SFX_PHASE
		_step(p)
		p.ysp = c[1]
		p.xsp = 300
		var y0 := p.y_sub
		var feet := p.pixel_y() + p.height_radius
		_step(p, true)
		var gravity := C.UW_GRAVITY if c[3] else C.GRAVITY
		var got := [_flight(p).active, p.rolling, p.jumping, p.rolljumping, p.width_radius,
				p.height_radius, p.ysp, p.xsp, p.pixel_y() + p.height_radius, p.y_sub - y0]
		var want := [false, true, true, false, C.TAILS_ROLL_WIDTH_RADIUS,
				C.TAILS_ROLL_HEIGHT_RADIUS, gravity, 300, feet,
				(C.TAILS_HEIGHT_RADIUS - C.TAILS_ROLL_HEIGHT_RADIUS) << C.SUBPIXEL_SHIFT]
		if got != want:
			p.free()
			return "%s: %s, esperado %s" % [c[0], str(got), str(want)]
		if not c[3] and stopped.is_empty():
			p.free()
			return "%s: no se cortó el sonido de vuelo" % c[0]
		_step(p, false, true)
		if _flight(p).active:
			p.free()
			return "%s: volvió a volar en el aire" % c[0]
		p.character.land(p)
		p.jumping = true
		p.ysp = 0
		p.character.air_action(p, InputState.new())
		var again := _flight(p).active
		p.free()
		if not again:
			return "%s: tras aterrizar no vuela" % c[0]
	return true


## Pegado a techo y a pared: la bola no queda dentro del terreno ni se mueve.
func test_b_techo_y_pared() -> Variant:
	var p := _flying()
	var top := p.pixel_y() - p.height_radius
	var right := p.pixel_x() + p.width_radius + 1
	var tile := C.TILE_SIZE
	var solid := p.collision_map.add_tile(TileCollision.make_full())
	for tx in range(40, 90):
		for ty in range(40, 90):
			if ty * tile + tile - 1 < top or tx * tile >= right:
				p.collision_map.fill_rect(tx, ty, 1, 1, solid)
	var x0 := p.pixel_x()
	p.ysp = -100
	_step(p, true)
	var got := [p.pixel_x(), p.pixel_y() - p.height_radius >= top,
			p.pixel_x() + p.width_radius < right, p.ysp]
	p.free()
	var want := [x0, true, true, C.GRAVITY]
	return true if got == want else "%s, esperado %s" % [str(got), str(want)]


## Sonic: el botón no cambia nada. Tails sin volar, tampoco.
func test_c_sin_efecto() -> Variant:
	for moves: CharacterMoves in [SonicMoves.new(), TailsMoves.new()]:
		var states: Array = []
		for swap: bool in [false, true]:
			var p := _flying(false, moves)
			if moves is TailsMoves:
				_flight(p).stop()
			p.ysp = -300
			p.xsp = 200
			_step(p, swap)
			states.append([p.x_sub, p.y_sub, p.xsp, p.ysp, p.rolling, p.jumping,
					moves.swap_use()])
			p.free()
		if states[0] != states[1]:
			return "%s cambió: %s" % [moves.id, str(states)]
	return true


## La bola tras cancelar ataca como la del salto.
func test_d_golpea() -> Variant:
	var p := _flying()
	p.rolling = false
	_step(p, true)
	var attacks := [Badnik.player_attacks(p), BossCombat.is_attacking(p)]
	p.free()
	return true if attacks == [true, true] else "la bola tras cancelar no ataca: %s" % str(attacks)


func test_e_entrada() -> Variant:
	var input := HumanInput.new()
	Input.action_press(&"character_swap")
	var first := input.poll()
	var second := input.poll()
	Input.action_release(&"character_swap")
	input.poll()
	Input.action_press(&"character_swap")
	var third := input.poll()
	Input.action_release(&"character_swap")
	var got := [first.swap_pressed, second.swap_pressed, third.swap_pressed,
			first.duplicate_state().swap_pressed, ReplayFile.state_of(63).swap_pressed]
	var want := [true, false, true, true, false]
	return true if got == want else "%s, esperado %s" % [str(got), str(want)]


## El botón del nivel solo sale con un uso; al quitarlo suelta la acción. En el
## editor sale siempre con su icono de siempre.
func test_f_boton_tactil() -> Variant:
	var tc := TouchControls.new()
	tc.setup(Vector2i(427, 240), UserSettings.new())
	var hidden := tc.is_button_visible("cambio")
	tc.set_swap_use(CharacterMoves.SwapUse.FLIGHT_CANCEL)
	var shown := tc.is_button_visible("cambio")
	var icon := tc.button_sprite("cambio").texture.resource_path.get_file()
	var wanted := "cambio_bola_tails.png" if ResourceLoader.exists(
			TouchLayout.TEXTURE_DIR + "cambio_bola_tails.png") else "cambio.png"
	tc.visible = true
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.pressed = true
	touch.position = Vector2(tc.piece_rect("cambio").get_center())
	tc.handle_input(touch)
	var held := Input.is_action_pressed(&"character_swap")
	tc.set_swap_use(CharacterMoves.SwapUse.NONE)
	var released := not Input.is_action_pressed(&"character_swap")
	var gone := not tc.is_button_visible("cambio")
	tc.preview_mode = true
	var editor := [tc.is_button_visible("cambio"),
			tc.button_sprite("cambio").texture.resource_path.get_file()]
	tc.release_all()
	tc.free()
	var got := [hidden, shown, icon, held, released, gone, editor]
	var want := [false, true, wanted, true, true, true, [true, "cambio.png"]]
	return true if got == want else "%s, esperado %s" % [str(got), str(want)]


func test_g_controls() -> Variant:
	var ids := func(characters: Array) -> Array:
		return OptionRows.control_slots(characters).map(
				func(s: Dictionary) -> String: return s["id"])
	var only_sonic: Array = [CharacterCatalog.CHARACTERS[0]]
	if ids.call(only_sonic).has("swap") or not ids.call(CharacterCatalog.CHARACTERS).has("swap"):
		return "fila SWITCH: solo Sonic %s, con Tails %s" % [
				str(ids.call(only_sonic)), str(ids.call(CharacterCatalog.CHARACTERS))]
	var s := UserSettings.new()
	var got := [s.key_bindings["swap"], s.joy_bindings["swap"]]
	s.rebind_key("swap", KEY_C)
	s.rebind_joy("swap", JOY_BUTTON_Y)
	got.append_array([s.key_bindings["swap"], s.joy_bindings["swap"]])
	var want := [KEY_X, JOY_BUTTON_B, KEY_C, JOY_BUTTON_Y]
	return true if got == want else "%s, esperado %s" % [str(got), str(want)]


## Un guardado sin SWITCH con X y B ya reasignados al salto conserva lo suyo.
func test_h_guardado_anterior() -> Variant:
	var path := "user://test_a302.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value(UserSettings.SECTION_CONTROLS, "key_jump", KEY_X)
	cfg.set_value(UserSettings.SECTION_CONTROLS, "joy_jump", JOY_BUTTON_B)
	cfg.save(path)
	var s := UserSettings.new()
	s.load_from(path)
	DirAccess.remove_absolute(path)
	var keys: Array = s.key_bindings.values()
	var joys: Array = s.joy_bindings.values()
	var got := [s.key_bindings["jump"], s.joy_bindings["jump"],
			keys.count(s.key_bindings["swap"]), joys.count(s.joy_bindings["swap"])]
	var want := [KEY_X, JOY_BUTTON_B, 1, 1]
	return true if got == want else "%s, esperado %s" % [str(got), str(want)]
