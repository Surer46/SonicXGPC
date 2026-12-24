extends RefCounted
## Bloque A15: arietes con pinchos (SpikedRam: Active 67 / Active 69, G4) y
## Knux Rocks (G222) de Final Fall.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _make_level() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	# Suelo sólido en y = 800..1023.
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	lv.set_objects([], [], [])
	return lv


static func _player_on(lv: Level, px: int, py: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), px, py)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


## 1a) Arietes: en 515 ticks (360 / 0.7 ~= 514.3) la X vuelve a su valor inicial
## +-1 px, recorre exactamente [A-40, A+39] durante los 515 ticks y coincide con
## int(A +- Cos(B) * 40) de Fusion en los ticks 1, 129 y 257 para Active 67 y 69.
func test_spiked_ram_oscilacion_515_ticks() -> Variant:
	var lv := _make_level()
	var ram_r := SpikedRam.create(1, "Active 67", 400, 760, "spiked_ram_right")
	var ram_l := SpikedRam.create(2, "Active 69", 400, 760, "spiked_ram_left")
	var x0_r := ram_r.x
	var x0_l := ram_l.x
	var max_dist_r := 0
	var max_dist_l := 0
	var min_x_r := 1 << 30
	var max_x_r := -(1 << 30)
	var min_x_l := 1 << 30
	var max_x_l := -(1 << 30)
	var checkpoints := {1: [360, 439], 129: [400, 399], 257: [439, 360]}
	for i in 515:
		ram_r.step(lv)
		ram_l.step(lv)
		var tick := i + 1
		if checkpoints.has(tick):
			var want: Array = checkpoints[tick]
			if [ram_r.x, ram_l.x] != want:
				var got := [ram_r.x, ram_l.x]
				lv.free()
				return "tick %d (A=400): obtenido %s, esperado %s" % [tick, str(got), str(want)]
		var off_r := ram_r.x - ram_r.spawn_x
		var off_l := ram_l.x - ram_l.spawn_x
		if absi(off_r) > max_dist_r:
			max_dist_r = absi(off_r)
		if absi(off_l) > max_dist_l:
			max_dist_l = absi(off_l)
		if ram_r.x < min_x_r:
			min_x_r = ram_r.x
		if ram_r.x > max_x_r:
			max_x_r = ram_r.x
		if ram_l.x < min_x_l:
			min_x_l = ram_l.x
		if ram_l.x > max_x_l:
			max_x_l = ram_l.x
		# Con suelo (>> 12), floor(v) + floor(-v) es 0 si v es entero y -1 si no.
		var sum := off_r + off_l
		if sum != 0 and sum != -1:
			lv.free()
			return "fase opuesta rota en tick %d: %d vs %d" % [tick, off_r, off_l]
	var end_diff_r := absi(ram_r.x - x0_r)
	var end_diff_l := absi(ram_l.x - x0_l)
	lv.free()
	if max_dist_r > C.SPIKED_RAM_AMPLITUDE or max_dist_l > C.SPIKED_RAM_AMPLITUDE:
		return "amplitud excedida: r=%d l=%d" % [max_dist_r, max_dist_l]
	if min_x_r != 360 or max_x_r != 439 or min_x_l != 360 or max_x_l != 439:
		return "recorrido esperado [360, 439], obtenido r=[%d, %d] l=[%d, %d]" % [min_x_r, max_x_r, min_x_l, max_x_l]
	if end_diff_r > 1 or end_diff_l > 1:
		return "retorno tras 515 ticks > 1 px: diff_r=%d diff_l=%d" % [end_diff_r, end_diff_l]
	return true


## 1b) Daño solo por el lado de los pinchos (#71 Active 67 derecha, #72 Active 69
## izquierda), bloqueo sin daño por el lado opuesto y sin daño durante invulnerabilidad.
func test_spiked_ram_dano_lado_e_invulnerabilidad() -> Variant:
	var lv := _make_level()
	var ram_r := SpikedRam.create(10, "Active 67", 400, 780, "spiked_ram_right")
	# Active 67 empieza en x = 360 (pinchos a la derecha: borde derecho en 360 + 68 = 428).
	var p := _player_on(lv, 420, 780)
	p.rings = 5
	ram_r.step(lv)
	if not p.hurt or p.invulnerable_time != C.INVULNERABLE_TIME or p.rings != 0:
		var st := [p.hurt, p.invulnerable_time, p.rings]
		lv.free()
		return "Active 67 no dañó por el lado derecho (pinchos): %s" % str(st)

	# Invulnerable: vuelve a tocar el lado de los pinchos -> no recibe daño.
	p.hurt = false
	p.rings = 3
	p.set_pixel_position(ram_r.x + 60, 780)
	ram_r.step(lv)
	if p.hurt or p.rings != 3:
		var st_inv := [p.hurt, p.rings, p.invulnerable_time]
		lv.free()
		return "dañó durante invulnerabilidad: %s" % str(st_inv)

	# Lado opuesto (izquierdo de Active 67): sólido, sin daño.
	p.invulnerable_time = 0
	p.set_pixel_position(ram_r.x - 60, 780)
	ram_r.step(lv)
	if p.hurt or p.rings != 3:
		var st_back := [p.hurt, p.rings]
		lv.free()
		return "Active 67 dañó por el lado sin pinchos: %s" % str(st_back)

	# Active 69 (pinchos a la izquierda): daña por la izquierda, no por la derecha.
	var ram_l := SpikedRam.create(11, "Active 69", 700, 780, "spiked_ram_left")
	p.set_pixel_position(ram_l.x + 60, 780)
	ram_l.step(lv)
	if p.hurt or p.rings != 3:
		lv.free()
		return "Active 69 dañó por el lado derecho (sin pinchos)"
	p.set_pixel_position(ram_l.x - 60, 780)
	ram_l.step(lv)
	var ok_l := p.hurt and p.rings == 0
	lv.free()
	if not ok_l:
		return "Active 69 no dañó por el lado izquierdo (pinchos)"
	return true


## 1c) Dos jugadores (regla 6c): uno toca el lado de los pinchos y recibe daño;
## el otro toca el lado opuesto y queda ileso.
func test_spiked_ram_dos_jugadores_independientes() -> Variant:
	var lv := _make_level()
	var ram_r := SpikedRam.create(20, "Active 67", 400, 780, "spiked_ram_right")
	var p1 := _player_on(lv, ram_r.x + 60, 780)
	var p2 := _player_on(lv, ram_r.x - 60, 780)
	p1.rings = 4
	p2.rings = 4
	ram_r.step(lv)
	var state := [p1.hurt, p1.rings, p2.hurt, p2.rings]
	lv.free()
	if state != [true, 0, false, 4]:
		return "dos jugadores en ariete: %s (esperado [true, 0, false, 4])" % str(state)
	return true


## 2a) Knux Rocks: Sonic (A != 2) no la rompe y queda bloqueado como SolidObject.
func test_knux_rock_solida_para_sonic() -> Variant:
	var lv := _make_level()
	var rock := KnuxRock.create(30, "Knux Rocks", 400, 736)
	var p := _player_on(lv, 345, 780)
	p.xsp = 0x200
	p.gsp = 0x200
	rock.step(lv)
	var state := [rock.broken, rock.active, rock.chunks.is_empty(), p.xsp == 0, p.pixel_x() < 345, p.pushing]
	lv.free()
	if state != [false, true, true, true, true, true]:
		return "Sonic ante KnuxRock: %s" % str(state)
	return true


## 2b) Knux Rocks: Knuckles (A == 2) la rompe por el lado izquierdo (#2161), por
## el lado derecho (#2162) y desde arriba (#2163 con rebote G=-5, L=0, M=1),
## emite '39lo' y genera los 10 trozos Knux Rocks 2.
func test_knux_rock_rotura_knuckles_lados_y_arriba() -> Variant:
	# Lado izquierdo de la roca (Player_SensorRightBig, #2162).
	var lv1 := _make_level()
	var r1 := KnuxRock.create(31, "Knux Rocks", 400, 736)
	var sounds1: Array[String] = []
	r1.sound_requested.connect(func(n: String) -> void: sounds1.append(n))
	var k1 := _player_on(lv1, 345, 780)
	var cm1 := CharacterMoves.new()
	cm1.id = C.CHARACTER_KNUCKLES
	k1.character = cm1
	r1.step(lv1)
	var s1 := [r1.broken, not r1.active, r1.chunks.size(), sounds1, k1.ysp]
	lv1.free()
	if s1 != [true, true, 10, [C.KNUX_ROCK_BREAK_SOUND], 0]:
		return "Knuckles lado izquierdo: %s" % str(s1)

	# Lado derecho de la roca (Player_SensorLeftBig, #2161).
	var lv2 := _make_level()
	var r2 := KnuxRock.create(32, "Knux Rocks", 400, 736)
	var sounds2: Array[String] = []
	r2.sound_requested.connect(func(n: String) -> void: sounds2.append(n))
	var k2 := _player_on(lv2, 455, 780)
	var cm2 := CharacterMoves.new()
	cm2.id = C.CHARACTER_KNUCKLES
	k2.character = cm2
	r2.step(lv2)
	var s2 := [r2.broken, not r2.active, r2.chunks.size(), sounds2, k2.ysp]
	lv2.free()
	if s2 != [true, true, 10, [C.KNUX_ROCK_BREAK_SOUND], 0]:
		return "Knuckles lado derecho: %s" % str(s2)

	# Desde arriba (Player_SensorBottomBig, #2163): rebote G = -5, L = 0, M = 1.
	var lv3 := _make_level()
	var r3 := KnuxRock.create(33, "Knux Rocks", 400, 736)
	var sounds3: Array[String] = []
	r3.sound_requested.connect(func(n: String) -> void: sounds3.append(n))
	# Borde superior de la roca: 736 - 64 = 672; pies de Knuckles en 672 -> py = 653.
	var k3 := _player_on(lv3, 400, 653)
	var cm3 := CharacterMoves.new()
	cm3.id = C.CHARACTER_KNUCKLES
	k3.character = cm3
	r3.step(lv3)
	var s3 := [r3.broken, not r3.active, r3.chunks.size(), sounds3, k3.ysp, k3.grounded, k3.rolling]
	lv3.free()
	if s3 != [true, true, 10, [C.KNUX_ROCK_BREAK_SOUND], C.KNUX_ROCK_BOUNCE_Y, false, true]:
		return "Knuckles desde arriba (#2163): %s" % str(s3)
	return true


## 2c) Los 10 trozos Knux Rocks 2 caen, giran, se destruyen al pasar el borde
## inferior de la cámara + 50 (#2166) y dan exactamente el mismo resultado en
## dos corridas con la misma semilla.
static func _run_chunks_trace(seed_val: int) -> Array:
	var lv := _make_level()
	lv.rng_seed = seed_val
	var rock := KnuxRock.create(34, "Knux Rocks", 400, 736)
	var k := _player_on(lv, 345, 780)
	var cm := CharacterMoves.new()
	cm.id = C.CHARACTER_KNUCKLES
	k.character = cm
	lv.camera.reset_to_target()
	rock.step(lv)
	var trace := []
	var snap0 := []
	for ch: KnuxRock.Chunk in rock.chunks:
		snap0.append([ch.x, ch.y, ch.x_sub, ch.xsp_sub, ch.vel_a, ch.spin_b, ch.angle_c])
	trace.append(snap0)
	var snap1 := []
	var ticks_to_clear := -1
	for t in 180:
		rock.step(lv)
		if t == 0:
			for ch: KnuxRock.Chunk in rock.chunks:
				snap1.append([ch.x, ch.y, ch.x_sub, ch.vel_a, ch.spin_b, ch.angle_c])
		if t == 14:
			var snap15 := []
			for ch: KnuxRock.Chunk in rock.chunks:
				snap15.append([ch.x, ch.y, ch.vel_a, ch.angle_c])
			trace.append(snap15)
		if rock.chunks.is_empty() and ticks_to_clear == -1:
			ticks_to_clear = t + 1
			break
	trace.insert(1, snap1)
	trace.append(ticks_to_clear)
	lv.free()
	return trace


func test_knux_rock_trozos_deterministas_y_destruccion() -> Variant:
	var t1 := _run_chunks_trace(42)
	var t2 := _run_chunks_trace(42)
	if t1 != t2:
		return "trozos no deterministas con misma semilla"
	var snap0: Array = t1[0]
	var snap1: Array = t1[1]
	var ticks_to_clear: int = t1[t1.size() - 1]
	if snap0.size() != 10:
		return "cantidad inicial de trozos: %d (esperado 10)" % snap0.size()
	if ticks_to_clear <= 0:
		return "los 10 trozos no se destruyeron al salir de cámara + 50"

	# (a) Verifica snap0 contra RNG independiente (semilla 42) y orden exacto de #2164
	# más el primer paso de #2165 en el mismo tick de rotura (#2161-#2165),
	# y (b) el siguiente tick concreto de #2165 (vel_a += 1, y += vel_a / 4, angle_c, x_sub).
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var origin_x := 400 - C.KNUX_ROCK_HOTSPOT_TO_CENTER_X
	var origin_y := 736 - C.KNUX_ROCK_HOTSPOT_TO_CENTER_Y
	var want_init_y := []
	var want_snap0 := []
	var want_snap1 := []
	for off: Array in C.KNUX_ROCK_CHUNK_OFFSETS:
		var cx := origin_x + int(off[0])
		var cy := origin_y + int(off[1])
		var cx_sub := cx << C.SUBPIXEL_SHIFT
		var dir_sign := 1 if int(rng.randi() % C.KNUX_ROCK_CHUNK_DIR_COUNT) == 0 else -1
		var spd := int(rng.randi() % C.KNUX_ROCK_CHUNK_SPEED_RAND)
		var xsp_sub := dir_sign * spd * C.KNUX_ROCK_CHUNK_SPEED_UNIT
		var vel_a := -(int(rng.randi() % C.KNUX_ROCK_CHUNK_Y_VEL_RAND) + C.KNUX_ROCK_CHUNK_Y_VEL_BASE)
		var spin_b := C.KNUX_ROCK_CHUNK_SPIN_BASE + int(rng.randi() % C.KNUX_ROCK_CHUNK_SPIN_RAND)
		var angle_c := int(rng.randi() % C.KNUX_ROCK_CHUNK_ANGLE_RAND)
		want_init_y.append(cy)
		# Mismo tick de rotura (#2165 corre justo después de #2161-#2164):
		var vel_a0 := vel_a + C.KNUX_ROCK_CHUNK_Y_ACCEL
		var cy0 := cy + (vel_a0 / C.KNUX_ROCK_CHUNK_Y_DIV)
		var angle_c0 := (angle_c + spin_b) % C.KNUX_ROCK_CHUNK_ANGLE_MOD
		var cx_sub0 := cx_sub + xsp_sub
		var cx0 := cx_sub0 >> C.SUBPIXEL_SHIFT
		want_snap0.append([cx0, cy0, cx_sub0, xsp_sub, vel_a0, spin_b, angle_c0])
		# Siguiente tick de #2165:
		var vel_a1 := vel_a0 + C.KNUX_ROCK_CHUNK_Y_ACCEL
		var cy1 := cy0 + (vel_a1 / C.KNUX_ROCK_CHUNK_Y_DIV)
		var angle_c1 := (angle_c0 + spin_b) % C.KNUX_ROCK_CHUNK_ANGLE_MOD
		var cx_sub1 := cx_sub0 + xsp_sub
		var cx1 := cx_sub1 >> C.SUBPIXEL_SHIFT
		want_snap1.append([cx1, cy1, cx_sub1, vel_a1, spin_b, angle_c1])
	if snap0 != want_snap0:
		return "snap0 (#2164+#2165 mismo tick) difiere del generador independiente:\nobt=%s\nesp=%s" % [str(snap0[0]), str(want_snap0[0])]
	if snap0[0][1] == want_init_y[0]:
		return "los trozos no avanzaron en el mismo tick de rotura (#2161-#2165)"
	if snap1 != want_snap1:
		return "tick 2 (#2165) difiere del esperado:\nobt=%s\nesp=%s" % [str(snap1[0]), str(want_snap1[0])]

	# (c) Umbral exacto de #2166: y == borde inferior + 50 sigue activo; + 51 ya no.
	var lv_lim := _make_level()
	var _p_lim := _player_on(lv_lim, 345, 780)
	lv_lim.camera.reset_to_target()
	var screen_bottom: int = lv_lim.camera.cam_y + lv_lim.camera.screen_size().y
	var ch := KnuxRock.Chunk.new()
	ch.x = 400
	ch.x_sub = 400 << C.SUBPIXEL_SHIFT
	ch.xsp_sub = 0
	ch.spin_b = 1
	ch.angle_c = 10
	ch.vel_a = 3
	ch.y = screen_bottom + C.KNUX_ROCK_CHUNK_DESTROY_MARGIN - 1
	ch.step(lv_lim)
	var at_50 := [ch.y == screen_bottom + C.KNUX_ROCK_CHUNK_DESTROY_MARGIN, ch.active]
	ch.step(lv_lim)
	var at_51 := [ch.y == screen_bottom + C.KNUX_ROCK_CHUNK_DESTROY_MARGIN + 1, ch.active]
	lv_lim.free()
	if at_50 != [true, true]:
		return "umbral #2166 en bottom+50: %s (esperado [true, true])" % str(at_50)
	if at_51 != [true, false]:
		return "umbral #2166 en bottom+51: %s (esperado [true, false])" % str(at_51)
	return true


## 3a) Carga de act1.json y act2.json:
## - Acto 1: 4 Active 67 + 3 Active 69 dentro del mapa (id 6 y 7 están en y < 0,
##   descartados; total en el JSON 5+4) y 5 Knux Rocks.
## - Acto 2: 7 Active 67 + 9 Active 69 dentro del mapa y 6 Knux Rocks.
func test_carga_act1_y_act2() -> Variant:
	var r1 := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	if not r1.ok:
		return "no cargó act1.json"
	var a1_r := 0
	var a1_l := 0
	for sr: SpikedRam in r1.spiked_rams:
		if sr.spike_side > 0:
			a1_r += 1
		else:
			a1_l += 1
	if [a1_r, a1_l, r1.knux_rocks.size()] != [4, 3, 5]:
		return "Acto 1 esperado [4, 3, 5] (más 2 fuera del mapa), obtenido %s" % str([a1_r, a1_l, r1.knux_rocks.size()])

	var r2 := ObjectLoader.load_layout("res://assets/final_fall/layout/act2.json")
	if not r2.ok:
		return "no cargó act2.json"
	var a2_r := 0
	var a2_l := 0
	for sr: SpikedRam in r2.spiked_rams:
		if sr.spike_side > 0:
			a2_r += 1
		else:
			a2_l += 1
	if [a2_r, a2_l, r2.knux_rocks.size()] != [7, 9, 6]:
		return "Acto 2 esperado [7, 9, 6], obtenido %s" % str([a2_r, a2_l, r2.knux_rocks.size()])
	return true


## 3b) Integración en Level.tick() y reinicio en Level._respawn():
## los arietes oscilan, las Knux Rocks se rompen y al reaparecer ambos vuelven
## a su estado inicial.
func test_level_tick_y_respawn_a15() -> Variant:
	var lv := _make_level()
	var lp := LampPost.create(1, "Lamp Post", 300, 769)
	var ram := SpikedRam.create(2, "Active 67", 500, 760, "spiked_ram_right")
	var rock := KnuxRock.create(3, "Knux Rocks", 400, 736)
	lv.set_objects([], [], [], [], [], [], [lp], [], [ram], [rock])
	var p := _player_on(lv, 300, 780)
	var cm := CharacterMoves.new()
	cm.id = C.CHARACTER_KNUCKLES
	p.character = cm
	lv.tick()
	# Rompe la roca moviendo a Knuckles contra ella.
	p.set_pixel_position(345, 780)
	lv.tick()
	if not rock.broken or rock.chunks.size() != 10 or ram.angle_tenths == 0:
		var st := [rock.broken, rock.chunks.size(), ram.angle_tenths]
		lv.free()
		return "tick de nivel A15: %s" % str(st)
	# Muerte y reaparición en Lamp Post: reinicia ariete y roca.
	PlayerHealth.kill(p)
	var respawned := false
	for i in 240:
		lv.tick()
		if not p.dead and not p.gone:
			respawned = true
			break
	var state := [
		respawned,
		not rock.broken and rock.active and rock.chunks.is_empty(),
		ram.angle_tenths == 0 and ram.x == ram.spawn_x - C.SPIKED_RAM_AMPLITUDE,
	]
	lv.free()
	if state != [true, true, true]:
		return "respawn A15: %s" % str(state)
	return true
