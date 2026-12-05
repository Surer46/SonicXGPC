extends RefCounted
## Varias instancias, determinismo de replays y fuentes de entrada.

const H := preload("res://engine/tests/helpers.gd")


func test_dos_instancias_no_comparten_estado() -> Variant:
	var map := H.flat_floor_map()
	var a := H.make_player(map, H.hold(true, false, 10))
	var b := H.make_player(map, H.hold(false, true, 10))
	var c := H.make_player(map, null)
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(a)
	root.add_child(b)
	root.add_child(c)
	for i in 10:
		a.step()
		b.step()
		c.step()
	# a: 12*10 = 120; b: -120; c: 0. x: 16384 + 660, 16384 - 660, 16384.
	var r := [a.gsp, b.gsp, c.gsp, a.x_sub, b.x_sub, c.x_sub]
	a.free()
	b.free()
	c.free()
	if r != [120, -120, 0, 17044, 15724, 16384]:
		return "estado: %s" % str(r)
	return true


func _script() -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(false, true), 90)
	r.add(InputState.make(), 15)
	r.add(InputState.make(true, false), 40)
	r.add(InputState.make(false, true, false, false, true, true), 1)
	r.add(InputState.make(false, true, false, false, false, true), 30)
	r.add(InputState.make(true, true), 5)
	return r


func _trace() -> PackedInt64Array:
	var p := H.make_player(H.flat_floor_map(), _script())
	var out := PackedInt64Array()
	for i in 200:
		p.step()
		out.append(p.x_sub)
		out.append(p.y_sub)
		out.append(p.gsp)
	p.free()
	return out


func test_replay_determinista() -> Variant:
	var t1 := _trace()
	var t2 := _trace()
	if t1.size() != 600:
		return "traza incompleta: %d valores" % t1.size()
	if t1 != t2:
		return "las dos corridas difieren"
	return true


func test_replay_neutro_al_terminar() -> Variant:
	var r := ReplayInput.new().add(InputState.make(false, true), 2)
	r.poll()
	r.poll()
	var s := r.poll()
	if not s.equals(InputState.new()) or not r.is_finished():
		return "después de la lista debe ser neutro"
	return true


func test_cambiar_fuente_en_tiempo_de_ejecucion() -> Variant:
	var p := H.make_player(H.flat_floor_map(), H.hold(true, false, 5))
	for i in 5:
		p.step()
	p.input_source = H.hold(false, true, 1)
	p.step()
	var g := p.gsp
	p.free()
	# 5 frames: 60. Luego izquierda: 60 - 128 = -68 <= 0 -> quirk -128.
	if g != -128:
		return "gsp %d, esperado -128" % g
	return true


func test_human_input_flanco_de_salto() -> Variant:
	var h := HumanInput.new()
	Input.action_press(&"jump")
	var s1 := h.poll()
	var s2 := h.poll()
	Input.action_release(&"jump")
	var s3 := h.poll()
	Input.action_press(&"jump")
	var s4 := h.poll()
	Input.action_release(&"jump")
	if not (s1.jump_pressed and s1.jump_held):
		return "tick 1 debe tener flanco"
	if s2.jump_pressed or not s2.jump_held:
		return "tick 2 sin flanco, sostenido"
	if s3.jump_pressed or s3.jump_held:
		return "tick 3 suelto"
	if not s4.jump_pressed:
		return "tick 4 debe tener flanco nuevo"
	return true
