extends RefCounted
## A181 (T173): el ariete con pinchos (Active 67 / Active 69) no mete en la
## pared al jugador que lleva encima. El arrastre se corta en el muro, a la
## misma distancia que caminando contra él, y el ariete sigue deslizándose por
## debajo. Sin muro, el arrastre es el de siempre, tick a tick.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")

## d3 de SolidObject.solid_always para el ariete (altura del jugador encima).
const D3 := C.SPIKED_RAM_Y_RADIUS + C.SPIKED_RAM_SOLID_EXTRA_D3
const RAM_Y := 760
const GROUND_ROW := 50
## La pared ocupa las filas 20..49: cubre el sensor de empuje de pie
## (y 732), agachado (732) y rodando (737) con el ariete en y 760.
const WALL_ROW_TOP := 20
## Ticks de un ciclo completo de oscilación (360 / 0.7 ~= 514.3).
const CYCLE_TICKS := 515


## Nivel con suelo plano y, si wall_cell >= 0, una pared de una columna de
## celdas en esa celda (x = wall_cell * 16 .. +15).
static func _make_level(wall_cell: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, GROUND_ROW, 128, 64 - GROUND_ROW, full)
	if wall_cell >= 0:
		m.fill_rect(wall_cell, WALL_ROW_TOP, 1, GROUND_ROW - WALL_ROW_TOP, full)
	lv.load_map(m)
	lv.set_objects([], [], [])
	return lv


## Jugador encima del ariete (de pie, rodando o agachado), a la altura que fija
## SolidObject: centro y = ariete.y - d3 - radio.
static func _player_on_ram(lv: Level, ram: SpikedRam, rolling := false, ducking := false) -> Player:
	var p := lv.add_player(ReplayInput.new(), ram.x, 0)
	p.grounded = true
	p.on_object = true
	p.standing_on = ram
	p.rolling = rolling
	p.ducking = ducking
	if rolling:
		p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
		p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	p.set_pixel_position(ram.x, RAM_Y - D3 - p.height_radius)
	p.ysp = 0
	p.xsp = 0
	p.gsp = 0
	ram.set_standing(p, true)
	return p


## X final de un jugador que camina contra la misma pared hasta detenerse:
## referencia de "pegado a la pared".
static func _walk_stop_x(wall_cell: int, dir: int) -> int:
	var lv := _make_level(wall_cell)
	var wall_x := wall_cell * C.TILE_SIZE
	var start_x := wall_x - 60 if dir > 0 else wall_x + C.TILE_SIZE + 60
	var src := ReplayInput.new().add(InputState.make(dir < 0, dir > 0), 150)
	var p := lv.add_player(src, start_x, GROUND_ROW * C.TILE_SIZE - C.SONIC_HEIGHT_RADIUS)
	for _i in 150:
		p.step()
	var stop := p.pixel_x()
	lv.free()
	return stop


## Ciclo completo del ariete: el jugador nunca queda dentro de la pared,
## llega a la distancia de parada al caminar y el ariete sigue moviéndose
## mientras él está detenido. Devuelve "" si todo va bien.
static func _run_wall_cycle(wall_cell: int, hazard_type: String, dir: int, rolling := false, ducking := false) -> String:
	var lv := _make_level(wall_cell)
	var ram := SpikedRam.create(1, "Active 67" if dir > 0 else "Active 69", 400, RAM_Y, hazard_type)
	lv.set_objects([], [], [], [], [], [], [], [], [ram])
	var p := _player_on_ram(lv, ram, rolling, ducking)
	var wall_x := wall_cell * C.TILE_SIZE
	var walk_stop := _walk_stop_x(wall_cell, dir)
	var prev_px := p.pixel_x()
	var prev_ram := ram.x
	var stuck_ticks := 0
	var reached := false
	var err := ""
	for i in CYCLE_TICKS:
		ram.step(lv)
		var px := p.pixel_x()
		var inside := px + p.width_radius >= wall_x if dir > 0 \
				else px - p.width_radius < wall_x + C.TILE_SIZE
		if inside:
			err = "tick %d: jugador dentro de la pared (x=%d, radio=%d, pared %d..%d)" % [
				i + 1, px, p.width_radius, wall_x, wall_x + C.TILE_SIZE - 1]
			break
		if px == walk_stop:
			reached = true
		if px == prev_px and ram.x != prev_ram and p.standing_on == ram:
			stuck_ticks += 1
		prev_px = px
		prev_ram = ram.x
	lv.free()
	if err != "":
		return err
	if not reached:
		return "no llegó a la distancia de caminar contra la pared (%d)" % walk_stop
	if stuck_ticks < 10:
		return "el ariete no siguió deslizándose bajo el jugador detenido (%d ticks)" % stuck_ticks
	return ""


func test_pared_derecha_detiene_el_arrastre() -> Variant:
	var err := _run_wall_cycle(26, "spiked_ram_right", 1)
	return true if err == "" else err


func test_pared_izquierda_detiene_el_arrastre() -> Variant:
	var err := _run_wall_cycle(24, "spiked_ram_left", -1)
	return true if err == "" else err


## Cualquier jugador encima: rodando y agachado también se detienen en la pared.
func test_rodando_y_agachado_tambien_se_detienen() -> Variant:
	var err := _run_wall_cycle(26, "spiked_ram_right", 1, true, false)
	if err != "":
		return "rodando: %s" % err
	err = _run_wall_cycle(24, "spiked_ram_left", -1, false, true)
	if err != "":
		return "agachado: %s" % err
	return true


## Sin muro, la posición del jugador en cada tick es la de hoy: la inicial más
## el desplazamiento acumulado del ariete.
func test_sin_muro_arrastre_identico_por_tick() -> Variant:
	var lv := _make_level(-1)
	var ram := SpikedRam.create(2, "Active 67", 400, RAM_Y, "spiked_ram_right")
	lv.set_objects([], [], [], [], [], [], [], [], [ram])
	var p := _player_on_ram(lv, ram)
	var x0 := p.x_sub
	var ram0 := ram.x
	for i in CYCLE_TICKS:
		ram.step(lv)
		var want := x0 + ((ram.x - ram0) << C.SUBPIXEL_SHIFT)
		if p.x_sub != want:
			var got := p.x_sub
			var rx := ram.x
			lv.free()
			return "tick %d: x_sub %d, esperado %d (ariete %d)" % [i + 1, got, want, rx]
	lv.free()
	return true


## Escena real de Final Fall 2: al menos un ariete tiene un muro al alcance de
## su oscilación, medido con el sensor de empuje desde la altura de un jugador
## de pie encima (TileSensor directo, sin la función que se prueba).
func test_ariete_real_de_final_fall_2_junto_a_muro() -> Variant:
	var sc: Node2D = SCENE_2.instantiate()
	if not sc.setup(Vector2i(320, 224), false):
		sc.free()
		return "no se armó Final Fall 2"
	var lv: Level = sc.level
	var near := 0
	for ram: SpikedRam in lv.spiked_rams:
		var py := ram.y - D3 - C.SONIC_HEIGHT_RADIUS + C.PUSH_SENSOR_FLAT_Y_OFFSET
		var ang := [0]
		var dr := TileSensor.find_floor(lv.collision_map, LevelCollisionMap.Layer.A, false,
				ram.x + C.PUSH_SENSOR_DISTANCE, py, C.TILE_SIZE, false, false, ang)
		ang = [0]
		var dl := TileSensor.find_floor(lv.collision_map, LevelCollisionMap.Layer.A, false,
				(ram.x - C.PUSH_SENSOR_DISTANCE) ^ C.TILE_MASK, py, -C.TILE_SIZE, true, false, ang)
		if dr >= 0 and dl >= 0 and mini(dr, dl) <= C.SPIKED_RAM_AMPLITUDE:
			near += 1
	var total := lv.spiked_rams.size()
	sc.free()
	if near == 0:
		return "ninguno de los %d arietes de Final Fall 2 está junto a un muro" % total
	return true
