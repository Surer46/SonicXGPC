extends RefCounted
## A346: al resbalar cuesta abajo, Sonic mira hacia donde pulsa el jugador.
## SOLO DIBUJO: facing_left y la física no cambian.


static func _resbalando(gsp: int, facing_left: bool) -> Player:
	var p := Player.new()
	p.grounded = true
	p.move_lock = 10
	p.gsp = gsp
	p.facing_left = facing_left
	return p


func test_a_resbala_izquierda_pulsando_izquierda() -> Variant:
	var p := _resbalando(-512, false)
	p.last_input.left = true
	var got := PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_WALK)
	p.free()
	if got != PlayerAnimator.DIR_LEFT:
		return "resbalando a la izquierda con izquierda: %d, esperado %d" % [got, PlayerAnimator.DIR_LEFT]
	return true


func test_b_resbala_derecha_pulsando_derecha() -> Variant:
	var p := _resbalando(512, true)
	p.last_input.right = true
	var got := PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_WALK)
	p.free()
	if got != PlayerAnimator.DIR_RIGHT:
		return "resbalando a la derecha con derecha: %d, esperado %d" % [got, PlayerAnimator.DIR_RIGHT]
	return true


func test_c_sin_pulsar_mantiene_facing() -> Variant:
	var p := _resbalando(-512, true)
	var got := PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_WALK)
	p.free()
	if got != PlayerAnimator.DIR_LEFT:
		return "resbalando sin pulsar: %d, esperado %d (facing_left)" % [got, PlayerAnimator.DIR_LEFT]
	return true


func test_d_move_lock_cero_mantiene_facing() -> Variant:
	var p := _resbalando(-512, false)
	p.move_lock = 0
	p.last_input.left = true
	var got := PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_WALK)
	p.free()
	if got != PlayerAnimator.DIR_RIGHT:
		return "move_lock 0: %d, esperado %d (facing_right)" % [got, PlayerAnimator.DIR_RIGHT]
	return true


func test_e_skid_sin_cambios() -> Variant:
	var p := _resbalando(-512, false)
	p.last_input.left = true
	var got := PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_SKID)
	p.free()
	if got != PlayerAnimator.DIR_RIGHT:
		return "ANIM_SKID con gsp negativo: %d, esperado %d" % [got, PlayerAnimator.DIR_RIGHT]
	return true
