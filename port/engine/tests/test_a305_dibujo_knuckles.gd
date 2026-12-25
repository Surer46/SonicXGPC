extends RefCounted
## A305: animaciones de Knuckles. Los índices esperados salen de los eventos G105
## del frame 9 (#859-#914) y de mirar las imágenes; van escritos a mano.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const Trepar := preload("res://engine/tests/test_a304_trepar_knuckles.gd")
const A := preload("res://engine/presentation/player/player_animator.gd")

## Estado -> animación del objeto 227.
const TABLE := {
	A.ANIM_IDLE: 0, A.ANIM_WALK: 1, A.ANIM_RUN: 2, A.ANIM_RUN_FAST: 2,
	A.ANIM_DEATH: 4, A.ANIM_DROWN: 5, A.ANIM_ROLL: 7, A.ANIM_HURT: 8,
	A.ANIM_DUCK: 10, A.ANIM_LOOK_UP: 11, A.ANIM_SPINDASH: 13,
	A.ANIM_SPRING_UP: 14, A.ANIM_HANG: 15, A.ANIM_SKID: 16,
	A.ANIM_SPRING_FALL: 20, A.ANIM_BALANCE_RIGHT: 21, A.ANIM_BALANCE_LEFT: 22,
	A.ANIM_PUSH_RIGHT: 23, A.ANIM_PUSH_LEFT: 24, A.ANIM_VICTORY: 32,
	A.ANIM_WALL: 28, A.ANIM_FLY: 7, A.ANIM_FLY_TIRED: 7, A.ANIM_SWIM: 7,
	A.ANIM_SWIM_TIRED: 7, A.ANIM_GLIDE: 25, A.ANIM_GLIDE_TURN: 35,
	A.ANIM_GLIDE_FALL: 26, A.ANIM_SLIDE: 27, A.ANIM_LAND: 10,
	A.ANIM_GET_UP: 30, A.ANIM_CLIMB: 28, A.ANIM_CLIMB_LEDGE: 30,
}


static func _knuckles() -> Player:
	var p := H.make_player(H.flat_floor_map(), null)
	p.character = CharacterFactory.create(C.CHARACTER_KNUCKLES)
	p.grounded = true
	return p


static func _animator(p: Player) -> PlayerAnimator:
	return p.get_node("Animator") as PlayerAnimator


## Rectángulo opaco de lo dibujado, en px del nivel (sin giro).
static func _box(p: Player) -> Rect2i:
	var s := _animator(p).sprite
	var image := s.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	used.position += Vector2i(p.pixel_x(), p.pixel_y()) + Vector2i(s.position + s.offset)
	return used


## "" si tras un tick se dibuja ese estado con la imagen de esa dirección.
static func _drawn(p: Player, state: int, direction: int) -> String:
	var a := _animator(p)
	a.tick()
	if a.anim != state:
		return "estado %d, esperado %d" % [a.anim, state]
	var d := PlayerAnimationData.for_object(227).get_direction(TABLE[state], direction)
	if d == null or a.sprite.texture != d.textures[a.frame]:
		return "estado %d: imagen equivocada (dir %d)" % [state, direction]
	return ""


func test_tabla_y_datos() -> Variant:
	var skin := PlayerArt.skin_for(C.CHARACTER_KNUCKLES)
	var data := PlayerAnimationData.for_object(skin.body_handle)
	var bad := []
	if skin.body_handle != 227 or skin.tail_handle != 0:
		bad.append("objeto %d, colas %d" % [skin.body_handle, skin.tail_handle])
	for state: int in TABLE:
		if skin.body_anim(state) != TABLE[state]:
			bad.append("estado %d: %d" % [state, skin.body_anim(state)])
		if not data.has_animation(skin.body_anim(state)):
			bad.append("estado %d: sin datos" % state)
	for anim: int in KnucklesSkin.BODY.values():
		if not data.has_animation(anim) or [17, 18, 19].has(anim):
			bad.append("animación %d" % anim)
	return true if bad.is_empty() else "; ".join(bad)


func test_estados_comunes_a_los_dos_lados() -> Variant:
	var bad := []
	for left in [false, true]:
		var side := 16 if left else 0
		var sign := -1 if left else 1
		var cases := [
			[{}, A.ANIM_IDLE, side],
			[{"gsp": 512 * sign}, A.ANIM_WALK, side],
			[{"gsp": 1536 * sign}, A.ANIM_RUN, side],
			[{"gsp": 2304 * sign}, A.ANIM_RUN_FAST, side],
			[{"rolling": true}, A.ANIM_ROLL, side],
			[{"spindash": true}, A.ANIM_SPINDASH, side],
			[{"ducking": true}, A.ANIM_DUCK, side],
			[{"balance": sign}, A.ANIM_BALANCE_LEFT if left else A.ANIM_BALANCE_RIGHT, side],
			[{"victory_pose": true}, A.ANIM_VICTORY, side],
			[{"grounded": false, "spring_launched": true, "ysp": -512}, A.ANIM_SPRING_UP, side],
			[{"grounded": false, "spring_launched": true, "ysp": 512}, A.ANIM_SPRING_FALL, side],
			[{"hurt": true}, A.ANIM_HURT, side],
			[{"dead": true}, A.ANIM_DEATH, 0],
			[{"drowning": true}, A.ANIM_DROWN, 0],
		]
		for case: Array in cases:
			var p := _knuckles()
			p.facing_left = left
			for key: String in case[0]:
				p.set(key, case[0][key])
			var err := _drawn(p, case[1], case[2])
			if err != "":
				bad.append("%s izq=%s: %s" % [case[0], left, err])
			p.free()
	return true if bad.is_empty() else "; ".join(bad)


func test_planeo_caida_deslizamiento_y_levantarse() -> Variant:
	var glide := KnucklesGlide.State.GLIDE
	var none := KnucklesGlide.State.NONE
	var bad := []
	# [estado del planeo, ángulo, recuperación, en suelo, izquierda, estado, dirección, imagen]
	var cases := [
		[glide, 0x00, 0, false, false, A.ANIM_GLIDE, 0, 0],
		[glide, 0x80, 0, false, true, A.ANIM_GLIDE, 16, 0],
		[glide, 0x40, 0, false, false, A.ANIM_GLIDE_TURN, 0, 1],
		[glide, 0xC0, 0, false, true, A.ANIM_GLIDE_TURN, 0, 1],
		[KnucklesGlide.State.FALL, 0, 0, false, false, A.ANIM_GLIDE_FALL, 0, 0],
		[KnucklesGlide.State.FALL, 0, 0, false, true, A.ANIM_GLIDE_FALL, 16, 0],
		[KnucklesGlide.State.SLIDE, 0, 0, true, false, A.ANIM_SLIDE, 0, 0],
		[KnucklesGlide.State.SLIDE, 0, 0, true, true, A.ANIM_SLIDE, 16, 0],
		[none, 0, CharacterMoves.Pose.LAND, true, false, A.ANIM_LAND, 0, 0],
		[none, 0, CharacterMoves.Pose.LAND, true, true, A.ANIM_LAND, 16, 0],
		[none, 0, CharacterMoves.Pose.GET_UP, true, false, A.ANIM_GET_UP, 0, 1],
		[none, 0, CharacterMoves.Pose.GET_UP, true, true, A.ANIM_GET_UP, 16, 1],
	]
	for case: Array in cases:
		var p := _knuckles()
		var g := (p.character as KnucklesMoves).glide
		g.state = case[0]
		g.turn = case[1]
		g.recover = case[2]
		p.grounded = case[3]
		p.facing_left = case[4]
		if case[0] != none:
			p.height_radius = 10
		var err := _drawn(p, case[5], case[6])
		if err == "" and _animator(p).frame != case[7]:
			err = "imagen %d" % _animator(p).frame
		# Los pies en el suelo: deslizándose y al recuperarse.
		if err == "" and p.grounded and _box(p).end.y != p.pixel_y() + p.height_radius + 1:
			err = "pies en %d, suelo en %d" % [_box(p).end.y, p.pixel_y() + p.height_radius + 1]
		if err != "":
			bad.append("%s: %s" % [case, err])
		p.free()
	return true if bad.is_empty() else "; ".join(bad)


## La recuperación no tapa el salto ni la bola.
func test_recuperacion_cede_al_salto() -> Variant:
	var p := _knuckles()
	(p.character as KnucklesMoves).glide.recover = CharacterMoves.Pose.LAND
	p.rolling = true
	var got := [PlayerAnimator.anim_for(p)]
	p.grounded = false
	p.jumping = true
	got.append(PlayerAnimator.anim_for(p))
	p.free()
	return true if got == [A.ANIM_ROLL, A.ANIM_ROLL] else str(got)


func test_angulos_del_giro_y_del_suelo() -> Variant:
	var bad := []
	var turns := {0x00: A.ANIM_GLIDE, 0x0F: A.ANIM_GLIDE, 0x10: A.ANIM_GLIDE_TURN,
			0x6F: A.ANIM_GLIDE_TURN, 0x70: A.ANIM_GLIDE, 0x8F: A.ANIM_GLIDE,
			0x90: A.ANIM_GLIDE_TURN, 0xEF: A.ANIM_GLIDE_TURN, 0xF0: A.ANIM_GLIDE}
	var p := _knuckles()
	var g := (p.character as KnucklesMoves).glide
	g.state = KnucklesGlide.State.GLIDE
	p.grounded = false
	for turn: int in turns:
		g.turn = turn
		if PlayerAnimator.anim_for(p) != turns[turn]:
			bad.append("giro %d" % turn)
	p.free()
	# Inclinación común: MODERN exacta, CLASSIC en pasos de 45°.
	for case: Array in [[false, 20], [true, 32]]:
		var q := _knuckles()
		q.gsp = 512
		q.ground_angle = 20
		_animator(q).classic_rotation = case[0]
		_animator(q).tick()
		if _animator(q).rotation_angle != case[1]:
			bad.append("clásico=%s: %d" % [case[0], _animator(q).rotation_angle])
		q.free()
	return true if bad.is_empty() else "; ".join(bad)


## Trepando, cada imagen toca la pared: ni hueco ni hundido, a los dos lados.
func test_trepar_pegado_a_la_pared() -> Variant:
	var bad := []
	for side: int in [1, -1]:
		var p := Trepar._climbing(Trepar._wall_map(side), side, 1100)
		Trepar._pad(p).up = true
		var seen := {}
		for i in 30:
			p.step()
			var err := _drawn(p, A.ANIM_CLIMB, 0 if side > 0 else 16)
			var box := _box(p)
			var edge := box.end.x - 1 if side > 0 else box.position.x
			var free_px := Trepar.FACE - 1 if side > 0 else Trepar.FACE
			if err != "" or edge != free_px or _animator(p).frame != p.character.pose_frame():
				bad.append("lado %d tick %d: %s borde %d" % [side, i, err, edge])
				break
			seen[_animator(p).frame] = true
		if seen.size() != 8:
			bad.append("lado %d: %d imágenes" % [side, seen.size()])
		p.free()
	return true if bad.is_empty() else "; ".join(bad)


## Subida al borde: colgado toca la cara de la pared; arriba apoya las rodillas
## en el borde (y = 992), en el sitio donde acaba.
func test_pasos_del_borde() -> Variant:
	var bad := []
	for side: int in [1, -1]:
		var p := Trepar._climbing(Trepar._wall_map(side, 62), side, 1012)
		Trepar._pad(p).up = true
		var steps := {}
		for i in 60:
			p.step()
			if Trepar._climb(p).state != Trepar.LEDGE:
				if not steps.is_empty():
					break
				continue
			var step := p.character.pose_frame()
			var err := _drawn(p, A.ANIM_CLIMB_LEDGE, 0 if side > 0 else 16)
			var box := _box(p)
			steps[step] = _animator(p).frame
			if step < 2:
				var edge := box.end.x - 1 if side > 0 else box.position.x
				if edge != (Trepar.FACE - 1 if side > 0 else Trepar.FACE):
					err += " borde %d" % edge
			elif box.end.y != 992 or int(_animator(p).sprite.position.x) != side * 8:
				err += " rodillas en %d, x %s" % [box.end.y, _animator(p).sprite.position.x]
			if err != "":
				bad.append("lado %d paso %d: %s" % [side, step, err])
				break
		if steps != {0: 0, 1: 0, 2: 1}:
			bad.append("lado %d: pasos %s" % [side, steps])
		p.free()
	return true if bad.is_empty() else "; ".join(bad)


## El salto de pared sale en bola y sin arrimar.
func test_salto_de_pared() -> Variant:
	var p := Trepar._climbing(Trepar._wall_map(1), 1, 1100)
	_animator(p).tick()
	Trepar._pad(p).held = true
	p.step()
	var err := _drawn(p, A.ANIM_ROLL, 16)
	if err == "" and _animator(p).wall_offset != 0:
		err = "sigue arrimado %d" % _animator(p).wall_offset
	p.free()
	return true if err == "" else err
