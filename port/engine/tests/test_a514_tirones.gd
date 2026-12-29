extends RefCounted
## A514: precarga de efectos de nivel (anillos gigantes, destellos, rocas,
## trozos de bloque y ruedas), caché compartida entre LevelObjectsView y
## LevelEffects, y montaje repartido del HUD y los objetos hasta DONE.

const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const VIEW := Vector2i(428, 240)
const ACTS := [
	"res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"res://levels/peak_panic/act_2/peak_panic_2.tscn",
	"res://levels/final_fall/act_1/final_fall_1.tscn",
]
const PEAK_ONLY_HANDLES := [1513, 1455, 1484, 1522, 1643]


func _open_act(path: String) -> Node2D:
	PlayerAnimationData.clear_level_cache()
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if not ok:
		scene.free()
		AudioCatalog.set_zone("")
		return null
	return scene


func _cache_has_handle(h: int, zone_dir: String) -> bool:
	var zone_key := "%s|%s|%d" % [zone_dir.path_join("animations.json"), ZoneRules.manifest_of(zone_dir), h]
	var shared_key := "%s|%s|%d" % [PlayerAnimationData.ANIMATIONS_PATH, PlayerAnimationData.MANIFEST_PATH, h]
	return PlayerAnimationData._cache.has(zone_key) or PlayerAnimationData._cache.has(shared_key)


func _expected_handles(lv: Level, ov: LevelObjectsView) -> Array[int]:
	var out: Array[int] = []
	var seen := {}
	var add := func(h: int) -> void:
		if h >= 0 and not seen.has(h):
			seen[h] = true
			out.append(h)
	var zone_dir := lv.zone.assets_dir
	var shared_idx := EFFECTS._index_json_objects(PlayerAnimationData._read_json(PlayerAnimationData.ANIMATIONS_PATH))
	var zone_idx := {} if zone_dir == PlayerAnimationData.SHARED_DIR \
		else EFFECTS._index_json_objects(PlayerAnimationData._read_json(zone_dir.path_join("animations.json")))
	var exists := func(h: int) -> bool:
		return shared_idx.has(h) or zone_idx.has(h)
	if not lv.giant_rings.is_empty():
		var gold: int = int(EFFECTS.SPARKLEGOLD_HANDLES.get(lv.frame_index, -1))
		if gold >= 0 and exists.call(gold):
			add.call(gold)
		for r: GiantRing in lv.giant_rings:
			var rh: int = ov._handle_of(r.id)
			if rh >= 0 and exists.call(rh):
				add.call(rh)
	if lv.act_end != null and exists.call(EFFECTS.HANDLE_SIGN_SPARKLE):
		add.call(EFFECTS.HANDLE_SIGN_SPARKLE)
	if not lv.knux_rocks.is_empty() and exists.call(EFFECTS.HANDLE_ROCK_CHUNK):
		add.call(EFFECTS.HANDLE_ROCK_CHUNK)
	for o: LevelObject in lv.platforms:
		if o is CrumblingBlock:
			for ch: Variant in EFFECTS.CHUNK_HANDLES.get(lv.frame_index, []):
				if exists.call(int(ch)):
					add.call(int(ch))
			break
	if not lv.wheels.is_empty():
		for spoke: Array in EFFECTS.WHEEL_SPOKES:
			if exists.call(int(spoke[0])):
				add.call(int(spoke[0]))
		if exists.call(EFFECTS.HANDLE_ROTATE_BLOCK):
			add.call(EFFECTS.HANDLE_ROTATE_BLOCK)
	return out


func test_precarga_y_cache_por_acto() -> Variant:
	for path: String in ACTS:
		var sc := _open_act(path)
		if sc == null:
			return "no cargó %s" % path
		sc.flush_staged_setup()
		var lv: Level = sc.level
		var ov: LevelObjectsView = sc.objects_view
		var zone_dir: String = lv.zone.assets_dir
		var missing: Array[int] = []
		for h: int in _expected_handles(lv, ov):
			if not _cache_has_handle(h, zone_dir):
				missing.append(h)
		var foreign: Array[int] = []
		if path.contains("final_fall"):
			var pre := EFFECTS.preload_handles_for(lv, ov._handle_of)
			for h: int in PEAK_ONLY_HANDLES:
				if h in pre:
					foreign.append(h)
		sc.free()
		AudioCatalog.set_zone("")
		if not missing.is_empty():
			return "%s: faltan handles precargados en caché: %s" % [path.get_file(), str(missing)]
		if not foreign.is_empty():
			return "%s: precargó handles de otra zona: %s" % [path.get_file(), str(foreign)]
	return true


func test_anillo_gigante_comparte_cache() -> Variant:
	var sc := _open_act("res://levels/peak_panic/act_1/peak_panic_1.tscn")
	if sc == null:
		return "no cargó Peak Panic 1"
	sc.flush_staged_setup()
	var lv: Level = sc.level
	var ov: LevelObjectsView = sc.objects_view
	if lv.giant_rings.is_empty():
		sc.free()
		AudioCatalog.set_zone("")
		return "Peak Panic 1 sin anillos gigantes"
	var rh: int = ov._handle_of(lv.giant_rings[0].id)
	var view_data: PlayerAnimationData = ov._data.get(rh)
	var fx_dir: PlayerAnimationData.Direction = ov.effects._direction(rh, EFFECTS.ANIM_RING_VANISH, 0)
	var view_dir: PlayerAnimationData.Direction = null
	if view_data != null and view_data.has_animation(EFFECTS.ANIM_RING_VANISH):
		view_dir = view_data.get_direction(EFFECTS.ANIM_RING_VANISH, 0)
		if view_dir == null:
			view_dir = view_data.get_direction(EFFECTS.ANIM_RING_VANISH, view_data.directions(EFFECTS.ANIM_RING_VANISH)[0])
	var same := view_dir != null and is_same(fx_dir, view_dir)
	var err := ""
	if view_data == null:
		err = "LevelObjectsView no cargó el handle %d" % rh
	elif not same:
		err = "LevelEffects no reutilizó el PlayerAnimationData de LevelObjectsView para handle %d" % rh
	sc.free()
	AudioCatalog.set_zone("")
	if err != "":
		return err
	return true


func test_montaje_repartido_llega_a_done() -> Variant:
	var limit := ActCard.LEVEL_START_TICK - 2
	for path: String in ACTS:
		var sc := _open_act(path)
		if sc == null:
			return "no cargó %s" % path
		var steps := 0
		while not sc.is_staged_setup_complete() and steps < limit:
			sc.step_staged_setup()
			steps += 1
		var done: bool = sc.is_staged_setup_complete()
		var hud_ok: bool = sc.hud != null and sc.hud.setup_ok()
		var ov_ok: bool = sc.objects_view != null
		var stage_name := str(sc.staged_stage_name())
		sc.free()
		AudioCatalog.set_zone("")
		if not done:
			return "%s: no llegó a DONE en %d pasos (quedó en %s)" % [path.get_file(), limit, stage_name]
		if not hud_ok:
			return "%s: HUD no quedó listo tras montaje repartido" % path.get_file()
		if not ov_ok:
			return "%s: ObjectsView nula tras montaje repartido" % path.get_file()
	return true
