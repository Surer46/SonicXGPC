extends RefCounted
## A10: datos de animación y animador de Sonic (PlayerSkin_Sonic, h=372).
## Los valores esperados salen de docs/INVENTARIO.md (tabla de PlayerSkin_Sonic)
## y de port/assets/final_fall/animations.json.

const H := preload("res://engine/tests/helpers.gd")
const REPLAY_TEST := preload("res://engine/tests/test_instances_and_replay.gd")
const SONIC := 372


# a) Cargador.
func test_cargador_objeto_372() -> Variant:
	var d := PlayerAnimationData.for_object(SONIC)
	if d == null:
		return "no cargó el objeto 372"
	if d.animation_count() != 39:
		return "animaciones: %d, esperado 39" % d.animation_count()
	var idle := d.get_direction(0, 0)
	if idle == null or idle.frame_count() != 31 or idle.repeat_frame != 22 or idle.repeat != 0:
		return "anim 0 dir 0 incorrecta"
	if idle.textures.size() != 31 or idle.textures[0] == null:
		return "anim 0 sin texturas"
	# 10326.png: 60x60, hotspot (30, 30) en manifest.json.
	if idle.hotspots[0] != Vector2i(30, 30):
		return "hotspot de 10326: %s" % str(idle.hotspots[0])
	if d.directions(24) != [0]:
		return "anim 24 debe tener solo dir 0: %s" % str(d.directions(24))
	if d.directions(1) != [0, 16]:
		return "anim 1 debe tener dir 0 y 16: %s" % str(d.directions(1))
	if PlayerAnimationData.for_object(SONIC) != d:
		return "la caché debe devolver la misma instancia"
	return true


# Auditoría A10, hallazgo 5: objeto o archivo inexistente da null (con
# push_error) sin romper la corrida; el animador queda oculto.
func test_cargador_objeto_inexistente() -> Variant:
	var r := [
		PlayerAnimationData.for_object(99999) == null,
		PlayerAnimationData.for_object(SONIC, "res://assets/final_fall/no_existe.json") == null,
		PlayerAnimationData.for_object(SONIC, PlayerAnimationData.ANIMATIONS_PATH, "res://assets/final_fall/no_existe.json") == null,
	]
	var p := H.make_player(H.flat_floor_map(), null)
	var a := PlayerAnimator.new()
	a.object_handle = 99999
	a.target = p
	a.tick()
	r.append_array([a.visible, a.data == null])
	a.free()
	p.free()
	# El objeto bueno sigue cargando después de los errores.
	r.append(PlayerAnimationData.for_object(SONIC) != null)
	if r != [true, true, true, false, true, true]:
		return "resultado: %s" % str(r)
	return true


# Escena: player.tscn trae el animador con target = el Player padre; sin
# árbol (headless, sin _ready) también dibuja.
func test_escena_trae_animador() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var a := p.get_node_or_null("Animator") as PlayerAnimator
	if a == null:
		p.free()
		return "player.tscn sin nodo Animator"
	var r := [a.target == p]
	a.tick()
	r.append_array([a.anim, a.visible, a.position, a.sprite.texture != null, a.sprite.offset])
	p.free()
	# 10326.png: hotspot (30, 30).
	if r != [true, 0, true, Vector2.ZERO, true, Vector2(-30, -30)]:
		return "resultado: %s" % str(r)
	return true


# b) anim_for.
func test_anim_for_estados() -> Variant:
	var map := H.flat_floor_map()
	var r := []
	var p := H.make_player(map, null)
	r.append(PlayerAnimator.anim_for(p))           # quieto: 0
	p.gsp = 3 * 256
	r.append(PlayerAnimator.anim_for(p))           # 3 px/tick: 1
	p.gsp = 6 * 256
	r.append(PlayerAnimator.anim_for(p))           # 6 px/tick: 2
	p.gsp = 8 * 256
	r.append(PlayerAnimator.anim_for(p))           # 8 px/tick: 29
	p.gsp = 4 * 256
	p.rolling = true
	r.append(PlayerAnimator.anim_for(p))           # rodando: 7
	p.rolling = false
	p.gsp = 0
	p.grounded = false
	p.jumping = true
	p.rolling = true
	r.append(PlayerAnimator.anim_for(p))           # saltando: 7
	p.grounded = true
	p.jumping = false
	p.rolling = false
	p.ducking = true
	r.append(PlayerAnimator.anim_for(p))           # agachado: 10
	p.ducking = false
	p.spindash = true
	r.append(PlayerAnimator.anim_for(p))           # spindash: 13
	p.spindash = false
	p.hurt = true
	r.append(PlayerAnimator.anim_for(p))           # daño: 8
	p.hurt = false
	p.dead = true
	r.append(PlayerAnimator.anim_for(p))           # muerto: 4
	p.drowning = true
	r.append(PlayerAnimator.anim_for(p))           # ahogado: 5
	p.free()
	if r != [0, 1, 2, 29, 7, 7, 10, 13, 8, 4, 5]:
		return "anims: %s" % str(r)
	return true


func test_anim_for_mirar_arriba_empujar_frenar() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var r := []
	p.last_input = InputState.make(false, false, true, false)
	r.append(PlayerAnimator.anim_for(p))           # arriba: 11
	p.pushing = true
	p.last_input = InputState.make(false, true)
	r.append(PlayerAnimator.anim_for(p))           # empuja a la derecha: 23
	p.facing_left = true
	p.last_input = InputState.make(true, false)
	r.append(PlayerAnimator.anim_for(p))           # empuja a la izquierda: 24
	p.pushing = false
	p.facing_left = false
	p.gsp = 0x400
	p.last_input = InputState.make(true, false)
	r.append(PlayerAnimator.anim_for(p))           # izquierda a $400: 16
	p.gsp = 0x100
	r.append(PlayerAnimator.anim_for(p, 16))       # sigue frenando: 16
	r.append(PlayerAnimator.anim_for(p, 1))        # sin frenar antes: 1
	p.free()
	if r != [11, 23, 24, 16, 16, 1]:
		return "anims: %s" % str(r)
	return true


# Auditoría A10, hallazgo 1: Player.pushing puede quedar en true tras tocar
# la pared; empujar exige quieto (Y==0) y pulsar hacia donde mira.
func test_empujar_solo_quieto_y_pulsando() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var r := []
	p.pushing = true
	p.gsp = 3 * 256
	p.last_input = InputState.make(false, true)
	r.append(PlayerAnimator.anim_for(p))           # gsp 3 px: caminar 1
	p.gsp = 6 * 256
	r.append(PlayerAnimator.anim_for(p))           # gsp 6 px: correr 2
	p.gsp = -3 * 256
	p.last_input = InputState.make(true, false)
	r.append(PlayerAnimator.anim_for(p))           # se aleja: caminar 1
	p.gsp = 0
	p.last_input = InputState.new()
	r.append(PlayerAnimator.anim_for(p))           # sin pulsar: espera 0
	p.last_input = InputState.make(true, false)
	r.append(PlayerAnimator.anim_for(p))           # mira a la derecha, pulsa izquierda: 0
	p.last_input = InputState.make(false, true)
	r.append(PlayerAnimator.anim_for(p))           # pulsa hacia la pared: 23
	p.gsp = PlayerAnimator.C.PUSH_ANIM_MAX_SPEED - 1
	r.append(PlayerAnimator.anim_for(p))           # gsp pequeño hacia la pared: 23
	p.gsp = PlayerAnimator.C.PUSH_ANIM_MAX_SPEED
	r.append(PlayerAnimator.anim_for(p))           # gsp en el tope: caminar 1
	p.gsp = -12
	r.append(PlayerAnimator.anim_for(p))           # gsp pequeño alejándose: caminar 1
	p.free()
	if r != [1, 2, 1, 0, 0, 23, 23, 1, 1]:
		return "anims: %s" % str(r)
	return true


# Auditoría A10, hallazgo 2: con move_lock no se frena ni se mira arriba;
# mirar arriba además exige suelo plano.
func test_move_lock_sin_frenar_ni_mirar_arriba() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var r := []
	p.gsp = 0x500
	p.last_input = InputState.make(true, false)
	p.move_lock = 20
	r.append(PlayerAnimator.anim_for(p))           # bloqueado: caminar según gsp (5 px): 1
	r.append(PlayerAnimator.anim_for(p, 16))       # tampoco sigue frenando: 1
	p.move_lock = 0
	r.append(PlayerAnimator.anim_for(p))           # sin bloqueo: 16
	p.gsp = 0
	p.last_input = InputState.make(false, false, true, false)
	p.move_lock = 20
	r.append(PlayerAnimator.anim_for(p))           # arriba bloqueado: 0
	p.move_lock = 0
	p.ground_angle = 0x20
	r.append(PlayerAnimator.anim_for(p))           # arriba en pendiente de 45°: 0
	p.ground_angle = 0x1F
	r.append(PlayerAnimator.anim_for(p))           # arriba, cuadrante de suelo: 11
	p.free()
	if r != [1, 1, 16, 0, 0, 11]:
		return "anims: %s" % str(r)
	return true


func test_velocidad_dinamica() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	p.gsp = -3 * 256 - 100
	var r := [
		PlayerAnimator.anim_speed(p, 1, 10),   # 7 + 3*5
		PlayerAnimator.anim_speed(p, 2, 10),   # 17 + 3*2
		PlayerAnimator.anim_speed(p, 29, 40),  # 17 + 3*2
		PlayerAnimator.anim_speed(p, 7, 17),   # 20 + 3*3
		PlayerAnimator.anim_speed(p, 13, 20),  # J = 0: la del JSON
		PlayerAnimator.anim_speed(p, 10, 14),  # sin fórmula: la del JSON
	]
	p.spindash_counter = 0x600
	r.append(PlayerAnimator.anim_speed(p, 13, 20))  # J = 6: 24
	p.free()
	if r != [22, 23, 23, 29, 20, 14, 24]:
		return "velocidades: %s" % str(r)
	return true


func _animator(index: int) -> PlayerAnimator:
	var a := PlayerAnimator.new()
	a.data = PlayerAnimationData.for_object(SONIC)
	a.set_animation(index)
	return a


## Ticks (1-based) en los que cambió la imagen.
func _changes(index: int, speed: int, ticks: int) -> Array:
	var a := _animator(index)
	var out := []
	var last := a.frame
	for t in range(1, ticks + 1):
		a.advance(speed)
		if a.frame != last:
			out.append(t)
			last = a.frame
	a.free()
	return out


# c) Acumulador.
func test_acumulador() -> Variant:
	var r50 := _changes(1, 50, 8)
	var r100 := _changes(1, 100, 5)
	var r10 := _changes(1, 10, 30)
	if r50 != [2, 4, 6, 8]:
		return "velocidad 50: %s" % str(r50)
	if r100 != [1, 2, 3, 4, 5]:
		return "velocidad 100: %s" % str(r100)
	if r10 != [10, 20, 30]:
		return "velocidad 10: %s" % str(r10)
	return true


# d) Bucle con repeat_frame y repeat N.
func test_bucle_y_repeat() -> Variant:
	var a := _animator(0)
	a.frame = 30
	a.advance(100)
	var idle_frame := a.frame
	a.free()
	if idle_frame != 22:
		return "anim 0 tras la última imagen: %d, esperado 22" % idle_frame
	# anim 41: 3 imágenes, repeat 1 (INVENTARIO).
	var b := _animator(41)
	if b.current_direction().repeat != 1 or b.current_direction().frame_count() != 3:
		b.free()
		return "anim 41 debe tener repeat 1 y 3 imágenes"
	var frames := []
	for i in 5:
		b.advance(100)
		frames.append(b.frame)
	var done := b.finished
	b.free()
	if frames != [1, 2, 2, 2, 2] or not done:
		return "anim 41: %s, terminada %s" % [str(frames), str(done)]
	# anim 25 (transformación Super): 6 imágenes, repeat 2 @4 (INVENTARIO).
	# Primera pasada 0..5, vuelve a 4, segunda pasada 4..5 y se queda en 5.
	var c := _animator(25)
	var cd := c.current_direction()
	if cd.repeat != 2 or cd.repeat_frame != 4 or cd.frame_count() != 6:
		c.free()
		return "anim 25 debe tener repeat 2 @4 y 6 imágenes"
	var frames25 := []
	var done25 := []
	for i in 9:
		c.advance(100)
		frames25.append(c.frame)
		done25.append(c.finished)
	c.free()
	if frames25 != [1, 2, 3, 4, 5, 4, 5, 5, 5]:
		return "anim 25: %s" % str(frames25)
	# La segunda pasada termina al intentar pasar de la 5 (tick 8).
	if done25 != [false, false, false, false, false, false, false, true, true]:
		return "anim 25 terminada: %s" % str(done25)
	return true


func test_cambiar_animacion_reinicia() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var a := PlayerAnimator.new()
	a.target = p
	a.tick()
	a.tick()
	var idle := [a.anim, a.accumulator]
	p.gsp = 3 * 256
	a.tick()
	var walk := [a.anim, a.frame, a.accumulator]
	a.tick()
	walk.append_array([a.frame, a.accumulator])
	# Velocidad 100 (rodar a 27 px: 20 + 27*3, tope 100): la imagen 0 se ve
	# el tick del cambio y la 1 el siguiente.
	p.rolling = true
	p.gsp = 27 * 256
	a.tick()
	var roll := [a.anim, a.frame, a.accumulator]
	a.tick()
	roll.append_array([a.frame, a.accumulator])
	a.free()
	p.free()
	# ESTIMADO (B7, sección 2): el tick del cambio no avanza la imagen.
	# Espera: el 1.er tick la elige (sin avanzar), el 2.º suma 10.
	# Caminar a 3 px: el original (22 -> 4,55 ticks) es más rápido que Sonic 2/3
	# (6 ticks), así que en A31b manda el original y suma 22 al acumulador.
	if idle != [0, 10] or walk != [1, 0, 0, 0, 22]:
		return "espera %s, caminar %s" % [str(idle), str(walk)]
	if roll != [7, 0, 0, 1, 0]:
		return "rodar a velocidad 100: %s" % str(roll)
	return true


# Auditoría A10, hallazgo 4: un target que no es Player oculta el animador.
func test_target_no_player_se_oculta() -> Variant:
	var n := Node2D.new()
	var a := PlayerAnimator.new()
	a.target = n
	a.tick()
	var r := [a.visible, a.anim]
	# Vuelve a dibujar al asignarle un Player.
	var p := H.make_player(H.flat_floor_map(), null)
	a.target = p
	a.tick()
	r.append_array([a.visible, a.anim])
	a.target = n
	a.tick()
	r.append(a.visible)
	for x in [a, n, p]:
		x.free()
	if r != [false, -1, true, 0, false]:
		return "resultado: %s" % str(r)
	return true


# e) Dirección.
func test_direccion() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var a := PlayerAnimator.new()
	a.target = p
	p.facing_left = true
	p.gsp = -3 * 256
	a.tick()
	var walk := [a.anim, a.drawn_direction()]
	p.gsp = 0
	p.pushing = true
	p.last_input = InputState.make(true, false)
	a.tick()
	var push := [a.anim, a.drawn_direction()]
	var tex_ok := a.sprite.texture == a.current_direction().textures[0]
	a.free()
	p.free()
	if walk != [1, 16]:
		return "caminar a la izquierda: %s" % str(walk)
	if push != [24, 0]:
		return "empujar a la izquierda: %s" % str(push)
	if not tex_ok:
		return "textura de la anim 24 no asignada"
	return true


func test_rotacion_por_sectores() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var r := []
	for ang in [0x00, 0x10, 0x11, 0x20, 0x40, 0xE0, 0xF0, 0xEF]:
		p.ground_angle = ang
		r.append(PlayerAnimator.rotation_sector_for(p, 1))
	p.ground_angle = 0xE0
	p.rolling = true
	r.append(PlayerAnimator.rotation_sector_for(p, 7))
	p.rolling = false
	p.grounded = false
	r.append(PlayerAnimator.rotation_sector_for(p, 1))
	p.free()
	# A285: en el aire sin bola caminar sigue girando (loc_126A4 no mira grounded).
	if r != [0, 0, 1, 1, 2, 7, 0, 7, 0, 7]:
		return "sectores: %s" % str(r)
	return true


# Auditoría A10, hallazgo 5: tick() aplica el giro al sprite, que gira
# alrededor del hotspot (offset = -hotspot). A23: el hotspot se aparta del
# centro 6 px hacia los pies (radio 19 + 1 - pie 14 de la anim 1), girados con el
# sprite. A27: el giro es fluido (rotation_angle, en unidades de 256) y a 45° los
# pies bajan además 0,51 px (slope_drop_for): (0, 6.51) a 45° y 315° da (-5, 5)
# y (5, 5); a 90° no hay ajuste y queda (-6, 0).
func test_rotacion_aplicada_al_sprite() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	var a := PlayerAnimator.new()
	a.target = p
	p.gsp = 3 * 256
	var r := []
	for ang in [0x20, 0x40, 0xE0, 0x00]:
		p.ground_angle = ang
		a.tick()
		var hs: Vector2i = a.current_direction().hotspots[a.frame]
		# rotation_degrees pasa por radianes: 315 vuelve como 314.99997.
		r.append([a.anim, a.rotation_angle, roundi(a.sprite.rotation_degrees),
			a.sprite.position, a.sprite.offset == Vector2(-hs.x, -hs.y)])
	a.free()
	p.free()
	var expected := [
		[1, 0x20, 45, Vector2(-5, 5), true],
		[1, 0x40, 90, Vector2(-6, 0), true],
		[1, 0xE0, 315, Vector2(5, 5), true],
		[1, 0, 0, Vector2(0, 6), true],
	]
	if r != expected:
		return "rotación: %s" % str(r)
	return true


# f) Solo dibujo: el replay da lo mismo con y sin animador.
func _trace(with_animator: bool) -> Array:
	var script: ReplayInput = REPLAY_TEST.new()._script()
	var p := H.make_player(H.flat_floor_map(), script)
	# El animador viene en player.tscn; «sin él» = quitarlo de la instancia.
	var a: PlayerAnimator = p.get_node("Animator")
	if not with_animator:
		p.remove_child(a)
		a.free()
		a = null
	var out := PackedInt64Array()
	var anims := {}
	for i in 200:
		p.step()
		if a != null:
			a.tick()
			anims[a.anim] = true
		out.append_array([p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, int(p.facing_left), int(p.grounded), int(p.rolling)])
	p.free()
	return [out, anims]


func test_solo_dibujo_replay() -> Variant:
	var without: Array = _trace(false)
	var with_a: Array = _trace(true)
	if without[0].size() != 1600:
		return "traza incompleta"
	if without[0] != with_a[0]:
		return "el animador cambió la física"
	var anims: Dictionary = with_a[1]
	if not (anims.has(1) and anims.has(7)):
		return "el replay debería pasar por caminar y saltar: %s" % str(anims.keys())
	return true


# g) Dos jugadores, cada uno con su animador.
func test_dos_jugadores() -> Variant:
	var map := H.flat_floor_map()
	var root := (Engine.get_main_loop() as SceneTree).root
	var pa := H.make_player(map, H.hold(true, false, 10))
	var pb := H.make_player(map, H.hold(false, true, 10))
	pb.set_pixel_position(300, 140)
	# Cada jugador trae su animador de player.tscn.
	var aa: PlayerAnimator = pa.get_node("Animator")
	var ab: PlayerAnimator = pb.get_node("Animator")
	root.add_child(pa)
	root.add_child(pb)
	for i in 10:
		pa.step()
		pb.step()
		aa.tick()
		ab.tick()
	var r := [
		aa.global_position == Vector2(pa.pixel_x(), pa.pixel_y()),
		ab.global_position == Vector2(pb.pixel_x(), pb.pixel_y()),
		aa.drawn_direction(), ab.drawn_direction(), aa.anim, ab.anim,
	]
	# Un animador suelto (no hijo) que cambia de target en tiempo de ejecución.
	var free_a := PlayerAnimator.new()
	root.add_child(free_a)
	free_a.target = pa
	free_a.tick()
	r.append(free_a.global_position == Vector2(pa.pixel_x(), pa.pixel_y()))
	free_a.target = pb
	free_a.tick()
	r.append(free_a.global_position == Vector2(pb.pixel_x(), pb.pixel_y()))
	for n in [pa, pb, free_a]:
		n.free()
	if r != [true, true, 0, 16, 1, 1, true, true]:
		return "resultado: %s" % str(r)
	return true
