extends RefCounted
## Movimiento en suelo plano. Valores esperados calculados a mano (ver
## entregas/entrega-2026-12-04-A1.md); NO se leen de PhysicsConstants.

const H := preload("res://engine/tests/helpers.gd")


func _player(source: InputSource) -> Player:
	return H.make_player(H.flat_floor_map(), source)


func test_aceleracion_desde_reposo() -> Variant:
	var p := _player(H.hold(true, false, 300))
	var expected := {1: 12, 2: 24, 10: 120, 127: 1524, 128: 1536, 129: 1536, 200: 1536}
	for f in range(1, 201):
		p.step()
		if p.gsp > 1536:
			p.free()
			return "frame %d: gsp %d supera la velocidad máxima" % [f, p.gsp]
		if expected.has(f) and p.gsp != expected[f]:
			var got := p.gsp
			p.free()
			return "frame %d: gsp %d, esperado %d" % [f, got, expected[f]]
	p.free()
	return true


func test_llega_a_vmax_exacto_en_frame_128() -> Variant:
	var p := _player(H.hold(true, false, 200))
	for f in 127:
		p.step()
	var before := p.gsp
	p.step()
	var at := p.gsp
	p.free()
	if before != 1524 or at != 1536:
		return "frame 127: %d (esperado 1524), frame 128: %d (esperado 1536)" % [before, at]
	return true


func test_friccion_desde_vmax() -> Variant:
	var p := _player(null)
	p.gsp = 1536
	var expected := {1: 1524, 2: 1512, 64: 768, 127: 12, 128: 0, 129: 0, 300: 0}
	for f in range(1, 301):
		p.step()
		if p.gsp < 0:
			p.free()
			return "frame %d: gsp cambió de signo (%d)" % [f, p.gsp]
		if expected.has(f) and p.gsp != expected[f]:
			var got := p.gsp
			p.free()
			return "frame %d: gsp %d, esperado %d" % [f, got, expected[f]]
	p.free()
	return true


func test_frenado_desde_vmax() -> Variant:
	var p := _player(H.hold(false, true, 20))
	p.gsp = 1536
	# Frames 1..11: 1536 - 128*f. Frame 12: 128 - 128 = 0. En Sonic 2
	# (s2.asm, Sonic_TurnLeft: sub.w d4,d0 / bcc.s) el salto a -0x80 solo ocurre
	# si la resta pide préstamo (resultado < 0); exactamente 0 se queda en 0.
	# Frames 13, 14: aceleración normal desde 0 hacia la izquierda (-12, -24).
	var expected: Array[int] = [1408, 1280, 1152, 1024, 896, 768, 640, 512, 384, 256, 128, 0, -12, -24]
	for i in expected.size():
		p.step()
		if p.gsp != expected[i]:
			var got := p.gsp
			p.free()
			return "frame %d: gsp %d, esperado %d" % [i + 1, got, expected[i]]
	p.free()
	return true


func test_frenado_simetrico_hacia_la_derecha() -> Variant:
	var p := _player(H.hold(true, false, 20))
	p.gsp = -1536
	for i in 11:
		p.step()
	var f11 := p.gsp
	p.step()
	var f12 := p.gsp
	p.step()
	var f13 := p.gsp
	p.free()
	if f11 != -128 or f12 != 128 or f13 != 140:
		return "f11=%d (-128) f12=%d (128) f13=%d (140)" % [f11, f12, f13]
	return true


func test_posicion_acumulada() -> Variant:
	var p := _player(H.hold(true, false, 200))
	# x inicial = 64 px = 16384 subpx. Tras N frames: 16384 + 12*N*(N+1)/2.
	var expected := {1: 16396, 2: 16420, 10: 17044, 128: 115456, 130: 118528}
	for f in range(1, 131):
		p.step()
		if expected.has(f) and p.x_sub != expected[f]:
			var got := p.x_sub
			p.free()
			return "frame %d: x_sub %d, esperado %d" % [f, got, expected[f]]
	var px := p.pixel_x()
	var node_x := p.position.x
	p.free()
	# 118528 / 256 = 463 px (piso).
	if px != 463 or node_x != 463.0:
		return "pixel_x %d / position.x %s, esperado 463" % [px, node_x]
	return true


func test_izquierda_y_derecha_a_la_vez() -> Variant:
	# Con ambas direcciones, se aplican izquierda y luego derecha (SPG): desde
	# reposo, -12 y luego +128 (frenado + quirk: -12+128 = 116 >= 0 -> 128).
	var p := _player(ReplayInput.new().add(InputState.make(true, true), 1))
	p.step()
	var g := p.gsp
	p.free()
	if g != 128:
		return "gsp %d, esperado 128" % g
	return true
