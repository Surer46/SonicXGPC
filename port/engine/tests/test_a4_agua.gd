extends RefCounted
## Bloque A4: física bajo el agua (Sonic_Water, valores de Sonic 2/3 en todos
## los actos) y la cuenta de aire (Obj0A).
##
## Todos los esperados son literales calculados a mano (ver la entrega A4,
## "Cálculos a mano"). Orden de cada tick: WaterLevel.update y después
## Player.step (modo, cambiadores de capa, Sonic_Water, Obj0A).
## Valores usados en las cuentas (s2.asm): gravedad $38 = 56 fuera del agua y
## $38 - $28 = 16 dentro; aceleración 6, tope $300 = 768, salto $380 = 896,
## tope al soltar -$200 = -512, fricción al rodar 3; la entrada hace
## asr x_vel 1 vez e y_vel 2 veces; la salida asl y_vel con tope -$1000.

const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a3_terreno.gd")
const A3 := preload("res://engine/tests/test_a3_modos.gd")


static func _empty_map() -> LevelCollisionMap:
	return LevelCollisionMap.create(64, 64)


## Jugador en el aire en (200, 100) px sobre un mapa vacío, con agua en w.
static func _air_player(wl: WaterLevel, xsp: int, ysp: int) -> Player:
	var p := H.make_air_player(_empty_map(), ReplayInput.new().add(InputState.new(), 10), 200 * 256, 100 * 256, xsp, ysp)
	p.water_level = wl
	return p


# --- Salpicadura ---------------------------------------------------------------

func test_entrada_bajando() -> Variant:
	# y 100 px + 1001 sub = 103 px > 100: entra. ysp 1001 + 56 = 1057.
	# xsp 1001 >> 1 = 500; ysp 1057 >> 2 = 264. Aire: ResumeMusic deja 30 y
	# Obj0A descuenta el primer segundo en el mismo frame (temporizador 0): 29.
	var wl := WaterLevel.create(100)
	var p := _air_player(wl, 1001, 1001)
	var splashes := []
	p.water_splash.connect(func(e: bool) -> void: splashes.append(e))
	H.step_level(wl, [p])
	var got := [p.underwater, p.xsp, p.ysp, p.air_left, splashes]
	p.free()
	if got != [true, 500, 264, 29, [true]]:
		return "entrada: %s, esperado [true, 500, 264, 29, [true]]" % str(got)
	return true


func test_entrada_subiendo() -> Variant:
	# Sin jumping (no hay tope al soltar). y 25600 - 2001 = 23599 (92 px) > 50.
	# ysp -2001 + 56 = -1945; -1945 >> 2 = -487; xsp -1001 >> 1 = -501.
	var wl := WaterLevel.create(50)
	var p := _air_player(wl, -1001, -2001)
	p.jumping = false
	H.step_level(wl, [p])
	var got := [p.underwater, p.xsp, p.ysp]
	p.free()
	if got != [true, -501, -487]:
		return "entrada hacia arriba: %s, esperado [true, -501, -487]" % str(got)
	return true


func test_salida_sin_tope() -> Variant:
	# Ya bajo el agua: y 25600 - 1000 = 24600 (96 px) <= 98: sale.
	# ysp -1000 + 16 = -984; asl: -1968 (> -4096, sin tope).
	var wl := WaterLevel.create(98)
	var p := _air_player(wl, 0, -1000)
	p.jumping = false
	p.underwater = true
	p.air_left = 7
	var splashes := []
	p.water_splash.connect(func(e: bool) -> void: splashes.append(e))
	H.step_level(wl, [p])
	var got := [p.underwater, p.ysp, p.air_left, splashes]
	p.free()
	if got != [false, -1968, 30, [false]]:
		return "salida: %s, esperado [false, -1968, 30, [false]]" % str(got)
	return true


func test_salida_con_tope() -> Variant:
	# ysp -3000 + 16 = -2984; asl: -5968 <= -4096 -> -4096.
	var wl := WaterLevel.create(98)
	var p := _air_player(wl, 0, -3000)
	p.jumping = false
	p.underwater = true
	H.step_level(wl, [p])
	var got := [p.underwater, p.ysp]
	p.free()
	if got != [false, -4096]:
		return "salida con tope: %s, esperado [false, -4096]" % str(got)
	return true


# --- Caminar, saltar y rodar sumergido ------------------------------------------------

func test_caminar_sumergido_desde_0() -> Variant:
	# Agua en y 0, jugador en y 140: el frame 1 (quieto) entra. Desde el frame
	# 2 a la derecha: gsp = 6 (f - 1); llega a 768 en el frame 129. Frame 201
	# sin input: fricción 6 -> 762.
	var wl := WaterLevel.create(0)
	var input := ReplayInput.new().add(InputState.new(), 1)
	input.add(InputState.make(false, true), 199)
	input.add(InputState.new(), 1)
	var p := H.make_water_player(H.flat_floor_map(), input, wl)
	var at := {}
	var top := -1
	for f in range(1, 202):
		H.step_level(wl, [p])
		if f in [2, 11, 128, 129, 200, 201]:
			at[f] = p.gsp
		if top < 0 and p.gsp == 768:
			top = f
	p.free()
	var got := [top, at[2], at[11], at[128], at[129], at[200], at[201]]
	if got != [129, 6, 60, 762, 768, 768, 762]:
		return "tope, gsp en 2/11/128/129/200/201: %s, esperado [129, 6, 60, 762, 768, 768, 762]" % str(got)
	return true


func test_salto_sumergido() -> Variant:
	# Frame 1 quieto (entra). Salto pulsado en el frame 2, sostenido en 3 y 4,
	# suelto desde el 5. ysp: 2 -> -896; 3 -> -880; 4 -> -864; 5: -864 < -512
	# y suelto -> -512, + 16 = -496; 6 -> -480; 7 -> -464.
	var wl := WaterLevel.create(0)
	var input := ReplayInput.new().add(InputState.new(), 1)
	input.add(InputState.make(false, false, false, false, true, true), 1)
	input.add(InputState.make(false, false, false, false, false, true), 2)
	input.add(InputState.new(), 10)
	var p := H.make_water_player(H.flat_floor_map(), input, wl)
	var ys := []
	for f in range(1, 8):
		H.step_level(wl, [p])
		if f >= 2:
			ys.append(p.ysp)
	var still := p.underwater
	p.free()
	if ys != [-896, -880, -864, -496, -480, -464]:
		return "ysp frames 2..7: %s, esperado [-896, -880, -864, -496, -480, -464]" % str(ys)
	if not still:
		return "salió del agua"
	return true


func test_rodar_sumergido() -> Variant:
	# Rodando ya bajo el agua, gsp 2000, sin input: fricción 3 por frame.
	var wl := WaterLevel.create(0)
	var p := H.make_water_player(H.flat_floor_map(), ReplayInput.new().add(InputState.new(), 100), wl)
	p.set_pixel_position(64, 145)
	p.width_radius = 7
	p.height_radius = 14
	p.rolling = true
	p.underwater = true
	p.gsp = 2000
	var at := {}
	for f in range(1, 101):
		H.step_level(wl, [p])
		if f in [1, 10, 100]:
			at[f] = p.gsp
	p.free()
	var got := [at[1], at[10], at[100]]
	if got != [1997, 1970, 1700]:
		return "gsp en 1/10/100: %s, esperado [1997, 1970, 1700]" % str(got)
	return true


# --- Aire --------------------------------------------------------------------------

## Registra en qué frame (1..) se emite cada señal de aire.
static func _record(p: Player) -> Dictionary:
	var rec := {"warn": [], "num": [], "drown": []}
	p.air_warning.connect(func() -> void: rec["warn"].append(p.frame_count + 1))
	p.air_countdown.connect(func(n: int) -> void: rec["num"].append([p.frame_count + 1, n]))
	p.drowned.connect(func() -> void: rec["drown"].append(p.frame_count + 1))
	return rec


func test_aire_avisos_numeros_y_ahogo() -> Variant:
	# Entra en el frame 1 (E = 1); el contador descuenta en E, E+60, ...
	# Avisos con aire 25/20/15: frames 301, 601, 901. Números 5..0 con aire
	# 12/10/8/6/4/2 antes de descontar: 1081, 1201, 1321, 1441, 1561, 1681.
	# Aire 0 -> préstamo en el frame 1801: se ahoga. 120 frames después
	# (frame 1921) muere: y = 140*256 + 16*(0+1+..+118) = 35840 + 112336.
	var wl := WaterLevel.create(0)
	var p := H.make_water_player(H.flat_floor_map(), ReplayInput.new().add(InputState.new(), 2000), wl)
	var rec := _record(p)
	var at_drown := []
	var dead_at := -1
	var at_1920 := false
	for f in range(1, 1931):
		H.step_level(wl, [p])
		if f == 1801:
			at_drown = [p.drowning, p.air_left, p.xsp, p.ysp, p.gsp, p.grounded]
		if f == 1920:
			at_1920 = p.dead
		if dead_at < 0 and p.dead:
			dead_at = f
			if [p.y_sub, p.ysp] != [148176, 1904]:
				p.free()
				return "al morir y_sub, ysp: %s, esperado [148176, 1904]" % str([p.y_sub, p.ysp])
	p.free()
	if rec["warn"] != [301, 601, 901]:
		return "avisos %s, esperado [301, 601, 901]" % str(rec["warn"])
	var nums := [[1081, 5], [1201, 4], [1321, 3], [1441, 2], [1561, 1], [1681, 0]]
	if rec["num"] != nums:
		return "números %s, esperado %s" % [str(rec["num"]), str(nums)]
	if rec["drown"] != [1801]:
		return "ahogo %s, esperado [1801]" % str(rec["drown"])
	if at_drown != [true, 30, 0, 0, 0, false]:
		return "estado al ahogarse %s, esperado [true, 30, 0, 0, 0, false]" % str(at_drown)
	if at_1920 or dead_at != 1921:
		return "muere en %d (vivo en 1920: %s), esperado 1921" % [dead_at, str(not at_1920)]
	return true


func test_aire_salir_un_frame_antes_reinicia() -> Variant:
	# Aire 0 desde el frame 1741. En el frame 1800 el agua baja a y 500
	# (set_target instantáneo antes del update): sale, aire 30, sin ahogo.
	var wl := WaterLevel.create(0)
	var p := H.make_water_player(H.flat_floor_map(), ReplayInput.new().add(InputState.new(), 2000), wl)
	var rec := _record(p)
	var air_1799 := -1
	var at_1800 := []
	for f in range(1, 2001):
		if f == 1800:
			wl.set_target(500)
		H.step_level(wl, [p])
		if f == 1799:
			air_1799 = p.air_left
		if f == 1800:
			at_1800 = [p.underwater, p.air_left]
	var fin := [p.drowning, p.dead, p.air_left]
	p.free()
	if air_1799 != 0:
		return "aire en 1799: %d, esperado 0" % air_1799
	if at_1800 != [false, 30]:
		return "frame 1800 (bajo el agua, aire): %s, esperado [false, 30]" % str(at_1800)
	if rec["drown"] != [] or fin != [false, false, 30]:
		return "se ahogó: %s / %s" % [str(rec["drown"]), str(fin)]
	return true


# --- Dos jugadores en un mismo WaterLevel --------------------------------------------

func test_dos_jugadores_un_agua() -> Variant:
	# Suelo plano (superficie y 160) y una meseta de y 64 desde x 1280.
	# Agua en y 100: A en (64, 140) queda dentro desde el frame 1; B en
	# (1500, 44), fuera. Ambos a la derecha 30 frames.
	# A: frame 1 con valores normales (12), después 6: 12 + 6*29 = 186.
	# B: 12*30 = 360. Aire: A 29 (descontó en el frame 1), B 30.
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(80, 4, 48, 6, full)
	var wl := WaterLevel.create(100)
	var a := H.make_water_player(m, H.hold(true, false, 30), wl)
	var b := H.make_water_player(m, H.hold(true, false, 30), wl)
	b.set_pixel_position(1500, 44)
	H.step_level(wl, [a, b], 30)
	var got := [a.underwater, a.gsp, a.air_left, b.underwater, b.gsp, b.air_left]
	a.free()
	b.free()
	if got != [true, 186, 29, false, 360, 30]:
		return "A (agua, gsp, aire), B: %s, esperado [true, 186, 29, false, 360, 30]" % str(got)
	return true


# --- Final Fall acto 1, datos reales ----------------------------------------------------

## Acueducto inferior: hueco de las celdas cx 91..92 (x 1456..1487) bajo el
## techo de la fila y 3088, que da a la fosa cx 86..98 (x 1376..1583) libre
## desde y 3136 hasta el fondo del mapa. Agua de water.json: y 3138.
## Inicio x 1472, y 3110, quieto en el aire, capa A.
## Caída: tras 16 frames y_sub sube 56*(0+..+15) = 6720 (3136 px); el frame
## 17 suma 896 -> 7616 (3139 px > 3138): entra; ysp 896+56 = 952 -> 238.
## Frames 18..60: 43 frames con ysp 238, 254, .., 910 (suma 24682);
## y_sub = 796160 + 7616 + 24682 = 828458 (3236 px); ysp = 926.
static func _ff_player(wl: WaterLevel) -> Player:
	var p := H.make_air_player(T.act1(), ReplayInput.new().add(InputState.new(), 60), 1472 * 256, 3110 * 256, 0, 0)
	p.jumping = false
	p.water_level = wl
	return p


static func _ff_run() -> Dictionary:
	var wl := WaterLevel.load_json(9)
	var p := _ff_player(wl)
	var r := {"enter": -1, "enter_ysp": 0, "hash": 0, "bad": ""}
	var h := 0
	for f in range(1, 61):
		H.step_level(wl, [p])
		h = A3._hash_step(h, p)
		h = (h * 31 + (1 if p.underwater else 0)) % A3.M
		if r["enter"] < 0 and p.underwater:
			r["enter"] = f
			r["enter_ysp"] = p.ysp
		if r["bad"] == "" and A3._solid_px(p.collision_map, p.collision_layer_index, p.pixel_x(), p.pixel_y()):
			r["bad"] = "frame %d: centro dentro del terreno en (%d, %d)" % [f, p.pixel_x(), p.pixel_y()]
	r["hash"] = h
	r["fin"] = [p.x_sub, p.y_sub, p.ysp, p.grounded, wl.level_y]
	p.free()
	return r


func test_final_fall_cae_al_agua() -> Variant:
	if T.act1() == null:
		return "act1.json no cargó"
	var r := _ff_run()
	if r["bad"] != "":
		return r["bad"]
	if [r["enter"], r["enter_ysp"]] != [17, 238]:
		return "entra en %s, esperado [17, 238]" % str([r["enter"], r["enter_ysp"]])
	if r["fin"] != [1472 * 256, 828458, 926, false, 3138]:
		return "frame 60: %s, esperado [376832, 828458, 926, false, 3138]" % str(r["fin"])
	return true


func test_final_fall_determinista() -> Variant:
	if T.act1() == null:
		return "act1.json no cargó"
	var a: int = _ff_run()["hash"]
	var b: int = _ff_run()["hash"]
	if a != b:
		return "hashes distintos: %d / %d" % [a, b]
	return true
