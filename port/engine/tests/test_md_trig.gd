extends RefCounted
## Trigonometría entera (MdTrig). Valores esperados escritos a mano: la mayoría
## son trunc(256 * sin(a * 360 / 256)) y se indican las cuentas; la rareza
## -117 sale del binario original (ver md_trig.gd y la entrega A2).


func test_seno_entradas_fijas() -> Variant:
	# a -> grados = a * 1.40625; esperado = trunc(256 * sin(grados)).
	#   0 ->   0°:  0
	#   8 ->  11.25°: 256 * 0.19509 = 49.94 -> 49
	#  16 ->  22.5°: 256 * 0.38268 = 97.97 -> 97
	#  32 ->  45°:   256 * 0.70711 = 181.02 -> 181
	#  48 ->  67.5°: 256 * 0.92388 = 236.51 -> 236
	#  64 ->  90°:   256
	#  96 -> 135°:   181
	# 128 -> 180°:   0
	# 160 -> 225°:  -181
	# 192 -> 270°:  -256
	# 224 -> 315°:  -181
	# 240 -> 337.5°: -97
	# 147 y 237: -117 (dato del original; la fórmula daría -115).
	var cases := {0: 0, 8: 49, 16: 97, 32: 181, 48: 236, 64: 256, 96: 181, 128: 0,
		160: -181, 192: -256, 224: -181, 240: -97, 147: -117, 237: -117}
	for a in cases:
		if MdTrig.sin_md(a) != cases[a]:
			return "sin(%d) = %d, esperado %d" % [a, MdTrig.sin_md(a), cases[a]]
	return true


func test_coseno_y_enmascarado() -> Variant:
	# cos(a) = sin(a + 64): cos 0 = 256, cos 64 = 0, cos 128 = -256, cos 192 = 0,
	# cos 0xE0 = sin 0x20 = 181, cos 0xF0 = sin 0x30 = 236. sin(256 + 32) = sin 32 = 181.
	var got := [MdTrig.cos_md(0), MdTrig.cos_md(64), MdTrig.cos_md(128), MdTrig.cos_md(192),
		MdTrig.cos_md(0xE0), MdTrig.cos_md(0xF0), MdTrig.sin_md(288)]
	if got != [256, 0, -256, 0, 181, 236, 181]:
		return "cos: %s" % str(got)
	return true


func test_calc_angle_ejes_y_diagonales() -> Variant:
	# Y hacia abajo, sentido horario: derecha 0, abajo 0x40, izquierda 0x80,
	# arriba 0xC0. Diagonales a 45°: abajo-derecha 0x20, arriba-derecha 0xE0,
	# abajo-izquierda 0x60, arriba-izquierda 0xA0. (0, 0) da 0x40 (CalcAngle).
	var cases := [
		[256, 0, 0], [0, 256, 64], [-256, 0, 128], [0, -256, 192],
		[256, 256, 32], [256, -256, 224], [-256, 256, 96], [-256, -256, 160],
		[0, 0, 64],
	]
	for c in cases:
		var a := MdTrig.calc_angle(c[0], c[1])
		if a != c[2]:
			return "calc_angle(%d, %d) = %d, esperado %d" % [c[0], c[1], a, c[2]]
	return true


func test_calc_angle_no_depende_de_la_escala() -> Variant:
	# Los ejes con cualquier magnitud: (1, 0) y (5000, 0) -> 0; (0, -1) -> 192.
	if MdTrig.calc_angle(1, 0) != 0 or MdTrig.calc_angle(5000, 0) != 0:
		return "eje derecho"
	if MdTrig.calc_angle(0, -1) != 192 or MdTrig.calc_angle(0, -4096) != 192:
		return "eje arriba"
	return true
