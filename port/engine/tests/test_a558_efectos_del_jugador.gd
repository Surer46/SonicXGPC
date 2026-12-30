extends RefCounted
## A558: EffectsPreload prepara detrás de la tarjeta todos los efectos que
## PlayerEffects puede dibujar (polvo, Spin Dash, boost, escudos, invencibilidad,
## salpicadura y burbujas), con la misma entrada de caché que pide PlayerEffects
## mediante PlayerAnimationData.for_object().

const PE := preload("res://engine/presentation/player/player_effects.gd")
const VIEW := Vector2i(428, 240)
const ACTS := [
	["Final Fall 2", "res://levels/final_fall/act_2/final_fall_2.tscn"],
	["Peak Panic 1", "res://levels/peak_panic/act_1/peak_panic_1.tscn"],
	["Wood Works 1", "res://levels/wood_works/act_1/wood_works_1.tscn"],
]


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


func _shared_key(handle: int) -> String:
	return "%s|%s|%d" % [
		PlayerAnimationData.ANIMATIONS_PATH,
		PlayerAnimationData.MANIFEST_PATH,
		handle,
	]


func test_precarga_cubre_los_efectos_del_jugador() -> Variant:
	for act: Array in ACTS:
		var label: String = act[0]
		var path: String = act[1]
		var sc := _open_act(path)
		if sc == null:
			return "no cargó %s" % label
		sc.flush_staged_setup()
		var lv: Level = sc.level
		var handles := PE.preload_handles(lv.frame_index)
		var preloaded := EffectsPreload.handles_for(lv)
		var missing: Array[int] = []
		var not_cached: Array[int] = []
		var errors: Array[String] = []
		for h: int in handles:
			if not (h in preloaded):
				missing.append(h)
			var key := _shared_key(h)
			if not PlayerAnimationData._cache.has(key):
				not_cached.append(h)
				continue
			var cached: PlayerAnimationData = PlayerAnimationData._cache[key]
			var data := PlayerAnimationData.for_object(h)
			if data == null:
				errors.append("for_object(%d) devolvió null" % h)
			elif not is_same(data, cached):
				errors.append("for_object(%d) no reutilizó la entrada precargada" % h)
			else:
				for anim in cached.animation_indices():
					for direction in cached.directions(anim):
						var d := cached.get_direction(anim, direction)
						for tex in d.textures:
							if tex == null:
								errors.append("handle %d sin textura en anim %d" % [h, anim])
								break
		sc.free()
		AudioCatalog.set_zone("")
		if not missing.is_empty():
			return "%s: EffectsPreload no candidata handles de PlayerEffects: %s" % [label, str(missing)]
		if not not_cached.is_empty():
			return "%s: handles sin PlayerAnimationData precargado: %s" % [label, str(not_cached)]
		if not errors.is_empty():
			return "%s: %s" % [label, errors[0]]
	return true


func test_preload_handles_incluye_todas_las_constantes_handle() -> Variant:
	var pe_script: GDScript = load("res://engine/presentation/player/player_effects.gd") as GDScript
	var consts: Dictionary = pe_script.get_script_constant_map()
	for frame_index: int in [9, 10]:
		var handles := PE.preload_handles(frame_index)
		for const_name: Variant in consts.keys():
			var name := str(const_name)
			if not name.begins_with("HANDLE_"):
				continue
			var value: Variant = consts[const_name]
			if typeof(value) != TYPE_INT:
				continue
			if not (int(value) in handles):
				return "preload_handles(%d) no incluye %s=%d" % [frame_index, name, int(value)]
		var boom := int(PE.BOOM_HANDLES.get(frame_index, PE.BOOM_HANDLES[9]))
		if not (boom in handles):
			return "preload_handles(%d) no incluye el BOOM de su acto (%d)" % [frame_index, boom]
	if not (PE.BOOM_HANDLES[10] in PE.preload_handles(10)):
		return "preload_handles(10) no incluye el BOOM del acto 2 (%d)" % PE.BOOM_HANDLES[10]
	return true
