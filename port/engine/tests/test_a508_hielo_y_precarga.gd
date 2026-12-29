extends RefCounted
## A508: los pedazos de hielo (freezeblockbreak1-4) saltan, caen sin girar y
## duran hasta salir de la vista; las imágenes de la primera explosión quedan
## precargadas detrás de la tarjeta de acto sin cargar otras zonas.

const C := preload("res://engine/physics_constants.gd")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const FF_ACT_1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const VIEW := Vector2i(428, 240)
const ICE_NAMES := ["freezeblockbreak1", "freezeblockbreak2", "freezeblockbreak3", "freezeblockbreak4"]
const ICE_HANDLES := [1513, 1455, 1484, 1522]
const EXPLOSION_HANDLES := [424, 922, 1047, 913]
const PEAK_ONLY_HANDLES := [1643, 1729, 1734, 1513]


static func _peak_level(act: int) -> Level:
	var lv := Level.new()
	var rules := PEAK_PANIC.new(act)
	lv.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	lv.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	lv.camera.resize(VIEW)
	return lv


static func _make_effects(lv: Level, seed_val: int) -> EFFECTS:
	var fx := EFFECTS.new()
	fx.setup(lv, func(_o: Object) -> Vector2i: return Vector2i.ZERO, func(_i: int) -> int: return -1)
	fx._rng.seed = seed_val
	return fx


func test_pedazos_de_hielo_se_mueven_caen_sin_girar_y_duran_hasta_salir() -> Variant:
	var lv := _peak_level(1)
	var fx := _make_effects(lv, 12345)
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), VIEW)
	var start := Vector2i(view.position.x + 200, view.position.y + 100)
	for i in ICE_NAMES.size():
		fx._on_event_effect(ICE_NAMES[i], start)
	if fx.count() != 4:
		var msg := "al crear: %d efectos (esp 4)" % fx.count()
		fx.free()
		lv.free()
		return msg

	# Avanzar 10 ticks: no deben haber desaparecido (antes KIND_ONCE moría a los 2 ticks).
	for _t in 10:
		fx.tick(view, true)
	var alive := fx.get_alive()
	if alive.size() != 4:
		var msg := "tick 10: %d vivos (esp 4)" % alive.size()
		fx.free()
		lv.free()
		return msg

	var x_start := float(start.x)
	var y_start := float(start.y)
	var moved_x := 0
	var moved_y := 0
	var prev_y: Array[float] = []
	for item: Variant in alive:
		if item.kind != EFFECTS.KIND_CHUNK:
			var msg := "handle %d no es KIND_CHUNK" % item.handle
			fx.free()
			lv.free()
			return msg
		if not is_equal_approx(item.sprite.rotation, 0.0):
			var msg := "handle %d giró: %.3f" % [item.handle, item.sprite.rotation]
			fx.free()
			lv.free()
			return msg
		if absf(item.xf - x_start) > 0.01:
			moved_x += 1
		if absf(item.yf - y_start) > 0.01:
			moved_y += 1
		prev_y.append(item.yf)

	if moved_x != 4 or moved_y != 4:
		var msg := "no se movieron todos: moved_x=%d moved_y=%d" % [moved_x, moved_y]
		fx.free()
		lv.free()
		return msg

	# Avanzar 60 ticks más: todos deben acabar cayendo y eventualmente salir por abajo + 50.
	var max_ticks := 0
	for t in 260:
		fx.tick(view, true)
		if fx.count() == 0:
			max_ticks = t + 1
			break
	var err := ""
	if max_ticks == 0:
		err = "los pedazos no salieron de la vista en 260 ticks (vivos=%d)" % fx.count()
	elif max_ticks < 20:
		err = "los pedazos desaparecieron demasiado pronto: tick %d" % (10 + max_ticks)
	fx.free()
	lv.free()
	return true if err == "" else err


func test_pedazos_de_hielo_dos_semillas_dan_lados_distintos() -> Variant:
	var lv := _peak_level(1)
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), VIEW)
	var start := Vector2i(view.position.x + 200, view.position.y + 100)
	var signs_by_seed: Array[Array] = []
	for seed_val in [1, 2, 3, 7, 11, 42]:
		var fx := _make_effects(lv, seed_val)
		for name: String in ICE_NAMES:
			fx._on_event_effect(name, start)
		var signs: Array[int] = []
		for item: Variant in fx.get_alive():
			signs.append(1 if item.vx > 0.0 else -1)
		signs_by_seed.append(signs)
		fx.free()
	lv.free()
	var first := signs_by_seed[0]
	for i in range(1, signs_by_seed.size()):
		if signs_by_seed[i] != first:
			return true
	return "todas las semillas dieron los mismos lados: %s" % str(first)


func test_precarga_de_efectos_y_sin_otras_zonas() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	PlayerAnimationData.clear_level_cache()

	var scene2: Node2D = load(ACT_2).instantiate()
	var ok2: bool = scene2.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if not ok2:
		scene2.free()
		AudioCatalog.set_zone("")
		return "no cargó Peak Panic 2"
	scene2.flush_staged_setup()
	var pp_dir: String = scene2.level.zone.assets_dir
	var missing: Array[int] = []
	for h: int in EXPLOSION_HANDLES + [1643, C.METAL_BLAST_HANDLE, C.METAL_DEBRIS_HANDLE] + ICE_HANDLES:
		var is_shared := PlayerAnimationData._lists_object(h, PlayerAnimationData.ANIMATIONS_PATH)
		var key := "%s|%s|%d" % [
			PlayerAnimationData.ANIMATIONS_PATH if is_shared else pp_dir.path_join("animations.json"),
			PlayerAnimationData.MANIFEST_PATH if is_shared else ZoneRules.manifest_of(pp_dir),
			h,
		]
		if not PlayerAnimationData._cache.has(key):
			missing.append(h)
	scene2.free()
	AudioCatalog.set_zone("")
	if not missing.is_empty():
		return "faltan handles precargados en Peak Panic 2: %s" % str(missing)

	# En Final Fall no deben aparecer handles exclusivos de Peak Panic.
	PlayerAnimationData.clear_level_cache()
	MenuRoutes.launched_character_id = "sonic"
	var ff_scene: Node2D = load(FF_ACT_1).instantiate()
	var ok_ff: bool = ff_scene.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if not ok_ff:
		ff_scene.free()
		AudioCatalog.set_zone("")
		return "no cargó Final Fall 1"
	ff_scene.flush_staged_setup()
	var ff_handles := EFFECTS.preload_handles_for(ff_scene.level)
	ff_scene.free()
	AudioCatalog.set_zone("")
	for h: int in PEAK_ONLY_HANDLES:
		if h in ff_handles:
			return "Final Fall incluyó handle exclusivo de otra zona: %d" % h
	return true
