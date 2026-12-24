extends RefCounted
## A55: Sonic agarrado a la pared (ANIM_WALL = 28) sin meter los zapatos ni la
## mano en ella. Solo dibujo: la física del agarre no cambia.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")

## Paredes rectas: izquierda en cols 10..11 (x 160..191, último libre 192) y
## derecha en cols 20..21 (x 320..351, último libre 319).
const LEFT_FREE_X := 192
const RIGHT_FREE_X := 319


static func _is(l: bool, r: bool, jp: bool, jh: bool) -> InputState:
	return InputState.make(l, r, false, false, jp, jh)


static func _walls_map() -> LevelCollisionMap:
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(10, 0, 2, 10, full)
	m.fill_rect(20, 0, 2, 10, full)
	return m


## Columna opaca más salida del sprite hacia side (-1 izquierda, 1 derecha) en
## coordenadas de mundo (sin rotación).
static func _outer_opaque_x(p: Player, a: PlayerAnimator, side: int) -> int:
	var img := a.sprite.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var used := img.get_used_rect()
	var origin_x := p.pixel_x() + int(a.sprite.position.x) + int(a.sprite.offset.x)
	return origin_x + (used.end.x - 1 if side > 0 else used.position.x)


## Comprueba una pared (side = -1 o 1) con wall_gap = gap durante ticks pegado
## hasta ver los dos cuadros de ANIM_WALL.
static func _check_wall(side: int, gap: int) -> String:
	var free_x := RIGHT_FREE_X if side > 0 else LEFT_FREE_X
	var start_x := free_x - side * (C.PUSH_SENSOR_DISTANCE + gap)
	var r := ReplayInput.new()
	r.add(_is(false, false, true, true), 1)
	r.add(_is(false, false, false, false), 25)
	var p := H.make_air_player(_walls_map(), r, start_x << 8, 96 << 8, 0, 0)
	var a := p.get_node("Animator") as PlayerAnimator
	var seen_frames := {}
	var error := ""
	for i in 26:
		p.step()
		a.tick()
		if not p.character.wall_jump.stuck or p.character.wall_jump.side != side or p.character.wall_jump.gap != gap:
			error = "side %d gap %d tick %d: stuck=%s wall_side=%d wall_gap=%d" % [
				side, gap, i + 1, str(p.character.wall_jump.stuck), p.character.wall_jump.side, p.character.wall_jump.gap]
			break
		if a.anim != PlayerAnimator.ANIM_WALL:
			error = "side %d gap %d tick %d: anim=%d (esperada %d)" % [
				side, gap, i + 1, a.anim, PlayerAnimator.ANIM_WALL]
			break
		if int(a.sprite.position.y) != 0:
			error = "side %d gap %d tick %d: position.y=%s (esperada 0)" % [
				side, gap, i + 1, str(a.sprite.position.y)]
			break
		var edge := _outer_opaque_x(p, a, side)
		if edge != free_x:
			error = "side %d gap %d tick %d frame %d: borde opaco en %d, último libre %d (wall_offset=%d)" % [
				side, gap, i + 1, a.frame, edge, free_x, a.wall_offset]
			break
		seen_frames[a.frame] = true
	p.free()
	if error == "" and seen_frames.size() < 2:
		error = "side %d gap %d: solo se vieron %d cuadros de ANIM_WALL" % [side, gap, seen_frames.size()]
	return error


# a) Pared derecha e izquierda con wall_gap 0, 1 y 2: la columna opaca más
# salida queda en el píxel contiguo a la pared en los dos cuadros.
func test_a_pared_derecha_e_izquierda_gaps_0_1_2() -> Variant:
	for side: int in [1, -1]:
		for gap: int in [0, 1, 2]:
			var err := _check_wall(side, gap)
			if err != "":
				return err
	return true


# b) Otra animación (caminar y salto) conserva su posición X sin desplazamiento.
func test_b_otras_animaciones_conservan_x() -> Variant:
	# Caminar en suelo plano.
	var r_walk := ReplayInput.new().add(_is(false, true, false, false), 15)
	var pw := H.make_player(H.flat_floor_map(), r_walk)
	pw.set_pixel_position(100, 140)
	var aw := pw.get_node("Animator") as PlayerAnimator
	var saw_walk := false
	for i in 15:
		pw.step()
		aw.tick()
		if aw.anim == PlayerAnimator.ANIM_WALK:
			saw_walk = true
			if aw.wall_offset != 0 or int(aw.sprite.position.x) != 0:
				var m := "caminar tick %d: wall_offset=%d pos.x=%s" % [i + 1, aw.wall_offset, str(aw.sprite.position.x)]
				pw.free()
				return m
	pw.free()
	if not saw_walk:
		return "no se vio ANIM_WALK"

	# Salto en el aire (ANIM_ROLL).
	var r_jump := ReplayInput.new()
	r_jump.add(_is(false, false, true, true), 1)
	r_jump.add(_is(false, false, false, true), 10)
	var pj := H.make_player(H.flat_floor_map(), r_jump)
	pj.set_pixel_position(100, 140)
	var aj := pj.get_node("Animator") as PlayerAnimator
	var saw_roll := false
	for i in 11:
		pj.step()
		aj.tick()
		if aj.anim == PlayerAnimator.ANIM_ROLL:
			saw_roll = true
			if aj.wall_offset != 0 or int(aj.sprite.position.x) != 0:
				var m := "salto tick %d: wall_offset=%d pos.x=%s" % [i + 1, aj.wall_offset, str(aj.sprite.position.x)]
				pj.free()
				return m
	pj.free()
	if not saw_roll:
		return "no se vio ANIM_ROLL"
	return true


# c) wall_gap vuelve a 0 al saltar desde la pared y al soltarse por agotarse
# el contador.
func test_c_wall_gap_vuelve_a_cero_al_soltarse_y_al_saltar() -> Variant:
	var start_x := RIGHT_FREE_X - (C.PUSH_SENSOR_DISTANCE + 2)
	# 1) Saltar desde la pared con wall_gap = 2.
	var r_leap := ReplayInput.new()
	r_leap.add(_is(false, false, true, true), 1)    # se pega (counter = 30)
	r_leap.add(_is(false, false, false, false), 2)  # counter -> 28
	r_leap.add(_is(false, false, true, true), 1)    # salta
	var p1 := H.make_air_player(_walls_map(), r_leap, start_x << 8, 96 << 8, 0, 0)
	p1.step()
	var gap_stuck_1: int = p1.character.wall_jump.gap
	for i in 3:
		p1.step()
	var after_leap := [gap_stuck_1, p1.character.wall_jump.stuck, p1.character.wall_jump.gap]
	p1.free()
	if after_leap != [2, false, 0]:
		return "tras saltar: %s; esperado [2, false, 0]" % str(after_leap)

	# 2) Soltarse al agotarse el contador (30 ticks pegado, tick 31 cae).
	var r_drop := ReplayInput.new()
	r_drop.add(_is(false, false, true, true), 1)
	r_drop.add(_is(false, false, false, false), 30)
	var p2 := H.make_air_player(_walls_map(), r_drop, start_x << 8, 96 << 8, 0, 0)
	p2.step()
	var gap_stuck_2: int = p2.character.wall_jump.gap
	for i in 30:
		p2.step()
	var after_drop := [gap_stuck_2, p2.character.wall_jump.stuck, p2.character.wall_jump.gap]
	p2.free()
	if after_drop != [2, false, 0]:
		return "tras soltarse: %s; esperado [2, false, 0]" % str(after_drop)
	return true
