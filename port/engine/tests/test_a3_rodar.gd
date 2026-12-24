extends RefCounted
## Bloque A3: rodar (Sonic_Roll, Sonic_RollSpeed), salto rodando
## (Sonic_ChgJumpDir: rolljump), spindash (Sonic_CheckSpindash,
## Sonic_UpdateSpindash), aterrizaje en el techo (Sonic_HitCeiling) y límite
## izquierdo (Sonic_LevelBound). Valores calculados a mano (entrega A3).

const H := preload("res://engine/tests/helpers.gd")


func _fail(p: Player, msg: String) -> String:
	p.free()
	return msg


static func _down(frames: int) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(false, false, false, true), frames)


# --- Rodar ----------------------------------------------------------------------

func test_rodar_en_plano_y_frame_de_desenrollar() -> Variant:
	# Frame 1 (Obj01_MdNormal): Sonic_Move sin izquierda/derecha aplica la
	# fricción de caminar (12): 1024 - 12 = 1012; Sonic_Roll (|gsp| >= $80 y
	# abajo) empieza a rodar: y += 5 (37120); x = 16384 + 1012 = 17396.
	# Desde el frame 2 (Obj01_MdRoll): fricción de rodar 6 por frame: gsp_n = 1012 - 6 (n - 1). n = 50: 718; n = 169: 4.
	# n = 170: 4 - 6 < 0 -> 0 -> desenrolla (y -= 5: 35840).
	var p := H.make_player(H.flat_floor_map(), _down(170))
	p.gsp = 1024
	p.step()
	var r1 := [p.rolling, p.gsp, p.y_sub, p.x_sub]
	if r1 != [true, 1012, 37120, 17396]:
		return _fail(p, "frame 1: %s, esperado [true, 1012, 37120, 17396]" % str(r1))
	p.step()
	if [p.gsp, p.x_sub] != [1006, 18402]:
		return _fail(p, "frame 2: %s, esperado [1006, 18402]" % str([p.gsp, p.x_sub]))
	for n in range(3, 170):
		p.step()
		if not p.rolling or p.gsp != 1012 - 6 * (n - 1):
			return _fail(p, "frame %d: %s" % [n, str([p.rolling, p.gsp])])
		if n == 50 and p.gsp != 718:
			return _fail(p, "frame 50: gsp %d" % p.gsp)
	if p.gsp != 4:
		return _fail(p, "frame 169: gsp %d, esperado 4" % p.gsp)
	p.step()
	var r := [p.rolling, p.gsp, p.y_sub, p.height_radius]
	p.free()
	if r != [false, 0, 35840, 19]:
		return "frame 170: %s, esperado [false, 0, 35840, 19]" % str(r)
	return true


static func _ramp_player(px: int, gsp: int, frames: int) -> Player:
	var p := H.make_player(H.ramp_22_map(), _down(frames))
	p.set_pixel_position(px, (255 - (px + 9) / 2) - 20)
	p.ground_angle = 0xF0
	p.gsp = gsp
	return p


func test_rodar_cuesta_abajo() -> Variant:
	# Rampa 0xF0 (sin = -97). Bajando a la izquierda (gsp < 0).
	# Frame 1 (todavía caminando): Sonic_SlopeResist (-97 * 32) >> 8 = -13
	# (asr: piso) -> -1037; fricción de caminar +12 -> -1025; empieza a rodar.
	# Frames 2+: Sonic_RollRepel (-97 * 80) >> 8 = -31 (a favor del movimiento:
	# fuerza completa); fricción de rodar +6 -> -25 por frame -> frame 20: -1025 - 25 * 19 = -1500.
	var p := _ramp_player(400, -1024, 20)
	p.step()
	if [p.rolling, p.gsp] != [true, -1025]:
		return _fail(p, "frame 1: %s, esperado [true, -1025]" % str([p.rolling, p.gsp]))
	for n in range(2, 21):
		p.step()
		if not p.grounded or p.gsp != -1025 - 25 * (n - 1):
			return _fail(p, "frame %d: %s" % [n, str([p.grounded, p.gsp, p.pixel_x()])])
	p.free()
	return true


func test_rodar_cuesta_arriba() -> Variant:
	# Subiendo a la derecha (gsp > 0, seno < 0).
	# Frame 1 (caminando): SlopeResist -13, fricción -12 -> 999; rueda.
	# Frames 2+: RollRepel en contra del movimiento: -31 asr 2 = -8;
	# fricción -6 -> -14 por frame.
	# Frame 20: 999 - 14 * 19 = 733.
	var p := _ramp_player(150, 1024, 20)
	p.step()
	if [p.rolling, p.gsp] != [true, 999]:
		return _fail(p, "frame 1: %s, esperado [true, 999]" % str([p.rolling, p.gsp]))
	for n in range(2, 21):
		p.step()
		if not p.grounded or p.gsp != 999 - 14 * (n - 1):
			return _fail(p, "frame %d: %s" % [n, str([p.grounded, p.gsp, p.pixel_x()])])
	p.free()
	return true


# --- Salto rodando ----------------------------------------------------------------

static func _rolljump_input(left: bool, right: bool) -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(false, false, false, true), 1)
	r.add(InputState.make(left, right, false, false, true, true), 1)
	r.add(InputState.make(left, right, false, false, false, true), 8)
	return r


func test_salto_rodando_ignora_izquierda_derecha() -> Variant:
	# Frame 1: rueda (gsp 1012). Frame 2: salta desde rodando: ysp = -1664
	# (Sonic_Jump: $680), xsp = 1012, rolljumping. El frame del salto no se
	# mueve (Sonic_Jump: addq.l #4,sp).
	# Frames 3..10: Sonic_ChgJumpDir sale de inmediato (rolljump) -> xsp fijo.
	# x_10 = 17396 + 1012 * 8 = 25492.
	var out := []
	for dir in [[true, false], [false, true]]:
		var p := H.make_player(H.flat_floor_map(), _rolljump_input(dir[0], dir[1]))
		p.gsp = 1024
		p.step()
		p.step()
		var r2 := [p.grounded, p.rolljumping, p.xsp, p.ysp]
		if r2 != [false, true, 1012, -1664]:
			return _fail(p, "frame 2 %s: %s" % [str(dir), str(r2)])
		for n in range(3, 11):
			p.step()
			if p.xsp != 1012:
				return _fail(p, "frame %d %s: xsp %d" % [n, str(dir), p.xsp])
		out.append(p.x_sub)
		p.free()
	if out != [25492, 25492]:
		return "x frame 10: %s, esperado [25492, 25492]" % str(out)
	return true


func test_salto_normal_si_cambia_xsp() -> Variant:
	# Control: salto sin rodar con izquierda sostenida: Sonic_ChgJumpDir resta
	# la aceleración del aire (24) cada frame -> xsp baja.
	var p := H.make_player(H.flat_floor_map(), H.jump_input(10, 10, false, true))
	p.gsp = 1024
	p.step()
	var x1 := p.xsp
	p.step()
	var r := [p.rolljumping, p.xsp < x1]
	p.free()
	if r != [false, true]:
		return "salto normal: %s" % str(r)
	return true


# --- Spindash -------------------------------------------------------------------

## Frame 1: abajo (agacharse). Frame 2: abajo + salto (empieza el spindash).
## charges frames de abajo + salto; luego idle frames de solo abajo; luego suelta.
static func _spindash_input(charges: int, idle := 0) -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(false, false, false, true), 1)
	r.add(InputState.make(false, false, false, true, true, true), 1)
	for i in charges:
		r.add(InputState.make(false, false, false, true), 1)
		r.add(InputState.make(false, false, false, true, true, true), 1)
	if idle > 0:
		r.add(InputState.make(false, false, false, true), idle)
	r.add(InputState.new(), 2)
	return r


func _spindash_release(charges: int, idle: int) -> Array:
	# Sonic_UpdateSpindash al soltar: gsp = 0x800 + 0x80 * (counter >> 8)
	# (SpindashSpeeds), rueda (y += 5) y no se mueve ese frame.
	var p := H.make_player(H.flat_floor_map(), _spindash_input(charges, idle))
	var frames := 2 + 2 * charges + idle + 1
	var counter := -1
	for f in frames:
		p.step()
		if f == frames - 2:
			counter = p.spindash_counter
	var r := [counter, p.spindash, p.rolling, p.gsp, p.x_sub, p.y_sub]
	p.free()
	return r


func test_spindash_sin_cargas() -> Variant:
	var r := _spindash_release(0, 0)
	if r != [0, false, true, 2048, 16384, 37120]:
		return "0 cargas: %s, esperado [0, false, true, 2048, 16384, 37120]" % str(r)
	return true


func test_spindash_una_carga() -> Variant:
	# counter 0 -> +0x200 = 512 -> gsp 2048 + 128 * 2 = 2304.
	var r := _spindash_release(1, 0)
	if r != [512, false, true, 2304, 16384, 37120]:
		return "1 carga: %s" % str(r)
	return true


func test_spindash_varias_cargas_con_tope() -> Variant:
	# Cada carga: c -= c >> 5, luego += 512, tope 2048:
	# 512, 1008, 1489, 1955, 2048 -> gsp 2048 + 128 * 8 = 3072.
	var r := _spindash_release(5, 0)
	if r != [2048, false, true, 3072, 16384, 37120]:
		return "5 cargas: %s" % str(r)
	return true


func test_spindash_decae() -> Variant:
	# 1 carga (512) y 10 frames sin presionar: c -= c >> 5 cada frame:
	# 496, 481, 466, 452, 438, 425, 412, 400, 388, 376 -> gsp 2048 + 128 = 2176.
	# El frame de soltar no decae (Sonic_UpdateSpindash sale antes).
	var r := _spindash_release(1, 10)
	if r != [376, false, true, 2176, 16384, 37120]:
		return "decaimiento: %s" % str(r)
	return true


# --- Aterrizaje en el techo -------------------------------------------------------

func test_aterriza_en_el_techo() -> Variant:
	# Techo a 45° (ángulo 0xA0) que baja hacia la derecha; el sensor derecho
	# (x 207) lo toca en y 96. Sube a ysp -1024 (+56 de gravedad por frame);
	# Sonic_HitCeiling con (0xA0 + 0x20) & 0x40 != 0: aterriza con gsp = ysp,
	# negado si el ángulo es negativo como byte (tst.b; bpl): ysp del frame 6 =
	# -1024 + 6 * 56 = -688 -> gsp 688. Radios de pie 19/9. La geometría tiene
	# que ser de verdad empinada: un techo plano no se toma como pared (A257).
	var m := H.flat_floor_map()
	var t := TileCollision.new()
	for i in 16:
		t.heights[i] = -(i + 1)
		t.widths[i] = 16 - i
	t.angle = 0xA0
	var slope := m.add_tile(t)
	var full := m.add_tile(TileCollision.make_full())
	for col in range(8, 17):
		var row := col - 7
		m.fill_rect(col, row, 1, 1, slope)
		m.fill_rect(col, 0, 1, row, full)
	var p := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 6), 200 * 256, 33280, 0, -1024)
	for f in range(1, 6):
		p.step()
		if p.grounded:
			return _fail(p, "frame %d: aterrizó antes" % f)
	p.step()
	var r := [p.grounded, p.ground_angle, p.gsp, p.y_sub, p.height_radius, p.width_radius, p.rolling]
	p.free()
	if r != [true, 0xA0, 688, 26952, 19, 9, false]:
		return "frame 6: %s, esperado [true, 160, 688, 26952, 19, 9, false]" % str(r)
	return true


# --- Límite del nivel -------------------------------------------------------------

func test_limite_izquierdo() -> Variant:
	# Sonic_LevelBound: x nuevo = x + xsp; si < left + 16 -> x = left + 16,
	# xsp = gsp = 0. Con left = 0: 16 px = 4096 subpíxeles.
	var p := H.make_player(H.flat_floor_map(), H.hold(false, true, 30))
	p.set_pixel_position(20, 140)
	p.gsp = -1536
	for f in 30:
		p.step()
		if [p.x_sub, p.gsp, p.xsp] != [4096, 0, 0] and f > 0:
			return _fail(p, "frame %d: %s" % [f + 1, str([p.x_sub, p.gsp, p.xsp])])
		if f == 0 and [p.x_sub, p.gsp] != [4096, 0]:
			return _fail(p, "frame 1: %s, esperado [4096, 0]" % str([p.x_sub, p.gsp]))
	p.free()
	return true
