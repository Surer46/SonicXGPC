extends RefCounted
## Bloque A15: arietes con pinchos (SpikedRam: Active 67 / Active 69, G4) y
## Knux Rocks (G222) de Final Fall.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/level/level.tscn")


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
## +-1 px y nunca se aleja más de 40 px de A (spawn_x). Active 67 y Active 69
## oscilan en fase opuesta.
func test_spiked_ram_oscilacion_515_ticks() -> Variant:
	var lv := _make_level()
	var ram_r := SpikedRam.create(1, "Active 67", 400, 760, "spiked_ram_right")
	var ram_l := SpikedRam.create(2, "Active 69", 600, 760, "spiked_ram_left")
	var x0_r := ram_r.x
	var x0_l := ram_l.x
	var max_dist_r := 0
	var max_dist_l := 0
	var min_x_r := ram_r.x
	var max_x_r := ram_r.x
	for i in 515:
		ram_r.step(lv)
		ram_l.step(lv)
		var dr := absi(ram_r.x - ram_r.spawn_x)
		var dl := absi(ram_l.x - ram_l.spawn_x)
		if dr > max_dist_r:
			max_dist_r = dr
		if dl > max_dist_l:
			max_dist_l = dl
		if ram_r.x < min_x_r:
			min_x_r = ram_r.x
		if ram_r.x > max_x_r:
			max_x_r = ram_r.x
		if (ram_r.x - ram_r.spawn_x) != -(ram_l.x - ram_l.spawn_x):
			lv.free()
			return "fase opuesta rota en tick %d: %d vs %d" % [i + 1, ram_r.x - ram_r.spawn_x, ram_l.x - ram_l.spawn_x]
	var end_diff_r := absi(ram_r.x - x0_r)
	var end_diff_l := absi(ram_l.x - x0_l)
	lv.free()
	if max_dist_r > C.SPIKED_RAM_AMPLITUDE or max_dist_l > C.SPIKED_RAM_AMPLITUDE:
		return "amplitud excedida: r=%d l=%d" % [max_dist_r, max_dist_l]
	if min_x_r != 360 or max_x_r != 439:
		return "recorrido esperado [360, 439], obtenido [%d, %d]" % [min_x_r, max_x_r]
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
