extends RefCounted
## A20: escena jugable final_fall_2.tscn y F10 #1899 del parallax.

const SCENE := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LAYOUT := "res://assets/final_fall/layout/act2.json"
const SCREEN := Vector2i(320, 224)


static func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


## Objetos de act2.json que pasan el filtro del cargador (dentro del mapa) y
## cumplen `match_entry`.
static func _inside(data: Dictionary, match_entry: Callable) -> Array:
	var out: Array = []
	for e: Dictionary in data["objects"]:
		var x := int(e["x"])
		var y := int(e["y"])
		if x >= 0 and x < int(data["width_px"]) and y >= 0 and y < int(data["height_px"]) \
				and match_entry.call(e):
			out.append(e)
	return out


static func _param(e: Dictionary, key: String) -> String:
	var params: Variant = e["params"]
	return str((params as Dictionary).get(key, "")) if params is Dictionary else ""


# a) setup(): act2.json, un solo jugador en el inicio, decorado y 19 piezas.
# La X del inicio es la del layout; la Y es la de reposo sobre ese suelo, 17 px
# por encima de la del original (ver level.gd).
func test_setup_carga_el_acto_2() -> Variant:
	var data := _layout()
	var start: Dictionary = data["player_start"]["sonic"]
	var want_start := Vector2i(int(start["x"]), int(start["y"]) - 17)
	var sc: Node2D = SCENE.instantiate()
	var ok: bool = sc.setup(SCREEN)
	var again: bool = sc.setup(SCREEN)
	var got := [ok, again, sc.level.loaded, sc.level.layout_path, sc.level.frame_index,
		sc.level.water_level != null, sc.level.players.size(), sc.player.input_source is HumanInput,
		Vector2i(sc.player.pixel_x(), sc.player.pixel_y()), sc.level.start_position,
		sc.player.facing_left, sc.level.camera.target == sc.player,
		sc.decor != null and sc.decor.sprite_count > 0,
		sc.parallax.pieces.size() if sc.parallax != null else 0,
		sc.level.ticked.get_connections().size()]
	var map_size := Vector2i(sc.level.collision_map.width_px, sc.level.collision_map.height_px)
	sc.free()
	var want_water := WaterLevel.load_for_level(C.FRAME_FINAL_FALL_2, "res://assets/water/water.json")
	var want := [true, true, true, LAYOUT, C.FRAME_FINAL_FALL_2,
		want_water[1] != null, 1, true,
		want_start, want_start,
		bool(start["facing_left"]), true,
		true, 19, 1]
	if got != want or want_start != H.FF_RULES.ACT_2_START \
			or map_size != Vector2i(int(data["width_px"]), int(data["height_px"])):
		return "setup: %s esperado %s (mapa %s)" % [str(got), str(want), str(map_size)]
	return true


# b) Sin decorado no hay decorado ni parallax y el nivel funciona igual.
func test_sin_decorado_el_nivel_es_el_mismo() -> Variant:
	var full: Node2D = SCENE.instantiate()
	var bare: Node2D = SCENE.instantiate()
	full.setup(SCREEN, true, ReplayInput.new())
	var ok: bool = bare.setup(SCREEN, false, ReplayInput.new())
	var none: bool = bare.decor == null and bare.parallax == null \
		and bare.get_node_or_null("Decor") == null and bare.get_node_or_null("Parallax") == null \
		and bare.level.ticked.get_connections().is_empty()
	for sc in [full, bare]:
		var replay: ReplayInput = sc.player.input_source
		replay.add(InputState.make(false, false), 120)
		replay.add(InputState.make(true, false), 90)
	var diverged := -1
	var start_x: int = bare.player.pixel_x()
	for i in 210:
		full.level.tick()
		bare.level.tick()
		if diverged < 0 and (full.player.x_sub != bare.player.x_sub or full.player.y_sub != bare.player.y_sub
				or full.level.camera.cam_x != bare.level.camera.cam_x
				or full.level.camera.cam_y != bare.level.camera.cam_y):
			diverged = i
	var end_x: int = bare.player.pixel_x()
	var ticks: int = bare.level.tick_count
	full.free()
	bare.free()
	if not ok or not none or diverged >= 0 or ticks != 210 or end_x >= start_x:
		return "ok=%s sin dibujo=%s diverge=%d ticks=%d x %d -> %d" % [str(ok), str(none), diverged, ticks, start_x, end_x]
	return true


# a2) El inicio no está hundido en el suelo: quieto no se mueve y, al andar a la
# izquierda, avanza sin saltos (desde la Y del original la pared lo expulsaba a
# 32 px por tick).
func test_inicio_apoyado_en_el_suelo() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	var replay := ReplayInput.new()
	replay.add(InputState.make(false, false), 30)
	replay.add(InputState.make(true, false), 40)
	sc.setup(SCREEN, false, replay)
	var p: Player = sc.player
	var error := ""
	var last_x := p.pixel_x()
	for i in 70:
		sc.level.tick()
		var step := p.pixel_x() - last_x
		last_x = p.pixel_x()
		if i < 30 and Vector2i(p.pixel_x(), p.pixel_y()) != H.FF_RULES.ACT_2_START:
			error = "quieto, tick %d: (%d, %d)" % [i, p.pixel_x(), p.pixel_y()]
		elif step > 0 or step < -4 or not p.grounded:
			error = "tick %d: paso en X %d, grounded=%s" % [i, step, str(p.grounded)]
		if error != "":
			break
	if error == "" and p.pixel_x() >= H.FF_RULES.ACT_2_START.x:
		error = "no avanzó a la izquierda: x %d" % p.pixel_x()
	sc.free()
	return true if error == "" else error


# c) 600 ticks sin entrada: en el suelo, vivo, dentro del mapa y a la vista.
func test_600_ticks_sin_entrada() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, true, ReplayInput.new())
	var lv: Level = sc.level
	var p: Player = sc.player
	var max_y := 0
	for i in 600:
		lv.tick()
		max_y = maxi(max_y, p.pixel_y())
	var pos := Vector2i(p.pixel_x(), p.pixel_y())
	var view := Rect2i(lv.camera.cam_x, lv.camera.view_y(), SCREEN.x, SCREEN.y)
	var got := [p.grounded, p.dead or p.gone, lv.tick_count, lv.camera.target == p]
	var inside := pos.x >= 0 and pos.x < lv.collision_map.width_px and max_y < lv.collision_map.height_px
	sc.free()
	if got != [true, false, 600, true] or not inside or not view.has_point(pos):
		return "estado %s pos %s (y máx %d) vista %s" % [str(got), str(pos), max_y, str(view)]
	return true


# d) #1899: -0.25 por tick con el grupo 209 activo, sin mirar background, tope
# en -240 (960 ticks) y sin reinicio. La Y dibujada es K - AltY del tick anterior.
func test_1899_ff2_6_baja_y_se_detiene() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = SCREEN
	lv._ensure_camera()
	lv.camera.cam_y = 500
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT, C.FRAME_FINAL_FALL_2)
	var p = px.piece("ff2. 6")
	var error := ""
	for i in 5:
		px.step(lv)
	if px.ff2_group_209_active or p.alt_y != 0.0:
		error = "sin el grupo 209: activo=%s AltY %f" % [str(px.ff2_group_209_active), p.alt_y]
	px.ff2_group_209_active = true
	var base: float = 500 * p.e + p.c
	for tick in range(1, 961):
		if error != "":
			break
		lv.triggers.background_state = tick % 3
		px.step(lv)
		if p.alt_y != -0.25 * tick or p.sprite.position.y != float(int(base + 0.25 * (tick - 1))):
			error = "tick %d: AltY %f Y %f" % [tick, p.alt_y, p.sprite.position.y]
	for tick in 200:
		if error != "":
			break
		px.step(lv)
		if p.alt_y != -240.0 or p.sprite.position.y != float(int(base + 240.0)):
			error = "tras el tope, tick %d: AltY %f Y %f" % [tick, p.alt_y, p.sprite.position.y]
	px.free()
	lv.free()
	return true if error == "" else error


# d2) El acto 1 no tiene #1899: ninguna pieza se mueve por el grupo 209.
func test_1899_solo_en_el_acto_2() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = SCREEN
	lv._ensure_camera()
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build("res://assets/final_fall/layout/act1.json", C.FRAME_FINAL_FALL_1)
	px.ff2_group_209_active = true
	px.step(lv)
	var moved := 0
	for p in px.pieces:
		if p.alt_y != 0.0:
			moved += 1
	px.build(LAYOUT, C.FRAME_FINAL_FALL_2)
	var reset: bool = not px.ff2_group_209_active
	px.free()
	lv.free()
	if moved != 0 or not reset:
		return "acto 1 movió %d piezas; build reinicia el grupo=%s" % [moved, str(reset)]
	return true


# e) Anillos gigantes, sin Fang y fin de acto con cápsula, contra act2.json.
func test_objetos_del_motor_contra_el_layout() -> Variant:
	var data := _layout()
	var all_giant := 0
	var all_fang := 0
	for e: Dictionary in data["objects"]:
		if _param(e, "trigger_type") == "giant_ring":
			all_giant += 1
		if _param(e, "enemy_type") == "fang_drill":
			all_fang += 1
	# A19c: cargan los 3; el que está fuera del mapa en el layout se mueve dentro.
	var giant: Array = data["objects"].filter(func(e: Dictionary) -> bool:
		return _param(e, "trigger_type") == "giant_ring")
	var rings := _inside(data, func(e: Dictionary) -> bool: return e["kind"] == "ring")
	var lamps := _inside(data, func(e: Dictionary) -> bool: return e["kind"] == "checkpoint")
	var boss_platforms := _inside(data, func(e: Dictionary) -> bool: return _param(e, "behavior") == "boss_platform")
	var capsule_parts := _inside(data, func(e: Dictionary) -> bool:
		return e["kind"] == "goal" and _param(e, "part").begins_with("capsule"))
	var locks := _inside(data, func(e: Dictionary) -> bool: return _param(e, "trigger_type") == "boss_camera_lock")
	var mins := _inside(data, func(e: Dictionary) -> bool: return _param(e, "trigger_type") == "boss_camera_min")

	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false)
	var lv: Level = sc.level
	var got_ids: Array = []
	for g in lv.giant_rings:
		got_ids.append(g.id)
	var got := [lv.giant_rings.size(), lv.rings.size(), lv.lamp_posts.size(), lv.boss_platforms.size(),
		H.fang(lv) == null, lv.act_end != null]
	var end: Array = []
	if lv.act_end != null:
		end = [lv.act_end.end_kind, lv.act_end.next_frame, lv.act_end.capsule != null,
			lv.act_end.unused_capsule_parts, lv.act_end.boss_lock_x, lv.act_end.boss_min_x]
	sc.free()
	var want_ids: Array = []
	for e: Dictionary in giant:
		want_ids.append(int(e["id"]))
	want_ids.sort()
	var want := [giant.size(), rings.size(), lamps.size(), boss_platforms.size(), true, true]
	if all_giant != 3 or giant.size() != 3 or all_fang != 0 or rings.is_empty() or capsule_parts.is_empty() \
			or locks.is_empty() or mins.is_empty():
		return "layout inesperado: anillos gigantes %d/%d, fang %d, anillos %d, cápsula %d" % [
			giant.size(), all_giant, all_fang, rings.size(), capsule_parts.size()]
	var want_end := [C.ACT_END_KIND_CAPSULE, int(C.BONUS_NEXT_FRAME_BY_FRAME[C.FRAME_FINAL_FALL_2]), true,
		0, int(locks.back()["x"]), int(mins.back()["x"])]
	if got != want or got_ids != want_ids or end != want_end:
		return "objetos %s esperado %s; ids %s/%s; fin %s esperado %s" % [str(got), str(want),
			str(got_ids), str(want_ids), str(end), str(want_end)]
	return true


# f) En el árbol, con sus ticks, al liberar la escena no quedan nodos.
func test_sin_fugas() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree activo"
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var sc: Node2D = SCENE.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	sc.flush_staged_setup()
	var built: bool = sc.player != null and sc.parallax != null and sc.parallax.pieces.size() == 19
	for i in 10:
		sc.level.tick()
	tree.root.remove_child(sc)
	sc.free()
	var got := [int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - orphans,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes]
	if not built or got != [0, 0]:
		return "armada=%s, huérfanos/nodos de más: %s" % [str(built), str(got)]
	return true
