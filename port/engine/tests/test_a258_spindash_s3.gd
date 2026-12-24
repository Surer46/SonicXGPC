extends RefCounted
## A258: Spin Dash como en Sonic 3 (SonicKnux_Roll).
## Con abajo pulsado, sin izquierda ni derecha, en el suelo y sin rodar:
## - |gsp| >= 256 ($100): empieza a rodar.
## - |gsp| < 256: se agacha aunque siga moviéndose; la cámara no baja la mirada
##   si gsp != 0; la fricción sigue frenándolo; salto inicia el Spin Dash.
## - Al soltar abajo deja de estar agachado.

const H := preload("res://engine/tests/helpers.gd")


func _fail(p: Player, msg: String) -> String:
	p.free()
	return msg


static func _down(frames: int) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(false, false, false, true), frames)


func test_agacha_en_movimiento_y_no_rueda_con_gsp_200() -> Variant:
	var p := H.make_player(H.flat_floor_map(), _down(2).add(InputState.new(), 1))
	p.gsp = 200
	p.step()
	var r1 := [p.ducking, p.rolling, p.gsp, p.camera_bias_offset, p.look_delay_counter]
	if r1 != [true, false, 188, 0, 0]:
		return _fail(p, "tick 1: %s, esperado [true, false, 188, 0, 0]" % str(r1))
	p.step()
	var r2 := [p.ducking, p.rolling, p.gsp]
	if r2 != [true, false, 176]:
		return _fail(p, "tick 2: %s, esperado [true, false, 176]" % str(r2))
	# Al soltar abajo deja de estar agachado.
	p.step()
	var r3 := [p.ducking, p.rolling, p.gsp]
	p.free()
	if r3 != [false, false, 164]:
		return "tick 3 (soltar abajo): %s, esperado [false, false, 164]" % str(r3)
	return true


func test_rueda_desde_256_y_agacha_en_255() -> Variant:
	# En ground_step la fricción (12) corre antes de PlayerRoll.roll:
	# gsp 268 -> 256 (rueda), gsp 267 -> 255 (se agacha).
	var p_roll := H.make_player(H.flat_floor_map(), _down(1))
	p_roll.gsp = 268
	p_roll.step()
	var r_roll := [p_roll.rolling, p_roll.ducking, p_roll.gsp]
	p_roll.free()
	if r_roll != [true, false, 256]:
		return "gsp 268 (256 tras fricción): %s, esperado [true, false, 256]" % str(r_roll)

	var p_duck := H.make_player(H.flat_floor_map(), _down(1))
	p_duck.gsp = 267
	p_duck.step()
	var r_duck := [p_duck.rolling, p_duck.ducking, p_duck.gsp]
	p_duck.free()
	if r_duck != [false, true, 255]:
		return "gsp 267 (255 tras fricción): %s, esperado [false, true, 255]" % str(r_duck)

	# Llamada directa a PlayerRoll.roll con gsp exacto 256 (ambos signos).
	for g in [256, -256]:
		var p := H.make_player(H.flat_floor_map(), _down(1))
		p.gsp = g
		PlayerRoll.roll(p, InputState.make(false, false, false, true))
		var r := [p.rolling, p.ducking]
		p.free()
		if r != [true, false]:
			return "PlayerRoll.roll gsp=%d: %s, esperado [true, false]" % [g, str(r)]
	return true


func test_spindash_desde_agachado_en_movimiento_ambas_direcciones() -> Variant:
	for facing_left in [false, true]:
		var gsp0 := -200 if facing_left else 200
		var src := ReplayInput.new()
		src.add(InputState.make(false, false, false, true), 1)
		src.add(InputState.make(false, false, false, true, true, true), 1)
		src.add(InputState.make(false, false, false, true), 1)
		src.add(InputState.make(false, false, false, true, true, true), 1)
		src.add(InputState.new(), 1)
		var p := H.make_player(H.flat_floor_map(), src)
		p.facing_left = facing_left
		p.gsp = gsp0
		p.step()
		if not p.ducking or p.rolling:
			return _fail(p, "facing_left=%s tick 1: ducking=%s rolling=%s" % [str(facing_left), str(p.ducking), str(p.rolling)])
		var x_before_charge := p.x_sub
		p.step()
		if not p.spindash or p.ducking or p.x_sub != x_before_charge:
			return _fail(p, "facing_left=%s tick 2: spindash=%s ducking=%s x=%d (antes %d)" % [str(facing_left), str(p.spindash), str(p.ducking), p.x_sub, x_before_charge])
		p.step()
		p.step()
		if not p.spindash or p.spindash_counter != 512 or p.x_sub != x_before_charge:
			return _fail(p, "facing_left=%s tick 4: spindash=%s counter=%d x=%d (antes %d)" % [str(facing_left), str(p.spindash), p.spindash_counter, p.x_sub, x_before_charge])
		# Soltar abajo: 0x800 + 0x80 * (512 >> 8) = 2304 hacia donde mira.
		p.step()
		var want_gsp := -2304 if facing_left else 2304
		var r := [p.spindash, p.rolling, p.gsp, p.x_sub == x_before_charge]
		p.free()
		if r != [false, true, want_gsp, true]:
			return "facing_left=%s soltar: %s, esperado [false, true, %d, true]" % [str(facing_left), str(r), want_gsp]
	return true


func test_no_se_agacha_con_izquierda_o_derecha() -> Variant:
	for dir in [[true, false], [false, true]]:
		var src := ReplayInput.new().add(InputState.make(dir[0], dir[1], false, true), 1)
		var p := H.make_player(H.flat_floor_map(), src)
		p.gsp = 200
		p.step()
		var r := [p.ducking, p.rolling]
		p.free()
		if r != [false, false]:
			return "dir=%s: %s, esperado [false, false]" % [str(dir), str(r)]
	return true
