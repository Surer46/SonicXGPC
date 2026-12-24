extends RefCounted
## A51: Sonic no se hunde ni atraviesa el suelo al bajar rampas rápido (noclip).
##
## Causa: al bajar una rampa rápido y pasar a suelo plano, el desplazamiento de
## un tick deja a Sonic hundido más de GROUND_SNAP_MIN_DISTANCE (-14 px);
## _angle_pos descartaba el ajuste y en el tick siguiente _check_walls_on_ground
## lo empujaba decenas de píxeles hacia atrás por dentro del terreno.

const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a3_terreno.gd")
const C := preload("res://engine/physics_constants.gd")

const SWEEP_COL_STEP := 6
const SWEEP_MAX_BURIED := 0
const SWEEP_MAX_JUMPS := 43


## Píxel sólido para cuerpo y paredes (celda FULL con la columna de su altura).
static func _solid(m: LevelCollisionMap, layer: int, px: int, py: int) -> bool:
	var t := m.get_cell_at(layer, px, py)
	if t == null or not t.is_solid_all_sides():
		return false
	var h := t.heights[px & 15]
	var ry := py & 15
	if h > 0:
		return ry >= 16 - h
	if h < 0:
		return ry < -h
	return false


func _run_real_case(rolling_mode: bool) -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var inp := ReplayInput.new()
	inp.add(InputState.make(false, true), 40)
	inp.add(InputState.make(true, false), 60)
	var p := H.make_player(m, inp)
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.set_pixel_position(2568, 1819)
	p.grounded = true
	p.gsp = 6 * C.SUBPIXELS_PER_PIXEL
	if rolling_mode:
		p.rolling = true
		p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
		p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	var err: Variant = true
	var x_at_85 := 0
	for tick in range(1, 101):
		var px0 := p.pixel_x()
		var py0 := p.pixel_y()
		p.step()
		var px1 := p.pixel_x()
		var py1 := p.pixel_y()
		if tick == 85:
			x_at_85 = px1
		if _solid(m, p.collision_layer_index, px1, py1):
			err = "centro dentro de celda sólida en tick %d (%d, %d)" % [tick, px1, py1]
			break
		var step_dist := maxi(absi(px1 - px0), absi(py1 - py0))
		if step_dist > 20:
			err = "avanzó %d px en tick %d (%d,%d)->(%d,%d)" % [step_dist, tick, px0, py0, px1, py1]
			break
	if err is bool and x_at_85 >= 2815:
		err = "en tick 85 quedó en x=%d (esperado < 2815)" % x_at_85
	p.free()
	return err


## 1. Caso real (Acto 1, capa A): 40 ticks derecha + 60 ticks izquierda bajando
## la rampa rápido. No se hunde, no salta > 20 px/tick y en tick 85 x < 2815.
func test_rampa_rapida_no_se_hunde_ni_atraviesa() -> Variant:
	return _run_real_case(false)


## 2. El mismo caso rodando (radios 7 y 14).
func test_rampa_rapida_rodando_no_se_hunde() -> Variant:
	return _run_real_case(true)


## 3. Cambio 2: si Sonic está enterrado, _check_walls_on_ground no lo lanza en
## sentido contrario más de WALL_PUSH_OUT_MAX_PX (14 px); una pared normal sí se
## corrige como siempre.
func test_pared_enterrado_no_lanza_hacia_atras() -> Variant:
	# Mapa lleno de sólido: cualquier sensor de pared ve penetración profunda (> 14 px).
	var m := LevelCollisionMap.create(32, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 0, 32, 16, full)
	var p := H.make_player(m, ReplayInput.new())
	p.grounded = true
	p.ground_angle = 0

	# Moviéndose hacia la izquierda enterrado: sin tope xsp quedaría muy positivo.
	p.set_pixel_position(160, 128)
	p.gsp = -1024
	p.xsp = -1024
	p.ysp = 0
	PlayerTerrain.check_walls_on_ground(p)
	if p.xsp != 0:
		var got := p.xsp
		p.free()
		return "enterrado izq: xsp=%d (esperado 0)" % got

	# Moviéndose hacia la derecha enterrado: sin tope xsp quedaría muy negativo.
	p.set_pixel_position(160, 128)
	p.gsp = 1024
	p.xsp = 1024
	p.ysp = 0
	PlayerTerrain.check_walls_on_ground(p)
	if p.xsp != 0:
		var got := p.xsp
		p.free()
		return "enterrado der: xsp=%d (esperado 0)" % got

	# Pared normal a la derecha (penetración pequeña <= 14 px): conserva la corrección.
	var m2 := H.flat_floor_map()
	var full2 := m2.add_tile(TileCollision.make_full())
	m2.fill_rect(10, 0, 2, 10, full2)  # pared empieza en x = 160
	p.collision_map = m2
	p.set_pixel_position(148, 140)     # sensor der en 148 + 4 + 10 = 162 -> d = -3
	p.gsp = 4 * C.SUBPIXELS_PER_PIXEL
	p.xsp = 4 * C.SUBPIXELS_PER_PIXEL
	p.ysp = 0
	PlayerTerrain.check_walls_on_ground(p)
	var xsp_norm := p.xsp
	p.free()
	if xsp_norm != 1 * C.SUBPIXELS_PER_PIXEL:
		return "pared normal der: xsp=%d (esperado 256)" % xsp_norm
	return true


## 4. Barrido en Acto 1 y Acto 2 (capas A y B), columnas de 16 px de 6 en 6
## sobre celdas con dos celdas libres encima, gsp 12/14/16 px/tick en ambos
## sentidos durante 60 ticks.
func test_barrido_actos_sin_hundirse() -> Variant:
	var m1 := T.act1()
	var m2 := T.act2()
	if m1 == null or m2 == null:
		return "act1.json o act2.json no cargó"
	var maps: Array[LevelCollisionMap] = [m1, m2]
	var speeds := [12, 14, 16]
	var dirs := [1, -1]
	var buried_runs := 0
	var jump_runs := 0
	var inp_r := H.hold(true, false, 60)
	var inp_l := H.hold(false, true, 60)
	var p := H.make_player(m1, inp_r)
	for m in maps:
		p.collision_map = m
		for layer in [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]:
			for cx in range(0, m.width_cells, SWEEP_COL_STEP):
				for cy in range(2, m.height_cells):
					var cell: TileCollision = m.get_cell(layer, cx, cy)
					if cell == null or cell.heights[8] <= 0:
						continue
					if m.get_cell(layer, cx, cy - 1) != null or m.get_cell(layer, cx, cy - 2) != null:
						continue
					var sx := cx * C.TILE_SIZE + 8
					var sy := cy * C.TILE_SIZE + C.TILE_SIZE - cell.heights[8] - 1 - C.SONIC_HEIGHT_RADIUS
					if _solid(m, layer, sx, sy):
						continue
					var ang: int = cell.angle if cell.angle != C.FLAGGED_ANGLE else 0
					for spd in speeds:
						for dir in dirs:
							var inp: ReplayInput = inp_r if dir > 0 else inp_l
							inp.reset()
							p.input_source = inp
							p.collision_layer_index = layer
							p.set_pixel_position(sx, sy)
							p.grounded = true
							p.rolling = false
							p.jumping = false
							p.rolljumping = false
							p.ducking = false
							p.spindash = false
							p.pushing = false
							p.on_object = false
							p.move_lock = 0
							p.width_radius = C.SONIC_WIDTH_RADIUS
							p.height_radius = C.SONIC_HEIGHT_RADIUS
							p.ground_angle = ang
							p.gsp = spd * C.SUBPIXELS_PER_PIXEL * dir
							PlayerGround.traction(p)
							p.fell_out = false
							var had_buried := false
							var had_jump := false
							for _t in 60:
								var px0 := p.pixel_x()
								var py0 := p.pixel_y()
								p.step()
								if p.fell_out:
									break
								var px1 := p.pixel_x()
								var py1 := p.pixel_y()
								if p.grounded and _solid(m, p.collision_layer_index, px1, py1):
									had_buried = true
								if maxi(absi(px1 - px0), absi(py1 - py0)) > 20:
									had_jump = true
								if had_buried and had_jump:
									break
							if had_buried:
								buried_runs += 1
							if had_jump:
								jump_runs += 1
	p.free()
	if buried_runs > SWEEP_MAX_BURIED or jump_runs > SWEEP_MAX_JUMPS:
		return "barrido: buried=%d (max %d), jump=%d (max %d)" % [buried_runs, SWEEP_MAX_BURIED, jump_runs, SWEEP_MAX_JUMPS]
	return true
