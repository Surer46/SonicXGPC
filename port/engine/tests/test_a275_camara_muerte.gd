extends RefCounted
## A275: con el jugador muerto la cámara se queda quieta y la muerte termina al salir
## de la vista (o del nivel, si su fondo queda más arriba).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const FLOOR_Y := 800
const STAND_Y := 780
const SCREENS: Array[Vector2i] = [Vector2i(320, 224), Vector2i(427, 240)]
## Tope de ticks de una muerte.
const LIMIT := 600


## Mapa de laboratorio de 2048 x 2048 px: el fondo queda muy por debajo del suelo.
static func _lab(screen := Vector2i(320, 224)) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = screen
	var m := LevelCollisionMap.create(128, 128)
	m.fill_rect(0, FLOOR_Y / 16, 128, 4, m.add_tile(TileCollision.make_full()))
	lv.load_map(m, null, 9)
	lv.set_objects([], [], [], [], [], [], [])
	return lv


static func _add(lv: Level, x: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, STAND_Y)
	p.grounded = true
	for i in 30:
		lv.tick()
	return p


static func _view(lv: Level) -> Vector2i:
	return Vector2i(lv.camera.cam_x, lv.camera.view_y())


## Ticks que tarda en caer un muerto desde y hasta pasar de edge, más la cuenta.
static func _expected_wait(y: int, edge: int) -> int:
	var y_sub := y << C.SUBPIXEL_SHIFT
	var ysp := C.DEATH_Y_VEL
	var n := 0
	while (y_sub >> C.SUBPIXEL_SHIFT) <= edge + C.DEATH_GONE_MARGIN:
		y_sub += ysp
		ysp += C.DEATH_GRAVITY
		n += 1
	# El tick que lo detecta, y la cuenta entera (el último tick ya reaparece).
	return n + 1 + C.RESTART_COUNTDOWN


func test_vista_fija_y_espera_de_la_caida_fuera_de_la_vista() -> Variant:
	for screen: Vector2i in SCREENS:
		var lv := _lab(screen)
		var p := _add(lv, 600)
		var start := _view(lv)
		var want := _expected_wait(p.pixel_y(), start.y + screen.y)
		var respawned := []
		lv.player_respawned.connect(func(_p: Player) -> void: respawned.append(1))
		lv.start_position = Vector2i(1200, STAND_Y)
		PlayerHealth.kill(p)
		var ticks := 0
		var moved := ""
		while respawned.is_empty() and ticks < LIMIT:
			lv.tick()
			ticks += 1
			if respawned.is_empty() and _view(lv) != start and moved == "":
				moved = "%s en el tick %d" % [_view(lv), ticks]
		var x := lv.camera.cam_x
		lv.free()
		if moved != "":
			return "%s: la vista se movió de %s a %s" % [screen, start, moved]
		if ticks != want:
			return "%s: reapareció en %d ticks (esperados %d)" % [screen, ticks, want]
		if x != 1200 - screen.x / 2:
			return "%s: al reaparecer la cámara quedó en x = %d" % [screen, x]
	return true


## Con el fondo del nivel más arriba que el de la vista, manda el del nivel.
func test_manda_el_fondo_del_nivel_si_queda_mas_arriba() -> Variant:
	var lv := _lab()
	var p := _add(lv, 600)
	p.level_bottom = STAND_Y + 20
	var want := _expected_wait(p.pixel_y(), p.level_bottom)
	PlayerHealth.kill(p)
	var ticks := 0
	while p.dead and ticks < LIMIT:
		lv.tick()
		ticks += 1
	lv.free()
	return true if ticks == want else "reapareció en %d ticks (esperados %d)" % [ticks, want]


func test_dos_jugadores_muere_el_que_no_sigue_la_camara() -> Variant:
	var lv := _lab()
	var p1 := _add(lv, 600)
	var p2 := _add(lv, 600)
	PlayerHealth.kill(p2)
	p1.set_pixel_position(900, STAND_Y)
	for i in 60:
		lv.tick()
	var x := lv.camera.cam_x
	# El segundo cae hasta el fondo del nivel: la vista no le acorta la muerte.
	var still_falling := p2.dead and not p2.gone and p2.pixel_y() > lv.camera.view_y() + 224 + 32
	for i in 30:
		lv.tick()
		still_falling = still_falling or (not p2.gone and p2.pixel_y() > lv.camera.view_y() + 300)
	var followed := x > 600 and p1.pixel_x() == 900
	lv.free()
	if not followed:
		return "la cámara no siguió al jugador vivo (cam_x = %d)" % x
	return true if still_falling else "el que no es target murió al salir de la vista"


## La cámara de jefe (ActEnd) no mueve la vista ni en X ni en Y con el jugador muerto.
func test_morir_en_la_arena_del_jefe() -> Variant:
	for frame: int in [9, 10]:
		var lv := _lab()
		lv.act_end = ActEnd.create(frame)
		lv.act_end.set_boss_camera(500, 700)
		# Muere nada más cruzar min, con la vista aún de camino a su Y de arena.
		var p := lv.add_player(ReplayInput.new(), 865, STAND_Y - 300)
		p.invulnerable_time = 0
		for i in 2:
			lv.tick()
		if not lv.act_end.boss_min_active:
			lv.free()
			return "no llegó a la arena"
		var start := _view(lv)
		PlayerHealth.kill(p)
		var ticks := 0
		var moved := ""
		while not p.gone and ticks < LIMIT:
			lv.tick()
			ticks += 1
			if _view(lv) != start and moved == "":
				moved = "%s en el tick %d" % [_view(lv), ticks]
		lv.free()
		if moved != "":
			return "frame %d: la vista se movió de %s a %s" % [frame, start, moved]
	return true


## Las cámaras de Fang y de ActEnd escriben en la cámara: nada la mueve con el target muerto.
func test_bloqueos_y_desplazamientos_no_mueven_la_vista() -> Variant:
	var lv := _lab()
	var p := _add(lv, 600)
	var cam := lv.camera
	var start := _view(lv)
	PlayerHealth.kill(p)
	# Lejos en X y sin bloqueos todavía: si tick() siguiera al muerto, iría con él.
	p.set_pixel_position(p.pixel_x() + 500, p.pixel_y())
	cam.tick()
	if Vector2i(cam.cam_x, cam.cam_y) != start:
		var at := Vector2i(cam.cam_x, cam.cam_y)
		lv.free()
		return "tick() siguió al muerto: %s (esperado %s)" % [at, start]
	cam.lock_x(start.x + 50)
	cam.lock_y(start.y + 50)
	cam.arena_offset_y = 20
	cam.boss_offset_y = 10
	cam.tick()
	var got := [_view(lv), Vector2i(cam.global_position), cam.min_x, cam.max_x]
	var want := [start, start, start.x, start.x]
	lv.free()
	return true if got == want else "%s (esperado %s)" % [got, want]
