extends RefCounted
## A285: ANIMATION = CLASSIC usa el mismo ritmo que SMOOTH y gira en sectores de
## 45° con margen, como Sonic 3. SOLO DIBUJO: la física no cambia.

const H := preload("res://engine/tests/helpers.gd")


static func _walker(gsp := 3 * 256) -> Player:
	var p := H.make_player(H.flat_floor_map(), null)
	p.grounded = true
	p.gsp = gsp
	return p


## Llamadas a tick() posteriores a la del cambio en las que cambia la imagen.
static func _changes(gsp: int, classic: bool, count: int) -> Array:
	var p := _walker(gsp)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	a.tick()
	var out := []
	var last := a.frame
	var t := 0
	while out.size() < count and t < 300:
		t += 1
		a.tick()
		if a.frame != last:
			out.append(t)
			last = a.frame
	p.free()
	return out


# Subir de 0 a 60° (0..43 unidades de 256) en pasos de una unidad: de recto a
# inclinado al pasar de 24 (33,75°). Bajar de 43 a 0: vuelve a recto al bajar
# de 8 (11,25°).
func test_a_umbrales_subida_y_bajada() -> Variant:
	var sector := -1
	for a in range(0, 44):
		sector = PlayerAnimator.rotation_sector_step(a, sector)
		var want := 0 if a <= 24 else 1
		if sector != want:
			return "subida %d: sector %d, esperado %d" % [a, sector, want]
	for a in range(43, -1, -1):
		sector = PlayerAnimator.rotation_sector_step(a, sector)
		var want := 1 if a >= 8 else 0
		if sector != want:
			return "bajada %d: sector %d, esperado %d" % [a, sector, want]
	return true


# Los mismos umbrales cruzando 256 en los dos sentidos (diferencia con signo).
func test_b_umbrales_pasando_por_256() -> Variant:
	var s := 7
	for a in range(224, 249):
		s = PlayerAnimator.rotation_sector_step(a, s)
		if s != 7:
			return "sector 7 en %d: %d" % [a, s]
	s = PlayerAnimator.rotation_sector_step(249, s)
	if s != 0:
		return "en 249 desde 7: sector %d, esperado 0" % s
	for a: int in [250, 255, 0, 1, 24]:
		s = PlayerAnimator.rotation_sector_step(a, s)
		if s != 0:
			return "cruzando 256, %d: sector %d, esperado 0" % [a, s]
	s = PlayerAnimator.rotation_sector_step(25, s)
	if s != 1:
		return "en 25 desde 0: sector %d, esperado 1" % s
	s = 0
	for a in range(24, -1, -1):
		s = PlayerAnimator.rotation_sector_step(a, s)
		if s != 0:
			return "bajando a 0, %d: sector %d" % [a, s]
	for a in range(255, 232, -1):
		s = PlayerAnimator.rotation_sector_step(a, s)
		if s != 0:
			return "cruzando 256 hacia abajo, %d: sector %d" % [a, s]
	s = PlayerAnimator.rotation_sector_step(232, s)
	if s != 0:
		return "en 232 (diff -24): sector %d, esperado 0" % s
	s = PlayerAnimator.rotation_sector_step(231, s)
	if s != 7:
		return "en 231 (diff -25): sector %d, esperado 7" % s
	return true


# Secuencia real con bache (0, 18, 0, 20, 0 cada 3 ticks): no inclina nunca.
func test_c_bache_real_no_inclina() -> Variant:
	var p := _walker()
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	var angles: Array[int] = [0, 18, 0, 20, 0]
	var error := ""
	for i in 36:
		p.ground_angle = angles[(i / 3) % angles.size()]
		a.tick()
		if a.anim != PlayerAnimator.ANIM_WALK or a.rotation_angle != 0:
			error = "tick %d, ángulo %d: anim %d, giro %d" % [
				i + 1, p.ground_angle, a.anim, a.rotation_angle]
			break
	p.free()
	return true if error == "" else error


# Un loop completo pasa por los 8 sectores en orden y sin retrocesos.
func test_d_loop_completo_sin_retrocesos() -> Variant:
	var p := _walker()
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	var order: Array[int] = []
	var last := -1
	for ang in range(256):
		p.ground_angle = ang
		a.tick()
		var sector := a.rotation_angle >> PlayerAnimator.ROTATION_SECTOR_SHIFT
		if sector != last:
			order.append(sector)
			last = sector
	p.free()
	var want: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 0]
	return true if order == want else "sectores: %s, esperado %s" % [str(order), str(want)]


# Frenar en pendiente va recto. En el aire sin bola caminar sigue la regla
# clásica; la bola va recta.
func test_e_frenar_recto_y_aire() -> Variant:
	var p := _walker(5 * 256)
	p.ground_angle = 0x20
	p.last_input = InputState.make(true)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	a.tick()
	var skid := [a.anim, a.rotation_angle]
	p.free()
	if skid != [PlayerAnimator.ANIM_SKID, 0]:
		return "frenar: %s, esperado [%d, 0]" % [str(skid), PlayerAnimator.ANIM_SKID]
	var q := _walker(3 * 256)
	q.grounded = false
	q.ground_angle = 0x20
	var b := q.get_node("Animator") as PlayerAnimator
	b.classic_rotation = true
	b.tick()
	var air := [b.anim, b.rotation_angle]
	q.rolling = true
	q.jumping = true
	b.tick()
	var ball := [b.anim, b.rotation_angle]
	q.free()
	if air != [PlayerAnimator.ANIM_WALK, 0x20]:
		return "aire sin bola: %s, esperado [1, 32]" % str(air)
	if ball != [PlayerAnimator.ANIM_ROLL, 0]:
		return "bola en el aire: %s, esperado [7, 0]" % str(ball)
	return true


# El ritmo de CLASSIC es igual al de SMOOTH a 0, 2, 5, 8 y 12 px/tick.
func test_f_ritmo_clasico_igual_a_suave() -> Variant:
	for px: int in [0, 2, 5, 8, 12]:
		var smooth := _changes(px * 256, false, 4)
		var classic := _changes(px * 256, true, 4)
		if smooth.is_empty() or classic != smooth:
			return "%d px: clásico %s, suave %s" % [px, str(classic), str(smooth)]
	return true


# SMOOTH no cambia: ángulo exacto fuera del umbral casi plano y poses derechas.
func test_g_smooth_no_cambia() -> Variant:
	var p := _walker()
	var a := p.get_node("Animator") as PlayerAnimator
	var angles: Array[int] = [0x00, 0x05, 0x10, 0x18, 0x20, 0x40]
	var got := []
	for ang: int in angles:
		p.ground_angle = ang
		a.tick()
		got.append(a.rotation_angle)
	p.gsp = 0
	p.ground_angle = 0x20
	a.tick()
	var idle := [a.anim, a.rotation_angle]
	p.free()
	if got != angles:
		return "giros suaves: %s, esperado %s" % [str(got), str(angles)]
	if idle != [PlayerAnimator.ANIM_IDLE, 0]:
		return "espera suave: %s, esperado [0, 0]" % str(idle)
	return true


# player_effects usa el giro ya calculado por el animador en CLASSIC (no tiene
# su propio sector anterior): con 0 -> 0x18 el sprite sigue recto (sector 0).
func test_h_efectos_usan_giro_del_animador() -> Variant:
	var p := _walker()
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	p.ground_angle = 0
	a.tick()
	p.ground_angle = 0x18
	a.tick()
	var drawn := a.rotation_angle
	var effects := PlayerEffects.new()
	var pid := p.get_instance_id()
	effects._connected[pid] = p
	effects._prev_anim[pid] = a.anim
	var fx := PlayerEffects.Fx.new()
	fx.owner_id = pid
	var degrees := roundi(effects._boom_rotation(fx) * 180.0 / PI)
	effects.free()
	p.free()
	if drawn != 0:
		return "giro del animador: %d, esperado 0" % drawn
	return true if degrees == 0 else "giro del efecto: %d°, esperado 0°" % degrees
