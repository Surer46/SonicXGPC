extends RefCounted
## A300: animaciones de Tails y sus colas. Los índices esperados salen de los
## eventos G105 del frame 9 (#859-#914); las poses con colas aparte, de mirar
## las imágenes (bola y spindash).

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const NO := -1

## Estado -> [animación del cuerpo (385), animación de las colas (325)].
const TABLE := {
	PlayerAnimator.ANIM_IDLE: [0, NO],
	PlayerAnimator.ANIM_WALK: [1, NO],
	PlayerAnimator.ANIM_RUN: [2, NO],
	PlayerAnimator.ANIM_RUN_FAST: [2, NO],
	PlayerAnimator.ANIM_DEATH: [4, NO],
	PlayerAnimator.ANIM_DROWN: [4, NO],
	PlayerAnimator.ANIM_ROLL: [7, 7],
	PlayerAnimator.ANIM_HURT: [8, NO],
	PlayerAnimator.ANIM_DUCK: [10, NO],
	PlayerAnimator.ANIM_LOOK_UP: [11, NO],
	PlayerAnimator.ANIM_SPINDASH: [13, 13],
	PlayerAnimator.ANIM_SPRING_UP: [14, NO],
	PlayerAnimator.ANIM_HANG: [15, NO],
	PlayerAnimator.ANIM_SKID: [16, NO],
	PlayerAnimator.ANIM_FLY: [19, NO],
	PlayerAnimator.ANIM_FLY_TIRED: [20, NO],
	PlayerAnimator.ANIM_SWIM: [22, NO],
	PlayerAnimator.ANIM_SWIM_TIRED: [23, NO],
	PlayerAnimator.ANIM_SPRING_FALL: [24, NO],
	PlayerAnimator.ANIM_VICTORY: [25, NO],
	PlayerAnimator.ANIM_PUSH_RIGHT: [26, NO],
	PlayerAnimator.ANIM_PUSH_LEFT: [27, NO],
	PlayerAnimator.ANIM_BALANCE_RIGHT: [28, NO],
	PlayerAnimator.ANIM_BALANCE_LEFT: [29, NO],
}


func test_tabla_y_datos() -> Variant:
	var skin := PlayerArt.skin_for(C.CHARACTER_TAILS)
	var body := PlayerAnimationData.for_object(skin.body_handle)
	var tails := PlayerAnimationData.for_object(skin.tail_handle)
	var sonic := PlayerArt.skin_for(C.CHARACTER_SONIC)
	var sonic_data := PlayerAnimationData.for_object(sonic.body_handle)
	var bad := []
	for state: int in TABLE:
		var got := [skin.body_anim(state), skin.tail_anim(state)]
		if got != TABLE[state]:
			bad.append("estado %d: %s" % [state, got])
		if not body.has_animation(got[0]) or (got[1] != NO and not tails.has_animation(got[1])):
			bad.append("estado %d: faltan datos %s" % [state, got])
		# Sonic no vuela: sus estados son sus índices y no tiene colas.
		if state < PlayerAnimator.ANIM_FLY and (sonic.body_anim(state) != state
				or not sonic_data.has_animation(state) or sonic.tail_anim(state) != NO):
			bad.append("Sonic, estado %d" % state)
	return true if bad.is_empty() else "; ".join(bad)


static func _tails() -> Player:
	var p := H.make_player(H.flat_floor_map(), null)
	p.character = CharacterFactory.create(C.CHARACTER_TAILS)
	p.grounded = true
	return p


## "" si tras un tick se dibujan el estado, la dirección y las imágenes dadas.
static func _drawn(p: Player, state: int, direction: int, tail_direction := NO) -> String:
	var a := p.get_node("Animator") as PlayerAnimator
	a.tick()
	if a.anim != state:
		return "estado %d, esperado %d" % [a.anim, state]
	var want: Array = TABLE[state]
	var d := PlayerAnimationData.for_object(385).get_direction(want[0], direction)
	if d == null or a.sprite.texture != d.textures[a.frame]:
		return "estado %d: cuerpo equivocado (dir %d)" % [state, direction]
	if want[1] == NO:
		return "" if a.tail == null or not a.tail.visible else "estado %d: colas dobles" % state
	if a.tail == null or not a.tail.visible:
		return "estado %d: sin colas" % state
	var t := PlayerAnimationData.for_object(325).get_direction(want[1], tail_direction)
	if a.tail.texture != t.textures[a.tail.image] or a.tail.offset != Vector2(-t.hotspots[a.tail.image]):
		return "estado %d: colas equivocadas (dir %d)" % [state, tail_direction]
	if a.tail.position != a.sprite.position or a.tail.get_index() >= a.sprite.get_index():
		return "estado %d: colas fuera de sitio o delante" % state
	return ""


func test_estados_a_los_dos_lados() -> Variant:
	var bad := []
	for left in [false, true]:
		var side := 16 if left else 0
		var sign := -1 if left else 1
		var cases := [
			[{}, PlayerAnimator.ANIM_IDLE, side, NO],
			[{"gsp": 512 * sign}, PlayerAnimator.ANIM_WALK, side, NO],
			[{"gsp": 1536 * sign}, PlayerAnimator.ANIM_RUN, side, NO],
			[{"gsp": 2304 * sign}, PlayerAnimator.ANIM_RUN_FAST, side, NO],
			[{"gsp": 1024 * sign, "rolling": true}, PlayerAnimator.ANIM_ROLL, side, side],
			[{"rolling": true}, PlayerAnimator.ANIM_ROLL, side, side],
			[{"spindash": true}, PlayerAnimator.ANIM_SPINDASH, side, side],
			[{"ducking": true}, PlayerAnimator.ANIM_DUCK, side, NO],
			[{"balance": sign}, PlayerAnimator.ANIM_BALANCE_LEFT if left else PlayerAnimator.ANIM_BALANCE_RIGHT, side, NO],
			[{"victory_pose": true}, PlayerAnimator.ANIM_VICTORY, side, NO],
			[{"grounded": false, "jumping": true, "xsp": 512 * sign}, PlayerAnimator.ANIM_ROLL, side, 0],
			[{"grounded": false, "spring_launched": true, "ysp": -512}, PlayerAnimator.ANIM_SPRING_UP, side, NO],
			[{"grounded": false, "spring_launched": true, "ysp": 512}, PlayerAnimator.ANIM_SPRING_FALL, side, NO],
			[{"hurt": true}, PlayerAnimator.ANIM_HURT, side, NO],
			[{"dead": true}, PlayerAnimator.ANIM_DEATH, 0, NO],
			[{"drowning": true}, PlayerAnimator.ANIM_DROWN, 0, NO],
		]
		for case: Array in cases:
			var p := _tails()
			p.facing_left = left
			for key: String in case[0]:
				p.set(key, case[0][key])
			var err := _drawn(p, case[1], case[2], case[3])
			if err != "":
				bad.append("%s izq=%s: %s" % [case[0], left, err])
			p.free()
	return true if bad.is_empty() else "; ".join(bad)


func test_vuelo_y_nado() -> Variant:
	var bad := []
	var cases := [
		[false, 100, PlayerAnimator.ANIM_FLY],
		[false, 0, PlayerAnimator.ANIM_FLY_TIRED],
		[true, 100, PlayerAnimator.ANIM_SWIM],
		[true, 0, PlayerAnimator.ANIM_SWIM_TIRED],
	]
	for case: Array in cases:
		var p := _tails()
		p.grounded = false
		p.jumping = true
		# Primero en bola: las colas se ven y tienen que ocultarse al volar.
		(p.get_node("Animator") as PlayerAnimator).tick()
		var flight := (p.character as TailsMoves).flight
		flight.active = true
		flight._player = p
		flight.ticks_left = case[1]
		p.underwater = case[0]
		var err := _drawn(p, case[2], 0)
		if err != "":
			bad.append(err)
		p.free()
	return true if bad.is_empty() else "; ".join(bad)


## En el suelo, el ángulo del suelo; en el aire, el de la velocidad. En clásico,
## en pasos de 45°.
func test_angulos_de_las_colas() -> Variant:
	var cases := [
		# [en suelo, ángulo del suelo, xsp, ysp, clásico, esperado]
		[true, 2, 0, 0, false, 0],
		[true, 20, 0, 0, false, 20],
		[true, 236, 0, 0, false, 236],
		[true, 20, 0, 0, true, 32],
		[false, 0, 512, 0, false, 0],
		[false, 0, -512, 0, false, 128],
		[false, 0, 0, -512, false, 192],
		[false, 0, 0, 512, false, 64],
		[false, 0, 512, 200, true, 0],
		[false, 0, 512, 400, true, 32],
	]
	var bad := []
	for case: Array in cases:
		var p := _tails()
		var a := p.get_node("Animator") as PlayerAnimator
		p.grounded = case[0]
		p.rolling = true
		p.jumping = not case[0]
		p.ground_angle = case[1]
		p.xsp = case[2]
		p.ysp = case[3]
		a.classic_rotation = case[4]
		a.tick()
		if a.tail == null or a.tail.angle != case[5] \
				or not is_equal_approx(a.tail.rotation, case[5] * TAU / 256.0):
			bad.append("%s: %d" % [case, -1 if a.tail == null else a.tail.angle])
		p.free()
	return true if bad.is_empty() else "; ".join(bad)


## Las colas avanzan solas, parpadean con el cuerpo y desaparecen al cambiar a
## Sonic.
func test_colas_animan_parpadean_y_se_van() -> Variant:
	var p := _tails()
	p.rolling = true
	var a := p.get_node("Animator") as PlayerAnimator
	var seen := {}
	for i in 30:
		a.tick()
		seen[a.tail.image] = true
	var bad := []
	if seen.size() != 4:
		bad.append("imágenes vistas: %d" % seen.size())
	p.blink_time = 8
	a.tick()
	if a.sprite.visible or a.tail.visible:
		bad.append("parpadeo: cuerpo %s, colas %s" % [a.sprite.visible, a.tail.visible])
	p.blink_time = 0
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	a.tick()
	if a.tail.visible or a.object_handle != 372:
		bad.append("Sonic con colas")
	p.free()
	return true if bad.is_empty() else "; ".join(bad)


## Apoyo de los pies: corriendo mandan las zapatillas, no la hélice; colgado,
## la mano de Fusion.
func test_apoyo_de_los_pies() -> Variant:
	var p := _tails()
	var data := PlayerAnimationData.for_object(385)
	var got := []
	for state in [PlayerAnimator.ANIM_IDLE, PlayerAnimator.ANIM_RUN, PlayerAnimator.ANIM_SPRING_UP,
			PlayerAnimator.ANIM_HANG]:
		var d := data.get_direction(TABLE[state][0], 0)
		got.append(PlayerAnimator.foot_offset_for(p, state, d))
	p.free()
	# Radio 15 + 1 px hasta el suelo, menos la línea de los pies (14, 12, 16).
	return true if got == [2, 4, 0, 0] else "desplazamientos: %s" % str(got)
