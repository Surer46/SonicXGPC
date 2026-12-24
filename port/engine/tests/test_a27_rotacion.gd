extends RefCounted
## A27: rotación fluida del sprite del jugador (docs/DECISIONES.md, sección A27).
## Los valores esperados salen de las reglas de esa sección, no del animador.

const H := preload("res://engine/tests/helpers.gd")
const SESSION := preload("res://engine/replay/replay_session.tscn")
## Pendiente de 30° de la prueba d: superficie y = BASE - x * tan 30°.
const BASE := 500
## 30° son 21,3 unidades de 256: subiendo a la derecha, 256 - 21.
const ANGLE_30 := 235


## Caminando a 3 px/tick en suelo plano, con el ángulo dado.
static func _walker() -> Player:
	var p := H.make_player(H.flat_floor_map(), null)
	p.gsp = 3 * 256
	return p


# a) Todos los ángulos en el suelo: exacto, monótono y sin saltos, salvo el
# umbral de suelo plano (0..4 y 252..255 quedan derechos).
func test_a_continua_con_el_angulo() -> Variant:
	for mirror: bool in [false, true]:
		var p := _walker()
		p.facing_left = mirror
		var a := p.get_node("Animator") as PlayerAnimator
		var previous := 0.0
		var error := ""
		for ang in 256:
			p.ground_angle = ang
			a.tick()
			var degrees := fposmod(a.sprite.rotation_degrees, 360.0)
			var want := ang * 360.0 / 256.0 if ang >= 5 and ang <= 251 else 0.0
			# Distancia circular: 0 y 359,999 son el mismo giro.
			if absf(angle_difference(deg_to_rad(degrees), deg_to_rad(want))) > 0.0001:
				error = "ángulo %d: giro %f, esperado %f" % [ang, degrees, want]
			elif ang >= 6 and ang <= 251:
				var step := degrees - previous
				if step <= 0.0 or step > 1.41:
					error = "ángulo %d: salto de %f grados" % [ang, step]
			previous = degrees
			if error != "":
				break
		p.free()
		if error != "":
			return error
	return true


## [anim, giro en unidades, giro del sprite] tras un tick con el estado puesto.
static func _drawn(setup: Callable) -> Array:
	var p := H.make_player(H.flat_floor_map(), null)
	# 22,5°: sobre el umbral y todavía en el cuadrante de suelo (mirar arriba).
	p.ground_angle = 0x10
	setup.call(p)
	var a := p.get_node("Animator") as PlayerAnimator
	a.tick()
	var out := [a.anim, a.rotation_angle, a.sprite.rotation]
	p.free()
	return out


# b) Las poses derechas no giran en una pendiente; las de moverse sí.
func test_b_poses_que_no_giran() -> Variant:
	var cases := {
		"espera": [PlayerAnimator.ANIM_IDLE, func(_p: Player) -> void: pass],
		"bola": [PlayerAnimator.ANIM_ROLL, func(p: Player) -> void:
			p.rolling = true
			p.gsp = 768],
		"agachado": [PlayerAnimator.ANIM_DUCK, func(p: Player) -> void: p.ducking = true],
		"mirar arriba": [PlayerAnimator.ANIM_LOOK_UP, func(p: Player) -> void:
			p.last_input = InputState.make(false, false, true)],
		"spindash": [PlayerAnimator.ANIM_SPINDASH, func(p: Player) -> void: p.spindash = true],
		"empujando": [PlayerAnimator.ANIM_PUSH_RIGHT, func(p: Player) -> void:
			p.pushing = true
			p.last_input = InputState.make(false, true)],
		"equilibrio": [PlayerAnimator.ANIM_BALANCE_RIGHT, func(p: Player) -> void: p.balance = 1],
		"daño": [PlayerAnimator.ANIM_HURT, func(p: Player) -> void: p.hurt = true],
		"resorte": [PlayerAnimator.ANIM_SPRING_UP, func(p: Player) -> void:
			p.grounded = false
			p.spring_launched = true
			p.ysp = -256],
		"salto": [PlayerAnimator.ANIM_ROLL, func(p: Player) -> void:
			p.grounded = false
			p.rolling = true
			p.jumping = true],
	}
	for key: String in cases:
		var got := _drawn(cases[key][1])
		if got != [cases[key][0], 0, 0.0]:
			return "%s: %s, esperado anim %d sin giro" % [key, str(got), cases[key][0]]
	# Control: con el mismo ángulo, caminar, correr y frenar sí giran.
	var moving := {
		PlayerAnimator.ANIM_WALK: func(p: Player) -> void: p.gsp = 3 * 256,
		PlayerAnimator.ANIM_RUN: func(p: Player) -> void: p.gsp = 6 * 256,
		PlayerAnimator.ANIM_RUN_FAST: func(p: Player) -> void: p.gsp = 9 * 256,
		PlayerAnimator.ANIM_SKID: func(p: Player) -> void:
			p.gsp = 5 * 256
			p.last_input = InputState.make(true),
	}
	for anim: int in moving:
		var got := _drawn(moving[anim])
		if got[0] != anim or got[1] != 0x10:
			return "anim %d: %s, esperado giro 16" % [anim, str(got)]
	return true


# c) En el aire: sin bola sigue al ángulo, que baja de 2 en 2 hasta quedar
# derecho; la bola del salto no gira.
func test_c_en_el_aire() -> Variant:
	var empty := LevelCollisionMap.create(128, 64)
	for case: Array in [[32, 1], [224, -1]]:
		var p := H.make_player(empty, ReplayInput.new().add(InputState.make(), 20))
		p.set_pixel_position(500, 100)
		p.grounded = false
		p.gsp = 3 * 256
		p.ground_angle = case[0]
		var a := p.get_node("Animator") as PlayerAnimator
		var got := []
		for i in 18:
			p.step()
			a.tick()
			got.append(a.rotation_angle)
			# AUD-A27 hallazgo 1: en el aire no hay ajuste de pies en pendiente.
			if not p.grounded and a.slope_drop != 0.0:
				p.free()
				return "slope_drop %s en el aire" % a.slope_drop
		var grounded := p.grounded
		p.free()
		var want := []
		for i in 18:
			var left := maxi(32 - 2 * (i + 1), 0)
			if left <= 4:
				want.append(0)
			else:
				want.append(left if case[1] > 0 else 256 - left)
		if grounded or got != want:
			return "desde %d: %s, esperado %s" % [case[0], str(got), str(want)]
	var jump := _drawn(func(p: Player) -> void:
		p.ground_angle = 0x20
		p.grounded = false
		p.rolling = true
		p.jumping = true)
	if jump != [PlayerAnimator.ANIM_ROLL, 0, 0.0]:
		return "salto: %s" % str(jump)
	return true


## Mapa de 64x32 con una pendiente de 30° que sube hacia la derecha: en la
## columna de píxeles x, la primera fila sólida es BASE - floor(x * tan 30°).
static func _slope_30() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 32)
	var t := tan(deg_to_rad(30.0))
	for cx in 50:
		for cy in 32:
			var heights := []
			for c in 16:
				var top := BASE - int(floor((cx * 16 + c) * t))
				heights.append(clampi((cy + 1) * 16 - top, 0, 16))
			if heights.max() == 0:
				continue
			var index := m.add_tile(H.make_tile(heights, ANGLE_30))
			m.set_cell(LevelCollisionMap.Layer.A, cx, cy, index)
			m.set_cell(LevelCollisionMap.Layer.B, cx, cy, index)
	return m


# d) En una pendiente de 30°, subiendo y bajando, el borde inferior del sprite
# queda sobre el suelo (±1 px sobre la normal) y no tiembla de un tick a otro.
func test_d_pies_en_pendiente_de_30() -> Variant:
	var t := tan(deg_to_rad(30.0))
	var map := _slope_30()
	for mirror: bool in [false, true]:
		var p := H.make_player(map, ReplayInput.new().add(InputState.make(mirror, not mirror), 90))
		var x := 500 if mirror else 100
		p.set_pixel_position(x, BASE - int((x + 9) * t) - 20)
		p.ground_angle = ANGLE_30
		p.facing_left = mirror
		var a := p.get_node("Animator") as PlayerAnimator
		var offsets := {}
		var error := ""
		for i in 90:
			p.gsp = -768 if mirror else 768
			p.step()
			a.tick()
			if not p.grounded or p.ground_angle != ANGLE_30 or a.rotation_angle != ANGLE_30:
				error = "tick %d: suelo %s, ángulo %d, giro %d" % [i + 1, str(p.grounded), p.ground_angle, a.rotation_angle]
				break
			offsets[a.sprite.position] = true
			# Punto central del borde inferior, bajo el hotspot, ya girado.
			var line := PlayerAnimator.foot_line(a.current_direction())
			var edge := Vector2(p.pixel_x(), p.pixel_y()) + a.sprite.position \
					+ Vector2(0, line).rotated(a.sprite.rotation)
			# Positivo: hundido en el suelo; negativo: flotando.
			var depth := (edge.y - (BASE - edge.x * t + 0.5)) * cos(deg_to_rad(30.0))
			if absf(depth) > 1.0:
				error = "tick %d: pies a %f px del suelo (ajuste %f)" % [i + 1, depth, a.slope_drop]
				break
		p.free()
		if error == "" and offsets.size() != 1:
			error = "el desplazamiento cambia con el ángulo constante: %s" % str(offsets.keys())
		if error != "":
			return "%s: %s" % ["bajando" if mirror else "subiendo", error]
	return true


# e) Modo clásico (A285): sectores de 45° con margen, desplazamiento sin ajuste
# y las poses que no son caminar/correr/carrera van rectas.
func test_e_modo_clasico() -> Variant:
	if PlayerAnimator.CLASSIC_ROTATION_DEFAULT:
		return "por defecto debe ser el modo fluido"
	var p := _walker()
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	var got := []
	for ang: int in [0x20, 0x40, 0xE0, 0x00, 0x10, 0x11]:
		p.ground_angle = ang
		a.tick()
		got.append([roundi(a.sprite.rotation_degrees), a.sprite.position])
	p.gsp = 0
	p.ground_angle = 0x20
	a.tick()
	got.append([a.anim, a.rotation_angle])
	p.free()
	# 0x10 y 0x11 no cambian: con el sector 0 anterior el margen llega a 24.
	var want := [
		[45, Vector2(-4, 4)], [90, Vector2(-6, 0)], [315, Vector2(4, 4)],
		[0, Vector2(0, 6)], [0, Vector2(0, 6)], [0, Vector2(0, 6)],
		[PlayerAnimator.ANIM_IDLE, 0],
	]
	if got != want:
		return "clásico: %s, esperado %s" % [str(got), str(want)]
	return true


# f) El replay de ejemplo, dibujado con la rotación fluida, conserva su hash.
func test_f_replay_de_ejemplo_no_cambia() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		return why
	var a := s.player.get_node("Animator") as PlayerAnimator
	for i in s.file.frames.size():
		s.level.tick()
		a.tick()
	var got := [s.result, s.player.pixel_x(), s.player.pixel_y()]
	s.free()
	if got != ["REPLAY OK", 1186, 2032]:
		return "replay: %s" % str(got)
	return true


# AUD-A27 hallazgos 2 y 3: slope_drop_for es simétrico en los cuatro cuadrantes
# (mismo valor a la misma distancia de un múltiplo de 90°, nunca negativo bajo
# el suelo) y el sprite usa filtro NEAREST.
func test_aud_simetria_por_cuadrante_y_filtro() -> Variant:
	var empty := LevelCollisionMap.create(128, 64)
	var p := H.make_player(empty, ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	var nearest := a.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	var base := PlayerAnimator.slope_drop_for(p, 21)
	var bad := []
	for ang: int in [256 - 21, 0x40 + 21, 0x40 - 21, 0x80 + 21, 0x80 - 21, 0xC0 + 21, 0xC0 - 21]:
		var d := PlayerAnimator.slope_drop_for(p, ang)
		if absf(d - base) > 0.0001:
			bad.append([ang, d])
	var zero := PlayerAnimator.slope_drop_for(p, 0x40)
	p.free()
	if not nearest:
		return "el sprite no usa TEXTURE_FILTER_NEAREST"
	if base <= 0.0:
		return "slope_drop a 21 unidades %s, esperado > 0" % base
	if not bad.is_empty():
		return "no simétrico: base %s, %s" % [base, str(bad)]
	if absf(zero) > 0.0001:
		return "slope_drop en un múltiplo de 90° %s" % zero
	return true
