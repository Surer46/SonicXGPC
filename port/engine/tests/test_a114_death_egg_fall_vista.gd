extends RefCounted
## Pruebas de A114/A124: vista DeathEggFallView (sprites, pool, tinta OR, banda lateral y tick 0).

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [
	{"size": VIEW_16_9, "offset_x": 53.0},
	{"size": VIEW_16_10, "offset_x": 32.0},
	{"size": VIEW_4_3, "offset_x": 0.0},
]
const MAX_TICKS := 3000
const MAX_BOUNDED_SPRITES := 320

var _assets: FlightSceneAssets = null


func _get_assets() -> FlightSceneAssets:
	if _assets == null:
		_assets = FlightSceneAssets.load_from_json(DeathEggFallSim.ESCENA_JSON_PATH)
	return _assets


func test_crea_reutiliza_y_oculta_sprites_y_no_muta_simulacion() -> Variant:
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	var ok := view.setup(sim, VIEW_16_10, _get_assets())
	if not ok:
		view.free()
		return "DeathEggFallView.setup() devolvió false"

	var ss_sp_t0: Sprite2D = view.actor_sprite("super_sonic")
	var tornado_sp_t0: Sprite2D = view.actor_sprite("tornado")
	var ss_ok := ss_sp_t0 != null and ss_sp_t0.visible and ss_sp_t0.texture != null
	var tornado_ok := tornado_sp_t0 != null and tornado_sp_t0.visible and tornado_sp_t0.texture != null
	var tick_before := sim.real_tick()
	var logic_before := sim.logic_tick()
	view.sync()
	var mutated := sim.real_tick() != tick_before or sim.logic_tick() != logic_before
	var same_tornado_node := view.actor_sprite("tornado") == tornado_sp_t0

	# Avanzar hasta que Super Sonic se transforme (desaparece super_sonic, aparece active_2 y efecto OR ss2_*).
	var saw_or_ss2 := false
	var saw_ss_hidden := false
	var saw_active_2 := false
	var saw_normal_tornado := false
	var saw_skip_hint_sprite := false
	var t_transform := -1
	for i in 500:
		sim.step()
		view.sync()
		if view.actor_sprite("skip_hint") != null:
			saw_skip_hint_sprite = true
		var cur_ss := view.actor_sprite("super_sonic")
		if cur_ss != null and not cur_ss.visible and t_transform == -1:
			t_transform = i
			saw_ss_hidden = (cur_ss == ss_sp_t0)
		var a2 := view.actor_sprite("active_2")
		if a2 != null and a2.visible:
			saw_active_2 = true
		var t_sp := view.actor_sprite("tornado")
		if t_sp != null and t_sp.visible:
			saw_normal_tornado = (t_sp.material == null)
		var dict := view.actor_sprites()
		for id_key in dict.keys():
			if String(id_key).begins_with("ss2_"):
				var eff_sp := dict[id_key] as Sprite2D
				var smat := eff_sp.material as ShaderMaterial
				if eff_sp.visible and smat != null and smat.shader == DeathEggFallView.INK_OR_SHADER:
					saw_or_ss2 = true
		if saw_ss_hidden and saw_active_2 and saw_or_ss2:
			break

	# Avanzar hasta que también desaparezca el efecto OR de transformación.
	var saw_or_hidden := false
	for _i in 60:
		sim.step()
		view.sync()
		var dict2 := view.actor_sprites()
		for id_key in dict2.keys():
			if String(id_key).begins_with("ss2_"):
				var eff_sp := dict2[id_key] as Sprite2D
				if not eff_sp.visible:
					saw_or_hidden = true

	var reused_tornado_after := view.actor_sprite("tornado") == tornado_sp_t0
	var bbcs := view.back_buffer_copies()
	var bbc_ok := bbcs.size() >= 4
	for bbc_var in bbcs.values():
		var bbc := bbc_var as BackBufferCopy
		if bbc == null or bbc.copy_mode != BackBufferCopy.COPY_MODE_VIEWPORT:
			bbc_ok = false
	view.free()

	if not ss_ok or not tornado_ok:
		return "no creó sprites visibles iniciales: ss=%s tornado=%s" % [str(ss_ok), str(tornado_ok)]
	if mutated:
		return "view.sync() mutó el estado de DeathEggFallSim"
	if not same_tornado_node or not reused_tornado_after:
		return "no reutilizó el nodo Sprite2D del actor tornado entre ticks"
	if not saw_ss_hidden or not saw_active_2:
		return "no ocultó super_sonic o no mostró active_2 tras transformación: ss_hidden=%s active_2=%s" % [
			str(saw_ss_hidden), str(saw_active_2)
		]
	if not saw_or_ss2 or not saw_normal_tornado:
		return "tinta OR incorrecta: ss2_or=%s tornado_normal=%s" % [str(saw_or_ss2), str(saw_normal_tornado)]
	if not saw_or_hidden:
		return "no ocultó el sprite ss2 cuando terminó la animación"
	if saw_skip_hint_sprite:
		return "no debía dibujar el sprite fijo skip_hint (se usa UiInputHints)"
	if not bbc_ok:
		return "faltan BackBufferCopy en COPY_MODE_VIEWPORT para tinta OR"
	return true


## A333: nada que cruce la pantalla gana ni pierde velocidad al dejar el cuadro de
## 4:3, y llega al cuadro en el mismo tick con cualquier ancho.
func test_misma_velocidad_en_todos_los_anchos() -> Variant:
	var reference := {}
	for width: int in [320, 384, 427, 520, 576]:
		var sim := DeathEggFallSim.new()
		sim.set_side_band(DeathEggFallView.side_band(width))
		var view := DeathEggFallView.new()
		if not view.setup(sim, Vector2i(width, 240), _get_assets()):
			view.free()
			return "setup() falló en %d" % width
		var margin := view.actors_layer().position.x
		var screen := Rect2(0, 0, width, 240)
		var seen := {}
		var err := ""
		for t in 1700:
			sim.step()
			view.sync()
			var actors_cache: Array[Dictionary] = []
			var actors_loaded := false
			for id: String in ["tornado", "metal_sonic_dive"]:
				var sp := view.actor_sprite(id)
				if sp == null or not sp.visible:
					continue
				var rect := Rect2(sp.position + Vector2(margin, 0), sp.texture.get_size())
				var on_screen := rect.intersects(screen)
				if not seen.has(id) and on_screen and rect.end.x > 14.0:
					err = "%s aparece de golpe en %d px (tick %d)" % [id, width, t]
				if on_screen:
					seen[id] = true
				# Dentro del cuadro de 4:3, igual que en 4:3.
				if Rect2(sp.position, sp.texture.get_size()).intersects(Rect2(0, 0, 320, 240)):
					if not actors_loaded:
						actors_cache = sim.actors()
						actors_loaded = true
					var pos := Vector2.INF
					for a: Dictionary in actors_cache:
						if a["id"] == id:
							pos = (a["position"] as Vector2).round()
							break
					var key := "%s_%d" % [id, t]
					if width == 320:
						reference[key] = pos
					elif reference.has(key) and reference[key] != pos:
						err = "%s en %d px, tick %d: %s y no %s" % [id, width, t, pos, reference[key]]
			if err != "":
				break
		view.free()
		if err != "":
			return err
		if seen.size() != 2:
			return "%d px: solo se vio %s" % [width, seen.keys()]
	return true


func test_tornado_entra_a_velocidad_constante() -> Variant:
	var sim := DeathEggFallSim.new()
	sim.set_side_band(128.0)
	var last := -INF
	var steps := {}
	var moved := 0
	for t in 1100:
		var before := sim.real_tick()
		sim.step()
		var x := 0.0
		for a: Dictionary in sim.actors():
			if a["id"] == "tornado":
				x = (a["position"] as Vector2).x
		if last > -INF and x != last:
			steps[x - last] = true
			moved += 1
		last = x
		if before == sim.real_tick():
			break
	if steps.keys() != [1.0] or moved < 320:
		return "pasos del Tornado: %s en %d movimientos" % [steps.keys(), moved]
	return true


func test_nadie_fuera_de_sitio_en_tick_0() -> Variant:
	var waiting_prefixes := ["tornado", "flicky_", "laser_", "me", "me_2", "sonic_surprised", "active_2", "island"]
	for sz in [VIEW_16_10, VIEW_16_9]:
		var sim := DeathEggFallSim.new()
		sim.set_side_band(DeathEggFallView.side_band(sz.x))
		var view := DeathEggFallView.new()
		if not view.setup(sim, sz, _get_assets()):
			view.free()
			return "setup() falló en %s" % str(sz)
		var layer_off := view.actors_layer().position
		var screen_rect := Rect2(Vector2.ZERO, Vector2(sz))
		var errors: Array[String] = []
		for id_key in view.actor_sprites().keys():
			var id := String(id_key)
			var is_waiting := false
			for p in waiting_prefixes:
				if id == p or id.begins_with(p):
					is_waiting = true
					break
			if not is_waiting:
				continue
			var sp := view.actor_sprite(id)
			if sp == null or not sp.visible or sp.texture == null:
				continue
			var rect := Rect2(layer_off + sp.position, Vector2(sp.texture.get_width(), sp.texture.get_height()))
			if screen_rect.intersects(rect):
				errors.append("%s visible en tick 0 (%s): %s" % [id, str(sz), str(rect)])
		view.free()
		if not errors.is_empty():
			return "; ".join(errors)
	return true


func test_super_sin_nada_de_hyper() -> Variant:
	var st := _use_form(UserSettings.DoomsdayForm.SUPER)
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	var err := "" if view.setup(sim, VIEW_16_9, _get_assets()) else "setup() falló"
	var ticks := 0
	while err == "" and ticks < MAX_TICKS:
		var sonic := view.actor_sprite("super_sonic")
		if not sonic.visible:
			break
		if sonic.material != null:
			err = "SUPER: Sonic con material en el tick %d" % ticks
		elif view.hyper_stars().visible_count() != 0 or _trail_count(view) != 0:
			err = "SUPER: estrellas o estela visibles en el tick %d" % ticks
		sim.step()
		view.sync()
		ticks += 1
	view.free()
	_restore_form(st)
	return true if err == "" else err


func test_hyper_paleta_estrellas_y_estela_hasta_perder_la_forma() -> Variant:
	var st := _use_form(UserSettings.DoomsdayForm.HYPER)
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	var assets := _get_assets()
	var err := "" if view.setup(sim, VIEW_16_9, assets) else "setup() falló"
	# Referencia sin reinicios: las estrellas de la vista deben ir a su par.
	var ref_stars := HyperStars.new()
	ref_stars.setup(DeathEggFallSim.ESCENA_JSON_PATH)
	var positions: Array[Vector2] = []
	var tints: Dictionary = {}
	var t := 0
	while err == "" and t < MAX_TICKS:
		var sonic := view.actor_sprite("super_sonic")
		if not sonic.visible:
			break
		var anchor := sonic.position + Vector2(assets.image_hotspot(_actor_image(sim, "super_sonic")))
		positions.append(anchor)
		var mat := sonic.material as ShaderMaterial
		if mat == null or mat.shader != HyperPalette.SHADER:
			err = "HYPER: Sonic sin material Hyper en el tick %d" % t
			break
		tints[str(mat.get_shader_parameter("target_tint"))] = true
		view.sync() # Repetir sin avanzar la simulación no adelanta nada.
		ref_stars.tick(anchor + FlightSparklesView.HYPER_CENTER_OFFSET, true)
		if view.hyper_stars().visible_count() != 3:
			err = "HYPER: %d estrellas en el tick %d" % [view.hyper_stars().visible_count(), t]
			break
		for i in 3:
			var star := view.hyper_stars().hyper_sprites[i]
			var ref_star := ref_stars.hyper_sprites[i]
			if star.position != ref_star.position or star.texture.get_size() != ref_star.texture.get_size():
				err = "estrella %d en %s, esperada %s (tick %d)" % [i, str(star.position), str(ref_star.position), t]
		var trail := view.hyper_trail()
		for i in HyperTrail.DELAYS.size():
			var copy := trail.sprites[i]
			var from := t - HyperTrail.DELAYS[i]
			if copy.visible != (from >= 0):
				err = "estela %d visible=%s en el tick %d" % [i, str(copy.visible), t]
			elif from >= 0 and copy.position != positions[from] - Vector2(HyperTrail.SCROLL_OFFSETS_X[i], 0.0):
				err = "estela %d en %s en el tick %d" % [i, str(copy.position), t]
			elif copy.visible and copy.z_index + trail.z_index >= sonic.z_index:
				err = "estela %d no queda detrás de Sonic" % i
		sim.step()
		view.sync()
		t += 1

	if err == "":
		var sonic := view.actor_sprite("super_sonic")
		if sonic.visible or t <= HyperTrail.HISTORY_MAX:
			err = "no se recorrió la fase de Super Sonic: ticks=%d" % t
		elif tints.size() < 2:
			err = "el tinte no cambia"
		elif view.hyper_stars().visible_count() != 0 or _trail_count(view) != 0:
			err = "estrellas o estela siguen al perder la forma"
		elif view.actor_sprite("active_2").material != null:
			err = "Sonic normal quedó con material Hyper"
	ref_stars.free()
	view.free()
	_restore_form(st)
	return true if err == "" else err


func test_hyper_no_cambia_la_simulacion() -> Variant:
	var st := _use_form(UserSettings.DoomsdayForm.SUPER)
	var sim_super := DeathEggFallSim.new()
	var view_super := DeathEggFallView.new()
	var assets := _get_assets()
	var ok := view_super.setup(sim_super, VIEW_16_9, assets)
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.HYPER
	var sim_hyper := DeathEggFallSim.new()
	var view_hyper := DeathEggFallView.new()
	ok = view_hyper.setup(sim_hyper, VIEW_16_9, assets) and ok
	var err := "" if ok else "setup() falló"
	var t := 0
	while err == "" and t < MAX_TICKS and not sim_super.is_finished():
		sim_super.step()
		sim_hyper.step()
		view_super.sync()
		view_hyper.sync()
		if sim_super.actors() != sim_hyper.actors():
			err = "actors() difiere en el tick %d" % t
		t += 1
	view_super.free()
	view_hyper.free()
	_restore_form(st)
	return true if err == "" else err


func test_flickies_entran_a_velocidad_constante() -> Variant:
	var err := ""
	var assets := _get_assets()
	var sim := DeathEggFallSim.new()
	var views: Array[DeathEggFallView] = []
	for entry in ALL_VIEWS:
		var sz: Vector2i = entry["size"]
		var view := DeathEggFallView.new()
		if not view.setup(sim, sz, assets):
			for v: DeathEggFallView in views:
				v.free()
			view.free()
			return "setup() falló en %s" % str(sz)
		views.append(view)
	var starts: Array[Dictionary] = [{}, {}, {}] # view_idx -> id -> posición de salida
	var previous_list: Array[Dictionary] = [{}, {}, {}] # view_idx -> id -> [pos sim, pos dibujada]
	var moved_list: Array[Dictionary] = [{}, {}, {}]
	var t := 0
	while err == "" and t < MAX_TICKS and not sim.is_finished():
		var flickies: Array[Dictionary] = []
		for a in sim.actors():
			if String(a["id"]).begins_with("flicky_"):
				flickies.append(a)
		for vi in ALL_VIEWS.size():
			var sz: Vector2i = ALL_VIEWS[vi]["size"]
			var view: DeathEggFallView = views[vi]
			var layer_pos := view.actors_layer().position
			var view_rect := Rect2(Vector2.ZERO, Vector2(sz))
			var start: Dictionary = starts[vi]
			var previous: Dictionary = previous_list[vi]
			var moved: Dictionary = moved_list[vi]
			for a in flickies:
				var id := String(a["id"])
				var sim_pos: Vector2 = a["position"]
				var sp := view.actor_sprite(id)
				if not start.has(id):
					start[id] = sim_pos
				if sim_pos == start[id]:
					var rect := Rect2(layer_pos + sp.position, sp.texture.get_size())
					if view_rect.intersects(rect):
						err = "%s se ve antes de arrancar en %s: %s" % [id, str(sz), str(rect)]
				elif previous.has(id):
					moved[id] = true
					# Se compara el ancla: la imagen cambia de hotspot al aletear.
					var drawn := sp.position.x + float(assets.image_hotspot(int(a["image"])).x)
					var sim_step: float = sim_pos.x - (previous[id][0] as Vector2).x
					var drawn_step: float = drawn - float(previous[id][1])
					if absf(drawn_step - sim_step) > 1.0:
						err = "%s avanza %s dibujado y %s simulado en %s" % [id, str(drawn_step), str(sim_step), str(sz)]
				previous[id] = [sim_pos, sp.position.x + float(assets.image_hotspot(int(a["image"])).x)]
			if err != "":
				break
		sim.step()
		for view: DeathEggFallView in views:
			view.sync()
		t += 1
	if err == "":
		for vi in ALL_VIEWS.size():
			if moved_list[vi].is_empty():
				err = "ningún Flicky arrancó en %s" % str(ALL_VIEWS[vi]["size"])
				break
	for view: DeathEggFallView in views:
		view.free()
	return true if err == "" else err


static func _actor_image(sim: DeathEggFallSim, id: String) -> int:
	for a in sim.actors():
		if String(a["id"]) == id:
			return int(a["image"])
	return -1


static func _trail_count(view: DeathEggFallView) -> int:
	var n := 0
	for copy in view.hyper_trail().sprites:
		if copy.visible:
			n += 1
	return n


static func _use_form(form: UserSettings.DoomsdayForm) -> UserSettings.DoomsdayForm:
	var previous := UserSettings.active().doomsday_form
	UserSettings.active().doomsday_form = form
	return previous


static func _restore_form(form: UserSettings.DoomsdayForm) -> void:
	UserSettings.active().doomsday_form = form


func test_fundido_cubre_vista_sin_frame_clip_y_sprites_acotados() -> Variant:
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	if not view.setup(sim, VIEW_16_10, _get_assets()):
		view.free()
		return "DeathEggFallView.setup() devolvió false"

	var errors: Array[String] = []
	for entry in ALL_VIEWS:
		var sz: Vector2i = entry["size"]
		var exp_ox: float = float(entry["offset_x"])
		view.set_view_size(sz)
		view.sync()
		var fade := view.fade_rect()
		if not is_equal_approx(view.actors_layer().position.x, exp_ox) or not is_equal_approx(view.clouds_layer().position.x, exp_ox):
			errors.append("frame no centrado en %s: actores_x=%s esperado=%s" % [
				str(sz), str(view.actors_layer().position.x), str(exp_ox)
			])
		if not fade.visible or Rect2(fade.position, fade.size) != Rect2(Vector2.ZERO, Vector2(sz)):
			errors.append("fade no cubre la vista en %s: vis=%s rect=%s" % [
				str(sz), str(fade.visible), str(Rect2(fade.position, fade.size))
			])

	view.set_view_size(VIEW_16_9)
	var saw_laser := {}
	var saw_side_band_cloud := false
	var last_cloud_x := {}
	var sprites_mid := -1
	for i in MAX_TICKS:
		sim.step()
		view.sync()
		if i == 1500:
			sprites_mid = view.sprite_node_count()
		var dict := view.actor_sprites()
		for id_key in dict.keys():
			var id := String(id_key)
			var sp := dict[id_key] as Sprite2D
			if not sp.visible:
				continue
			var is_cloud := id.begins_with("cloud_")
			var expected_parent: Node = view.clouds_layer() if is_cloud else view.actors_layer()
			if sp.get_parent() != expected_parent and errors.size() < 5:
				errors.append("%s en la capa equivocada" % id)
			if id.begins_with("laser_"):
				saw_laser[id] = sp.position.x
			if is_cloud:
				var left := sp.position.x + 53.0
				var right := left + sp.texture.get_width()
				if left < 53.0 or right > 373.0:
					saw_side_band_cloud = true
				if last_cloud_x.has(id) and left - float(last_cloud_x[id]) > 100.0:
					if left < float(VIEW_16_9.x) or float(last_cloud_x[id]) + sp.texture.get_width() > 7.0:
						if errors.size() < 5:
							errors.append("%s saltó a la vista: %s -> %s" % [id, str(last_cloud_x[id]), str(left)])
				last_cloud_x[id] = left
		if sim.is_finished():
			break

	var actors_direct := view.actors_layer().get_parent() == view
	var clouds_free := view.clouds_layer().get_parent() == view
	var final_sprites := view.sprite_node_count()
	view.free()

	if not errors.is_empty():
		return "; ".join(errors)
	if not actors_direct or not clouds_free:
		return "jerarquía de capas incorrecta sin FrameClip: actores=%s nubes=%s" % [str(actors_direct), str(clouds_free)]
	if saw_laser.get("laser_1") != -40.0 or saw_laser.get("laser_2") != -34.0:
		return "rayos fuera de la posición del objeto: %s" % str(saw_laser)
	if not saw_side_band_cloud:
		return "no se verificó ninguna nube extendiéndose en las bandas laterales"
	if final_sprites > MAX_BOUNDED_SPRITES:
		return "número de Sprite2D sin acotar al final: %d (máx %d)" % [final_sprites, MAX_BOUNDED_SPRITES]
	if sprites_mid > 0 and final_sprites > sprites_mid + 30:
		return "Sprite2D siguió creciendo en la segunda mitad: tick1500=%d final=%d" % [sprites_mid, final_sprites]
	return true


func test_flight_no_nombra_la_zona() -> Variant:
	var dir_path := "res://engine/presentation/flight/"
	var files := DirAccess.get_files_at(dir_path)
	if files.is_empty():
		return "no se listaron archivos en %s" % dir_path
	var checked := 0
	for file in files:
		if not file.ends_with(".gd"):
			continue
		checked += 1
		var text := FileAccess.get_file_as_string(dir_path.path_join(file))
		if text.contains("death_egg_fall"):
			return "%s nombra la zona death_egg_fall" % file
	if checked == 0:
		return "no se revisó ningún .gd en %s" % dir_path
	return true
