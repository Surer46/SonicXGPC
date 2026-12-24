extends RefCounted
## A199 (T191): el ariete con pinchos no arrastra, empuja ni frena a Sonic
## cuando bajo sus pies hay suelo fijo del terreno a la altura en que está
## apoyado. Sobre el ariete al aire sigue arrastrándolo (y A181 lo corta en la
## pared) y los pinchos siguen dañando.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")

const D1 := C.SPIKED_RAM_WIDTH_PIXELS + C.SPIKED_RAM_SOLID_EXTRA_W
const D3 := C.SPIKED_RAM_Y_RADIUS + C.SPIKED_RAM_SOLID_EXTRA_D3
const CYCLE_TICKS := 515
const RAM_Y := 760
## Suelo plano justo a la altura de la cara superior del ariete (760 - 17 = 743).
const FLAT_GROUND_ROW := 46 # 46 * 16 = 736 (con ram.y = 753 -> top_y = 736)
const FLAT_RAM_Y := FLAT_GROUND_ROW * C.TILE_SIZE + D3


static func _floor_dist(map: LevelCollisionMap, layer: int, sy: int, sx: int) -> int:
	var ang := [0]
	return TileSensor.find_floor(map, layer, true, sy, sx, C.TILE_SIZE, false, true, ang)


## Busca una X del lado sin pinchos, dentro del alcance del ariete, donde ambos
## pies del jugador descansen sobre suelo fijo plano a la altura del ariete
## (dist == -1) o cerca (-2..0). Devuelve -1 si no hay ninguna.
static func _find_fixed_ground_x(lv: Level, ram: SpikedRam) -> int:
	var top_y := ram.y - D3
	var reach := C.SPIKED_RAM_AMPLITUDE + D1
	var half_w := C.SONIC_WIDTH_RADIUS
	var start_d := half_w + 1
	for d in range(start_d, reach):
		var sx := ram.spawn_x - ram.spike_side * d
		var dr := _floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, top_y, sx + half_w)
		var dl := _floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, top_y, sx - half_w)
		if dr == -1 and dl == -1:
			return sx
	return -1


## Escena real de Final Fall 1 y 2: para cada ariete que tiene suelo fijo a su
## altura del lado sin pinchos, Sonic quieto encima no cambia de X ni cae en un
## ciclo entero (515 ticks).
func test_suelo_fijo_no_arrastra_en_escenas_reales() -> Variant:
	var checked := 0
	for path in ["res://levels/final_fall/act_1/final_fall_1.tscn", "res://levels/final_fall/act_2/final_fall_2.tscn"]:
		var inp := ReplayInput.new()
		inp.add(InputState.make(false, false), CYCLE_TICKS + 10)
		var sc: Node2D = load(path).instantiate()
		if not sc.setup(Vector2i(520, 240), true, inp):
			sc.free()
			return "no se armó %s" % path
		var lv: Level = sc.level
		var p: Player = sc.player
		for ram: SpikedRam in lv.spiked_rams:
			var sx := _find_fixed_ground_x(lv, ram)
			if sx < 0:
				continue
			checked += 1
			var py := ram.y - D3 - C.SONIC_HEIGHT_RADIUS
			p.set_pixel_position(sx, py)
			p.xsp = 0
			p.ysp = 0
			p.gsp = 0
			p.grounded = true
			p.on_object = false
			p.standing_on = null
			p.ground_angle = 0
			p.dead = false
			p.hurt = false
			p.pushing = false
			ram.reset_spawn()
			ram.loaded = true
			lv.camera.reset_to_target()
			for i in CYCLE_TICKS:
				ram.step(lv)
				if p.pixel_x() != sx:
					var msg := "%s ram (%d,%d) tick %d: jugador se movió de %d a %d sobre suelo fijo" % [
						path, ram.spawn_x, ram.y, i + 1, sx, p.pixel_x()]
					sc.free()
					return msg
				if not p.grounded:
					var msg := "%s ram (%d,%d) tick %d: jugador perdió grounded sobre suelo fijo" % [
						path, ram.spawn_x, ram.y, i + 1]
					sc.free()
					return msg
				if absi(p.pixel_y() - py) > 0:
					var msg := "%s ram (%d,%d) tick %d: jugador saltó en Y de %d a %d" % [
						path, ram.spawn_x, ram.y, i + 1, py, p.pixel_y()]
					sc.free()
					return msg
				if p.pushing:
					var msg := "%s ram (%d,%d) tick %d: jugador quedó empujando sobre suelo fijo" % [
						path, ram.spawn_x, ram.y, i + 1]
					sc.free()
					return msg
		sc.free()
	if checked == 0:
		return "ningún ariete de Final Fall 1/2 tenía suelo fijo plano a su altura"
	return true


## Escena real de Final Fall 1 y 2: los arietes al aire (sin suelo fijo bajo
## los pies durante el recorrido) siguen arrastrando a Sonic.
func test_ariete_al_aire_si_arrastra_en_escenas_reales() -> Variant:
	var checked := 0
	for path in ["res://levels/final_fall/act_1/final_fall_1.tscn", "res://levels/final_fall/act_2/final_fall_2.tscn"]:
		var sc: Node2D = load(path).instantiate()
		if not sc.setup(Vector2i(520, 240), false):
			sc.free()
			return "no se armó %s" % path
		var lv: Level = sc.level
		for ram: SpikedRam in lv.spiked_rams:
			var top_y := ram.y - D3
			ram.reset_spawn()
			ram.angle_tenths = C.SPIKED_RAM_QUARTER_TENTHS
			ram.x = ram.spawn_x + SpikedRam.cos_offset(ram.angle_tenths, ram.phase_sign)
			ram.loaded = true
			# Comprueba que en el punto medio del recorrido no hay suelo fijo a la altura de los pies.
			var dr := _floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, top_y, ram.x + C.SONIC_WIDTH_RADIUS)
			var dl := _floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, top_y, ram.x - C.SONIC_WIDTH_RADIUS)
			if mini(dr, dl) <= 0 and mini(dr, dl) >= C.GROUND_SNAP_MIN_DISTANCE:
				continue
			var p := lv.add_player(ReplayInput.new(), ram.x, top_y - C.SONIC_HEIGHT_RADIUS)
			p.grounded = true
			p.on_object = true
			p.standing_on = ram
			p.ysp = 0
			p.xsp = 0
			p.gsp = 0
			ram.set_standing(p, true)
			var x0 := p.pixel_x()
			var moved := 0
			var blocked := false
			for _i in 60:
				ram.step(lv)
				var px := p.pixel_x()
				var sy := p.pixel_y() + p.height_radius
				var d_min := mini(
					_floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, sy, px + p.width_radius),
					_floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, sy, px - p.width_radius)
				)
				if p.wall_room(1) <= 0 or p.wall_room(-1) <= 0 or (d_min <= 0 and d_min >= C.GROUND_SNAP_MIN_DISTANCE):
					blocked = true
					break
				moved = maxi(moved, absi(px - x0))
			if blocked:
				continue
			checked += 1
			if moved == 0:
				var msg := "%s ram (%d,%d): no arrastró al jugador al aire" % [path, ram.spawn_x, ram.y]
				sc.free()
				return msg
		sc.free()
	if checked < 2:
		return "solo se probaron %d arietes al aire en Final Fall 1/2" % checked
	return true


## Los pinchos siguen dañando aunque el jugador esté apoyado en suelo fijo.
func test_pinchos_siguen_danando_sobre_suelo_fijo() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(64, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, FLAT_GROUND_ROW, 64, 64 - FLAT_GROUND_ROW, full)
	lv.load_map(m)
	# Active 67: pinchos a la derecha; oscila en [400 - 40, 400 + 40] = [360, 440].
	var ram := SpikedRam.create(1, "Active 67", 400, FLAT_RAM_Y, "spiked_ram_right")
	ram.loaded = true
	lv.set_objects([], [], [], [], [], [], [], [], [ram])
	# Jugador sobre el suelo fijo justo fuera del borde derecho inicial (360 + 68 = 428).
	var p := lv.add_player(ReplayInput.new(), 440, FLAT_GROUND_ROW * C.TILE_SIZE - C.SONIC_HEIGHT_RADIUS)
	p.grounded = true
	p.rings = 5
	var hurt := false
	for _i in CYCLE_TICKS:
		ram.step(lv)
		if p.hurt or p.rings < 5 or p.dead:
			hurt = true
			break
	lv.free()
	if not hurt:
		return "los pinchos no dañaron al jugador apoyado sobre suelo fijo"
	return true


## Al caminar desde el suelo fijo hasta el aire encima del ariete (sin pinchos),
## Sonic no salta en Y, no pierde grounded y al salir del suelo sí es arrastrado.
func test_transicion_suelo_a_ariete_sin_salto() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(64, 64)
	var full := m.add_tile(TileCollision.make_full())
	# Suelo fijo solo a la izquierda (x < 400); a la derecha es aire.
	m.fill_rect(0, FLAT_GROUND_ROW, 25, 64 - FLAT_GROUND_ROW, full)
	lv.load_map(m)
	var ram := SpikedRam.create(1, "Active 67", 420, FLAT_RAM_Y, "spiked_ram_right")
	ram.loaded = true
	lv.set_objects([], [], [], [], [], [], [], [], [ram])
	# Empieza sobre suelo fijo encima del ariete (x = 385, pies en 736).
	var y0 := FLAT_GROUND_ROW * C.TILE_SIZE - C.SONIC_HEIGHT_RADIUS
	var inp := ReplayInput.new().add(InputState.make(false, true), 25).add(InputState.make(false, false), 120)
	var p := lv.add_player(inp, 385, y0)
	p.grounded = true
	var dragged_on_ground := false
	var dragged_in_air := false
	var start_x_air := -999
	for i in 140:
		var prev_x := p.pixel_x()
		var prev_ram := ram.x
		ram.step(lv)
		if i == 0 and p.pixel_x() != prev_x and ram.x != prev_ram:
			dragged_on_ground = true
		p.step()
		if absi(p.pixel_y() - y0) > 1:
			var py := p.pixel_y()
			lv.free()
			return "tick %d: salto vertical al pasar de suelo a ariete (y=%d, esperado %d)" % [i + 1, py, y0]
		if not p.grounded:
			lv.free()
			return "tick %d: perdió grounded al pasar de suelo a ariete" % (i + 1)
		if i >= 25 and p.pixel_x() - p.width_radius >= 400:
			if start_x_air == -999:
				start_x_air = p.pixel_x()
			elif p.pixel_x() != start_x_air:
				dragged_in_air = true
	lv.free()
	if dragged_on_ground:
		return "el ariete arrastró al jugador mientras aún estaba en suelo fijo"
	if not dragged_in_air:
		return "el ariete no arrastró al jugador tras salir del suelo fijo"
	return true
