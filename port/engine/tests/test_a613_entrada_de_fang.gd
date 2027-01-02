extends RefCounted
## A613: Knuckles llega al Fang del Acto 2 de Peak Panic por la izquierda, bajando
## por un hueco junto a la pared de hielo, y de la arena no se sale sin vencer.

const C := preload("res://engine/physics_constants.gd")
const T := preload("res://engine/tests/test_a610_fang_obligatorio.gd")
const VIEW := Vector2i(427, 240)
const SPEEDS: Array[int] = [0x300, 0x600, 0xA00]
const FACE := 20704
## Alto del camino principal: por encima de él la pared no se pasa.
const FLOOR_Y := 4208
## Tablones de bajada y el de los anillos: esquina superior izquierda.
const PLANKS: Array[Vector2i] = [Vector2i(20482, 4534), Vector2i(20642, 4630),
	Vector2i(20578, 4726)]


## Baja la cuesta hasta la pelea. Devuelve "" o lo que falló.
static func _descend(mode: String, speed: int) -> String:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	var boss := T._boss(level)
	var p := T._place(level, Vector2i(20240, 3960))
	var pad := p.input_source as T.Pad
	T._run(level, 20)
	p.gsp = speed
	p.xsp = speed
	var got := ""
	var entry_x := -1
	var aloft := 0
	for i in 1200:
		pad.state.right = p.pixel_x() < 20900 or p.pixel_y() < 4600
		pad.state.down = mode == "roll" and i == 0
		pad.state.up = false
		if mode != "walk" and mode != "roll":
			# Salto desde la cuesta; planeando y trepando, un segundo salto sostenido.
			if p.pixel_x() >= 20450 and p.pixel_y() < FLOOR_Y and aloft < 200:
				aloft += 1
				pad.state.jump_pressed = aloft == 1 or (mode != "jump" and aloft == 16)
				pad.state.jump_held = mode != "jump" and aloft != 15 or aloft < 15
				pad.state.up = mode == "climb" and aloft > 40
			else:
				pad.state.jump_held = false
		T._run(level, 1)
		if p.pixel_y() < FLOOR_Y and p.pixel_x() >= FACE:
			got = "pasa la pared en %d,%d" % [p.pixel_x(), p.pixel_y()]
			break
		if boss.arena.entry_started:
			if p.pixel_x() < entry_x:
				got = "retrocede en la escena: %d tras %d" % [p.pixel_x(), entry_x]
				break
			entry_x = p.pixel_x()
		if boss.arena.fight_on:
			break
	if got == "" and (not boss.arena.fight_on or entry_x < 0):
		got = "no llega: %d,%d" % [p.pixel_x(), p.pixel_y()]
	T._close(scene)
	return got


func test_desde_la_cuesta_se_entra_por_la_izquierda() -> Variant:
	var got := ""
	for mode: String in ["walk", "roll", "jump", "glide", "climb"]:
		for speed: int in SPEEDS:
			var bad := _descend(mode, speed)
			if bad != "":
				got += "%s 0x%x: %s; " % [mode, speed, bad]
	return true if got == "" else got


func test_la_ruta_de_arriba_acaba_en_el_hueco() -> Variant:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	var boss := T._boss(level)
	var p := T._place(level, Vector2i(20520, 3970))
	var pad := p.input_source as T.Pad
	var got := ""
	for i in 900:
		pad.state.right = p.pixel_x() < 20900 or p.pixel_y() < 4600
		T._run(level, 1)
		if p.pixel_y() < FLOOR_Y and p.pixel_x() >= FACE:
			got = "pasa la pared en %d,%d" % [p.pixel_x(), p.pixel_y()]
			break
		if boss.arena.fight_on:
			break
	if got == "" and not boss.arena.fight_on:
		got = "no llega: %d,%d" % [p.pixel_x(), p.pixel_y()]
	T._close(scene)
	return true if got == "" else got


## Celdas no macizas alcanzables desde la arena, sin contar cómo se llega a ellas.
static func _flood(map: LevelCollisionMap, from: Vector2i) -> Dictionary:
	var todo: Array[Vector2i] = [from / C.TILE_SIZE]
	var seen := {todo[0]: true}
	var area := Rect2i(20000 / 16, 0, 2000 / 16, 5600 / 16)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if seen.has(n) or not area.has_point(n):
				continue
			var i: int = map.cells_a[n.y * map.width_cells + n.x]
			if i >= 0 and map.tiles[i].heights[8] == C.TILE_SIZE \
					and map.tiles[i].widths[8] == C.TILE_SIZE:
				continue
			seen[n] = true
			todo.append(n)
	return seen


func test_de_la_arena_no_se_sale_por_la_derecha() -> Variant:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	T._run(level, 1)
	var seen := _flood(level.collision_map, Vector2i(21108, 4762))
	var out := 0
	for c: Vector2i in seen:
		var at := c * C.TILE_SIZE
		if (at.x >= 21344 and at.y < 5000) or (at.x >= 20960 and at.y < FLOOR_Y):
			out += 1
	T._close(scene)
	return true if out == 0 else "se sale: %d celdas" % out


## Desde la boca del hueco se cae a un tablón, sin daño.
func test_caer_por_el_hueco_acaba_en_un_tablon() -> Variant:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	var got := ""
	T._run(level, 1)
	for x: int in [20570, 20590, 20620, 20640]:
		for speed: int in [0, 0x300, 0x600, 0xA00]:
			var p := T._place(level, Vector2i(x, 4180))
			p.xsp = speed
			for i in 200:
				T._run(level, 1)
				if p.grounded and p.pixel_y() > 4400:
					break
			var feet := p.pixel_y() + p.height_radius
			var on := PLANKS.filter(func(at: Vector2i) -> bool:
				return absi(feet - at.y) <= 2 and p.pixel_x() >= at.x - 10 and p.pixel_x() <= at.x + 138)
			if on.is_empty() or p.hurt or p.dead:
				got += "x=%d 0x%x: %d,%d; " % [x, speed, p.pixel_x(), p.pixel_y()]
	T._close(scene)
	return true if got == "" else got


## En reposo sobre cada tablón se ve el siguiente, y del último se llega a la pelea.
func test_cada_tablon_se_ve_desde_el_anterior_y_lleva_a_la_arena() -> Variant:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	var boss := T._boss(level)
	var got := ""
	T._run(level, 1)
	var next: Array[Vector2i] = [PLANKS[1], PLANKS[2]]
	for i in next.size():
		var p := T._place(level, Vector2i(PLANKS[i].x + 64, PLANKS[i].y - 40))
		T._run(level, 90)
		var view := Rect2i(Vector2i(level.camera.cam_x, level.camera.view_y()), VIEW)
		if not p.grounded or absi(p.pixel_y() + p.height_radius - PLANKS[i].y) > 2:
			got += "tablón %d no se pisa: %d,%d; " % [i + 1, p.pixel_x(), p.pixel_y()]
		if not view.intersects(Rect2i(next[i], Vector2i(128, 21))):
			got += "desde el %d no se ve el siguiente (vista %s); " % [i + 1, view]
	var last := T._place(level, Vector2i(PLANKS[1].x + 64, PLANKS[1].y - 40))
	var pad := last.input_source as T.Pad
	T._run(level, 30)
	pad.state.right = true
	for i in 400:
		T._run(level, 1)
		if last.pixel_y() > 4700 and last.pixel_x() > 20900:
			pad.state.right = false
		if boss.arena.fight_on:
			break
	if not boss.arena.fight_on:
		got += "del segundo tablón no se llega: %d,%d; " % [last.pixel_x(), last.pixel_y()]
	T._close(scene)
	return true if got == "" else got


static func _sprite(decor: LevelDecor, order: int) -> Sprite2D:
	for node: Node2D in decor.layer_nodes.values():
		for piece: Node in node.get_children():
			if piece is Sprite2D and piece.get_meta("draw_order") == order:
				return piece
	return null


static func _hidden(decor: LevelDecor) -> int:
	return C.PP_FANG2_HIDDEN_DECOR.filter(
		func(order: int) -> bool: return not _sprite(decor, order).visible).size()


static func _added(decor: LevelDecor, image: int) -> int:
	var out := 0
	for node: Node2D in decor.layer_nodes.values():
		for piece: Node in node.get_children():
			if piece is Sprite2D and piece.get_meta("draw_order") == -1 and piece.get_meta("image") == image:
				out += 1
	return out


static func _wall_monitor(level: Level) -> Monitor:
	for m: Monitor in level.monitors:
		if C.PP_FANG2_MONITOR_AREA.has_point(Vector2i(m.x, m.y)):
			return m
	return null


## Con la pared puesta el monitor no se dibuja ni se rompe; al vencer, y con
## Sonic, se dibuja y se rompe como siempre.
func test_el_monitor_de_la_pared() -> Variant:
	var got := ""
	for id: String in ["knuckles", "sonic"]:
		var previous := MenuRoutes.launched_character_id
		MenuRoutes.launched_character_id = id
		var scene: Node2D = (load(T.ACT_2) as PackedScene).instantiate()
		scene.setup(VIEW, true, T.Pad.new())
		MenuRoutes.launched_character_id = previous
		scene.flush_staged_setup()
		var level: Level = scene.level
		var view: LevelObjectsView = scene.objects_view
		var p := T._place(level, Vector2i(20660, 3970))
		T._run(level, 1)
		view.tick()
		var monitor := _wall_monitor(level)
		if monitor == null:
			got += "%s: sin monitor; " % id
		else:
			var closed := id == "knuckles"
			var entry: Variant = view._entries[monitor.get_instance_id()]
			if entry.shown == closed or monitor.touchable() == closed:
				got += "%s: dibujado %s, se toca %s; " % [id, entry.shown, monitor.touchable()]
			if closed:
				# Está dentro de la pared: quien se teletransporta ahí muere aplastado,
				# así que la rotura se pide directamente.
				monitor.break_pending = true
				monitor.step(level)
				if monitor.broken:
					got += "se rompe con la pared puesta; "
				monitor.break_pending = false
				T._boss(level).mark_beaten()
				T._run(level, 1)
				view.tick()
				entry = view._entries[monitor.get_instance_id()]
				if not entry.shown or monitor.x != monitor.spawn_x or monitor.y != monitor.spawn_y:
					got += "al vencer no vuelve (%s, %d,%d); " % [entry.shown, monitor.x, monitor.y]
			p = T._place(level, Vector2i(monitor.x, monitor.y - 40))
			p.rolling = true
			T._run(level, 40)
			if not monitor.broken:
				got += "%s: no se rompe sin pared; " % id
		T._close(scene)
	return true if got == "" else got


## Al vencer vuelven el suelo y el decorado; los tablones se quedan. Vencido de
## antemano no hay nada, y sin Knuckles el mapa es el del archivo.
func test_todo_vuelve_al_vencer_y_sin_knuckles_no_cambia() -> Variant:
	var got := ""
	var sonic := T._open("sonic")
	T._run(sonic.level, 1)
	var plain: PackedInt32Array = sonic.level.collision_map.cells_a.duplicate()
	T._close(sonic)
	for beaten: bool in [false, true]:
		var previous := MenuRoutes.launched_character_id
		MenuRoutes.launched_character_id = "knuckles"
		var scene: Node2D = (load(T.ACT_2) as PackedScene).instantiate()
		scene.setup(VIEW, true, T.Pad.new())
		MenuRoutes.launched_character_id = previous
		scene.flush_staged_setup()
		var level: Level = scene.level
		var boss := T._boss(level)
		var decor: LevelDecor = scene.decor
		if beaten:
			boss.mark_beaten()
		T._run(level, 1)
		scene.objects_view.tick()
		var closed: Array = [_hidden(decor), _added(decor, C.PP_FANG2_ICE_IMAGE), _added(decor, 2855),
			_added(decor, 2877)]
		var want: Array = [0, 0, 0, 0] if beaten else [C.PP_FANG2_HIDDEN_DECOR.size(), closed[1], 2, 1]
		if closed != want or (not beaten and closed[1] < 100):
			got += "vencido=%s: decorado %s; " % [beaten, closed]
		if not beaten:
			boss.mark_beaten()
			T._run(level, 1)
			scene.objects_view.tick()
			var open: Array = [_hidden(decor), _added(decor, C.PP_FANG2_ICE_IMAGE), _added(decor, 2855),
				_added(decor, 2877)]
			if open != [0, 0, 2, 0]:
				got += "al vencer: decorado %s; " % [open]
		var map: LevelCollisionMap = level.collision_map
		var changed := 0
		for i in plain.size():
			if map.cells_a[i] != plain[i]:
				changed += 1
		# Solo los dos tablones, de 9 x 2 celdas como mucho.
		if changed > (0 if beaten else 36) or (not beaten and changed == 0):
			got += "vencido=%s: %d celdas distintas; " % [beaten, changed]
		T._close(scene)
	return true if got == "" else got
