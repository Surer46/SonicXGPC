extends RefCounted
## A250: tiempos, nubes, rayos, velo, Tornado y final de The Destruction of
## Angel Island medidos contra la demo de 2007.

const D := preload("res://levels/angel_island_destruction/angel_island_destruction_data.gd")
const VIEW := Vector2i(320, 240)
const SEEDS: Array[int] = [1, 7, 42, 2007, 9999]
const MAX_TICKS := 1400


static func _new_sim(seed_val: int = D.DEFAULT_SEED) -> AngelIslandDestructionSim:
	var sim := AngelIslandDestructionSim.new()
	sim.reset(seed_val)
	return sim


static func _new_scene() -> AngelIslandDestruction:
	var sc := AngelIslandDestruction.new()
	sc.auto_change_scene = false
	sc.auto_step = false
	sc.setup(VIEW, false, GameAudio.shared(), D.DEFAULT_SEED)
	return sc


static func _fusion_vector(dir: int) -> Vector2:
	var angle := float(dir) * TAU / 32.0
	return Vector2(cos(angle), -sin(angle))


func test_resplandor_en_el_paso_66() -> Variant:
	var sim := _new_sim()
	while sim.glow_started_tick() < 0 and sim.tick_count() < MAX_TICKS:
		sim.step()
	if sim.glow_started_tick() != 792:
		return "resplandor en t=%d, medido en el vídeo 792" % sim.glow_started_tick()
	return true


func test_velocidad_de_cada_nube() -> Variant:
	var sim := _new_sim()
	var expected := {"cloud_1": 3.75, "cloud_3": 2.5, "cloud_5": 1.25}
	var before := {}
	for id: String in expected:
		before[id] = sim._get_actor(id).x
	for _i in 40:
		sim.step()
	for id: String in expected:
		var moved := fposmod(float(before[id]) - sim._get_actor(id).x, 320.0)
		var want := fposmod(float(expected[id]) * 40.0, 320.0)
		if not is_equal_approx(moved, want):
			return "%s avanzó %.3f en 40 ticks, esperado %.3f" % [id, moved, want]
	return true


func test_rayos_apuntan_hacia_fuera() -> Variant:
	for seed_val: int in SEEDS:
		var sim := _new_sim(seed_val)
		var seen := {}
		while sim.tick_count() < 700:
			sim.step()
			var de := sim._get_actor("death_egg")
			for a in sim.actors():
				if a.handle != D.HANDLE_STREEK or seen.has(a.id):
					continue
				seen[a.id] = a.anim_dir
				var off := Vector2(a.x - de.x, a.y - de.y)
				if _fusion_vector(a.anim_dir).dot(off) <= 0.0:
					return "semilla %d: rayo %s con dirección %d en %s apunta hacia dentro" % [
						seed_val, a.id, a.anim_dir, str(off)]
		if seen.size() != 14:
			return "semilla %d: %d rayos, esperado uno cada 48 ticks (14)" % [seed_val, seen.size()]
	return true


## El hotspot de cada dirección queda en el extremo interior del rayo.
func test_hotspot_de_cada_direccion_del_rayo() -> Variant:
	var data := AngelIslandDestructionData.new()
	data.load()
	var assets := FlightSceneAssets.load_from_json(D.DEMO_ESCENA_JSON)
	var st := AngelIslandDestructionActor.create("st", D.HANDLE_STREEK,
			AngelIslandDestructionActor.SOURCE_DEMO, 0.0, 0.0, 0, "add", 1.0)
	for dir in 32:
		data.setup_anim(st, 0, dir, 11, true)
		var frames := data.anim_frames(st)
		var image := int(frames[frames.size() - 1])
		var tex := assets.load_image_texture(image)
		if tex == null:
			return "falta la imagen %d" % image
		var reach := tex.get_size() * 0.5 - Vector2(assets.image_hotspot(image))
		if _fusion_vector(dir).dot(reach) <= 0.0:
			return "dirección %d: la imagen %d se extiende hacia %s" % [dir, image, str(reach)]
	return true


func test_orden_del_velo_y_del_tornado() -> Variant:
	var sc := _new_scene()
	var sim := sc.sim()
	var view := sc.view()
	while sim.whiteout_tick() < 0 and sim.tick_count() < MAX_TICKS:
		sc.step()
	sc.step()
	var veil := view.actor_sprite("veil_ao8")
	var egg := view.actor_sprite("death_egg")
	var err := ""
	if veil == null or not veil.visible or egg == null:
		err = "falta el velo o el Death Egg en el rayo final"
	elif veil.z_index >= egg.z_index or veil.z_index <= view.perspective_rect().z_index:
		err = "el velo (z=%d) debe ir entre las nubes y el Death Egg (z=%d)" % [
			veil.z_index, egg.z_index]
	for id: String in ["deb1", "deb2", "deb3", "deb4", "deb5"]:
		if err != "":
			break
		var island := view.actor_sprite(id)
		if island.z_index <= veil.z_index:
			err = "el velo tapa la isla %s" % id
	sc.free()
	if err != "":
		return err
	for z: int in [D.Z_GLOW_AO3, D.Z_FLASH_AO4, D.Z_BAR_AO5]:
		if D.Z_TORNADO >= z or D.Z_TORNADO_EXPLOSION >= z:
			return "el Tornado debe quedar por detrás del resplandor, destello y rayo"
	return true


## Píxeles de la vista (320x240) que pinta un sprite, sin contar la escala.
static func _pixels(sp: Sprite2D) -> Dictionary:
	var out := {}
	if sp == null or not sp.visible or sp.texture == null:
		return out
	var image := sp.texture.get_image()
	var size := Vector2i(Vector2(image.get_size()) * sp.scale)
	for y in size.y:
		for x in size.x:
			var from := Vector2i(Vector2(x, y) / sp.scale)
			if image.get_pixelv(from).a > 0.0:
				out[Vector2i(sp.position) + Vector2i(x, y)] = true
	return out


static func _shared(a: Dictionary, b: Dictionary) -> int:
	return a.keys().filter(func(at: Vector2i) -> bool: return b.has(at)).size()


## A340: el Tornado espera oculto tras la isla del centro, sale de detrás de ella
## y pasa por delante de cualquier otra que toque.
func test_tornado_sale_de_detras_de_la_isla_central() -> Variant:
	var sc := _new_scene()
	var view := sc.view()
	var err := ""
	var crossed := {}
	while sc.sim().tornado_state() != AngelIslandDestructionSim.TornadoState.EXITED and err == "":
		sc.step()
		var t := sc.sim().tick_count()
		if t % 10 != 0:
			continue
		var tor := view.actor_sprite("tornado")
		var body := _pixels(tor)
		if t < D.TORNADO_DEPART_TICK and _shared(body, _pixels(view.actor_sprite("deb5"))) != body.size():
			err = "t=%d: el Tornado asoma mientras espera" % t
		for piece: String in ["tornado", "tornado_exp"]:
			var sp := view.actor_sprite(piece)
			var pixels := _pixels(sp)
			for id: String in ["deb1", "deb2", "deb3", "deb4", "deb5"]:
				var island := view.actor_sprite(id)
				if pixels.is_empty() or _shared(pixels, _pixels(island)) == 0:
					continue
				crossed[id] = true
				if (island.z_index > sp.z_index) != (id == "deb5"):
					err = "t=%d: orden de %s y %s" % [t, piece, id]
	sc.free()
	if err == "" and not (crossed.has("deb4") and crossed.has("deb5")):
		err = "islas que toca: %s" % [crossed.keys()]
	return true if err == "" else err


func test_el_sonido_final_acaba_antes_de_salir() -> Variant:
	var id := AudioCatalog.find_id(SampleNames.AID_FINAL_FLASH)
	var sound_ticks := ceili(AudioCatalog.duration_seconds(id) * 60.0)
	if sound_ticks < 60:
		return "duración del sonido final no leída: %d ticks" % sound_ticks
	var sc := _new_scene()
	var sim := sc.sim()
	var err := ""
	var bar_gone_tick := -1
	while not sim.is_finished() and sim.tick_count() < MAX_TICKS:
		sc.step()
		if sim.whiteout_tick() >= 0 and bar_gone_tick < 0 and sim._get_actor("bar_ao5") == null:
			bar_gone_tick = sim.tick_count()
		if bar_gone_tick >= 0 and not sc.view().whiteout_rect().visible:
			err = "el blanco se fue en t=%d antes de salir" % sim.tick_count()
			break
	# El último paso es el que termina: su tick es tick_count() - 1.
	var held := sim.tick_count() - 1 - sim.whiteout_tick()
	if err == "" and (not sim.is_finished() or held < sound_ticks):
		err = "la escena sale %d ticks tras el rayo; el sonido dura %d" % [held, sound_ticks]
	elif err == "" and held > sound_ticks + 2:
		err = "la escena espera %d ticks de más" % (held - sound_ticks)
	sc.free()
	return true if err == "" else err


func test_skip_sale_al_momento_con_el_blanco() -> Variant:
	var sc := _new_scene()
	var req: Array[String] = []
	sc.next_scene_requested.connect(func(p: String) -> void: req.append(p))
	while sc.sim().whiteout_tick() < 0 and sc.sim().tick_count() < MAX_TICKS:
		sc.step()
	sc.skip()
	var ok := sc.is_finished() and sc.sim().is_finished() and req.size() == 1
	sc.free()
	return true if ok else "SKIP no salió al momento: req=%s" % str(req)
