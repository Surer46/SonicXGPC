extends RefCounted
## Bloque A47: subpasos de colisión a alta velocidad para evitar que Sonic
## atraviese paredes o suelos delgados (> SUBSTEP_MAX_PX por tick).

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a3_terreno.gd")


## Mapa sintético con suelo plano en y = 160 (filas 10..15) y una pared delgada
## de 6 px (x = 202..207, columna 12 columnas 10..15) en las filas 4..9.
static func _thin_wall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(32, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 10, 32, 6, full)
	var wall := TileCollision.new()
	for c in range(10, 16):
		wall.heights[c] = 16
	for r in 16:
		wall.widths[r] = 6
	wall.angle = 0
	var wall_id := m.add_tile(wall)
	for cy in range(4, 10):
		m.set_cell(LevelCollisionMap.Layer.A, 12, cy, wall_id)
		m.set_cell(LevelCollisionMap.Layer.B, 12, cy, wall_id)
	return m


## Mapa sintético con una barra horizontal delgada de 6 px (y = 160..165, fila 10
## filas 0..5) con aire arriba y abajo, para pruebas verticales contra suelo y techo.
static func _thin_slab_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(16, 20)
	var slab := TileCollision.new()
	for c in 16:
		slab.heights[c] = -6
	for r in range(0, 6):
		slab.widths[r] = 16
	slab.angle = 0
	var slab_id := m.add_tile(slab)
	for cx in range(2, 14):
		m.set_cell(LevelCollisionMap.Layer.A, cx, 10, slab_id)
		m.set_cell(LevelCollisionMap.Layer.B, cx, 10, slab_id)
	return m


# --- Casos de cruce: aire horizontal (real), diagonal (real), suelo/bola/vertical (sintéticos) ---

## Caso real de la sonda en Acto 1: capa A, (3491, 2088) hacia la derecha a
## 12 px/tick contra pared de 5 px en x = 3515..3519. Antes de A47 la cruzaba.
func test_aire_horizontal_real_no_atraviesa_pared() -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var p := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 20), 3491 << 8, 2088 << 8, 12 * 256, 0)
	p.collision_layer_index = LevelCollisionMap.Layer.A
	for f in range(1, 16):
		p.step()
		if p.pixel_x() > 3519:
			var px := p.pixel_x()
			p.free()
			return "atravesó la pared real [3515..3519] en tick %d (x=%d)" % [f, px]
	p.free()
	return true


## Caso real de la sonda en Acto 1: capa A, (2320, 2347) en diagonal (-16, +16)
## contra el suelo en y = 2385..2627. Antes de A47 lo cruzaba.
func test_diagonal_real_no_atraviesa_suelo() -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var p := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 20), 2320 << 8, 2347 << 8, -16 * 256, 16 * 256)
	p.collision_layer_index = LevelCollisionMap.Layer.A
	var landed := false
	for f in range(1, 21):
		p.step()
		if p.grounded:
			landed = true
			break
		if p.pixel_y() > 2627:
			var py := p.pixel_y()
			p.free()
			return "atravesó el suelo real [2385..2627] en tick %d (y=%d)" % [f, py]
	p.free()
	if not landed:
		return "no aterrizó en el suelo real"
	return true


## Suelo a alta velocidad (mapa sintético: en la sonda de Acto 1 no hubo CRUZA en
## suelo): pared de 6 px en x = 202..207 a 16 px/tick.
func test_suelo_no_atraviesa_pared_delgada() -> Variant:
	var m := _thin_wall_map()
	var p := H.make_player(m, H.hold(true, false, 15))
	# Posición elegida para que un solo paso de 16 px salte de x+10=199 a x+10=215.
	p.set_pixel_position(189, 140)
	p.gsp = 16 * 256
	p.xsp = p.gsp
	for f in range(1, 11):
		p.step()
		if p.pixel_x() > 207:
			var px := p.pixel_x()
			p.free()
			return "en suelo atravesó pared [202..207] en tick %d (x=%d)" % [f, px]
	var stopped := p.pushing and p.pixel_x() < 202
	p.free()
	if not stopped:
		return "no se detuvo frente a la pared"
	return true


## En bola a alta velocidad (mapa sintético: en la sonda de Acto 1 no hubo CRUZA en
## bola): pared de 6 px en x = 202..207 a 16 px/tick.
func test_bola_no_atraviesa_pared_delgada() -> Variant:
	var m := _thin_wall_map()
	var p := H.make_player(m, ReplayInput.new().add(InputState.new(), 15))
	p.set_pixel_position(189, 145)
	p.rolling = true
	p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	p.gsp = 16 * 256
	p.xsp = p.gsp
	for f in range(1, 11):
		p.step()
		if p.pixel_x() > 207:
			var px := p.pixel_x()
			p.free()
			return "en bola atravesó pared [202..207] en tick %d (x=%d)" % [f, px]
	var stopped := p.gsp == 0 and p.pixel_x() < 202
	p.free()
	if not stopped:
		return "en bola no se detuvo frente a la pared"
	return true


## Vertical a alta velocidad contra techo delgado de 6 px (mapa sintético: en la
## sonda de Acto 1 no hubo CRUZA vertical): sube a -15.75 px/tick (sin salto de
## botón, como tras un resorte) contra y = 160..165.
func test_vertical_techo_no_atraviesa_losa_delgada() -> Variant:
	var m := _thin_slab_map()
	# Cabeza en y - 14: y = 183 -> cabeza en 169; un paso de -15.75 lleva la cabeza a 153 (salta 160..165).
	var p := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 15), 120 << 8, 183 << 8, 0, -C.UP_VEL_CAP)
	p.jumping = false
	for f in range(1, 11):
		p.step()
		if p.pixel_y() < 160:
			var py := p.pixel_y()
			p.free()
			return "atravesó techo delgado [160..165] en tick %d (y=%d)" % [f, py]
	p.free()
	return true


# --- Invariantes bajo y sobre el umbral ---

## Bajo el umbral (<= SUBSTEP_MAX_PX): posición tras N ticks idéntica a la del
## motor sin cambios (valores fijados antes de aplicar A47).
func test_bajo_umbral_identico_a_antes() -> Variant:
	var m := H.flat_floor_map()
	var p1 := H.make_player(m, H.hold(true, false, 60))
	p1.set_pixel_position(64, 140)
	p1.gsp = 1536
	for _i in 60:
		p1.step()
	var r1 := [p1.x_sub, p1.y_sub, p1.gsp, p1.xsp, p1.ysp, p1.ground_angle, p1.grounded]
	p1.free()
	if r1 != [108544, 35840, 1536, 1536, 0, 0, true]:
		return "suelo 6 px/tick cambió: %s" % str(r1)

	var p2 := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 40), 64 << 8, 40 << 8, 1792, -512)
	for _i in 30:
		p2.step()
	var r2 := [p2.x_sub, p2.y_sub, p2.gsp, p2.xsp, p2.ysp, p2.ground_angle, p2.grounded]
	p2.free()
	if r2 != [57699, 19240, 0, 1309, 1168, 0, false]:
		return "aire 7 px/tick cambió: %s" % str(r2)
	return true


## Por encima del umbral, en terreno libre, la distancia por tick es exacta
## (no gana ni pierde velocidad ni subpíxeles).
func test_sobre_umbral_distancia_exacta_en_terreno_libre() -> Variant:
	var m := H.flat_floor_map()
	for spd in [3073, 4096]:
		var p := H.make_player(m, H.hold(true, false, 15))
		p.set_pixel_position(64, 140)
		p.gsp = spd
		p.xsp = spd
		var x0 := p.x_sub
		for _i in 10:
			p.step()
		var dx := p.x_sub - x0
		p.free()
		if dx != spd * 10:
			return "suelo libre spd=%d: avanzó %d, esperado %d" % [spd, dx, spd * 10]

	# Aire libre con velocidad impar > SUBSTEP_MAX_PX (sin resistencia de aire: ysp >= 0).
	var pa := H.make_air_player(m, ReplayInput.new().add(InputState.new(), 5), 64 << 8, 20 << 8, 3073, 0)
	var ax0 := pa.x_sub
	var ay0 := pa.y_sub
	pa.step()
	var adx := pa.x_sub - ax0
	var ady := pa.y_sub - ay0
	var aysp := pa.ysp
	pa.free()
	if adx != 3073 or ady != 0 or aysp != C.GRAVITY:
		return "aire libre tick 1: dx=%d dy=%d ysp=%d, esperado 3073, 0, %d" % [adx, ady, aysp, C.GRAVITY]
	return true


# --- Los tres loops del Acto 1 a 8, 12 y 16 px/tick ---

static func _run_loop(m: LevelCollisionMap, sx: int, sy: int, exit_x: int, spd_px: int) -> String:
	var p := H.make_player(m, H.hold(true, false, 200))
	p.set_pixel_position(sx, sy)
	p.gsp = spd_px * 256
	var seen := {0xC0: false, 0x80: false, 0x40: false}
	var reached := false
	var detached := -1
	for f in range(1, 201):
		p.step()
		if p.grounded:
			var q := (p.ground_angle + 0x20) & 0xC0
			if seen.has(q):
				seen[q] = true
		elif detached < 0:
			detached = f
		if p.pixel_x() >= exit_x and p.grounded:
			reached = true
			break
	var end_x := p.pixel_x()
	var end_y := p.pixel_y()
	p.free()
	if not reached or detached >= 0 or not (seen[0xC0] and seen[0x80] and seen[0x40]):
		return "no completó @ %d px/tick (exit=%s det=%d seen=%s end=(%d,%d))" % [spd_px, str(reached), detached, str(seen), end_x, end_y]
	return ""


func test_tres_loops_acto1_a_8_12_16() -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var loops := [
		["Loop 1", 3400, 2216, 4000],
		["Loop 2", 5150, 1344, 5700],
		["Loop 3", 8920, 866, 9400],
	]
	for lp in loops:
		for spd in [8, 12, 16]:
			var err := _run_loop(m, lp[1], lp[2], lp[3], spd)
			if err != "":
				return "%s %s" % [lp[0], err]
	return true
