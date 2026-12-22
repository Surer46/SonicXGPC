extends SceneTree
## Herramienta de medición de carga de zona (A137).
##
## Desglosa en ms el montaje de Final Fall (actos 1 y 2): lectura de cada JSON,
## mapa de colisión, agua, objetos, LevelDecor.build, parallax, vista de
## objetos, HUD y controles. También mide:
## - setup() completo en frío y en reinicio (segunda entrada).
## - Entrada real con tarjeta de acto (montaje repartido): fotograma 0, peor
##   fotograma, total de pasos y reinicio; y cada paso de más de STEP_REPORT_MS
##   con su etapa (A154).
## Termina solo con quit(0).
##
## Uso:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path port \
##       --script res://engine/debug/medir_carga.gd [-- --entrada=1|2]
## --entrada mide solo la entrada repartida de ese acto en un proceso nuevo, que
## es la cifra en frío de verdad (sin recursos cargados por medidas anteriores).

const SCENE_1 := preload("res://levels/final_fall/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/final_fall_2.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const OBJECTS_SCRIPT := preload("res://engine/presentation/level/level_objects_view.gd")

const MANIFEST := "res://assets/final_fall/images/manifest.json"
const WATER := "res://assets/water/water.json"
const DEFAULT_SCREEN := Vector2i(427, 240)
const STEP_REPORT_MS := 15.0
const ENTRY_ARG := "--entrada="


## Se mide en el primer fotograma y no en _initialize(): allí root aún no está
## en el árbol, los hijos no ejecutan _ready() y la carga de las animaciones del
## jugador quedaría fuera de la cuenta.
func _process(_delta: float) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(ENTRY_ARG):
			_measure_entry_only(int(arg.trim_prefix(ENTRY_ARG)))
			quit(0)
			return true
	for act in [1, 2]:
		_measure_act(act)
	quit(0)
	return true


func _measure_entry_only(act: int) -> void:
	var entry := _measure_staged_entry(SCENE_1 if act == 1 else SCENE_2)
	print("=== Entrada en proceso nuevo, acto %d ===" % act)
	_print_ms("frame0", entry["frame0"])
	for slow: Array in entry["slow"]:
		_print_ms("paso_%s" % slow[0], slow[1])
	_print_ms("peor_paso_tras_frame0", entry["worst_step"])
	_print_ms("total", entry["total"])
	print("  pasos=%d" % entry["steps"])


func _measure_act(act: int) -> void:
	var collision := "res://assets/final_fall/collision/act%d.json" % act
	var layout := "res://assets/final_fall/layout/act%d.json" % act
	var frame := 9 if act == 1 else 10
	var scene: PackedScene = SCENE_1 if act == 1 else SCENE_2

	print("=== Final Fall Acto %d ===" % act)
	print("%-28s %10s" % ["parte", "ms"])

	# 1. Lectura pura de cada JSON (sin caché)
	_print_ms("json_collision", _time_json(collision))
	_print_ms("json_layout", _time_json(layout))
	_print_ms("json_manifest", _time_json(MANIFEST))
	_print_ms("json_water", _time_json(WATER))

	# 2. Componentes en frío (cachés limpias)
	LevelDataCache.clear()
	LevelDecor.clear_shared_cache()

	var t0 := Time.get_ticks_usec()
	var cmap := LevelDataCache.get_collision_map(collision)
	_print_ms("collision_map_frio", _ms_since(t0))

	t0 = Time.get_ticks_usec()
	var wr := WaterLevel.load_for_level(frame, WATER)
	_print_ms("water", _ms_since(t0))

	t0 = Time.get_ticks_usec()
	var obj_res := ObjectLoader.load_layout(layout)
	_print_ms("object_loader_frio", _ms_since(t0))

	var decor: Node2D = DECOR_SCRIPT.new()
	t0 = Time.get_ticks_usec()
	decor.build(layout)
	_print_ms("decor_build_frio", _ms_since(t0))
	var decor_sprites := int(decor.sprite_count)
	var decor_tex := int(decor.texture_loads)

	var parallax: Node2D = PARALLAX_SCRIPT.new()
	t0 = Time.get_ticks_usec()
	parallax.build(layout, frame)
	_print_ms("parallax_build", _ms_since(t0))

	var level: Level = LEVEL_SCENE.instantiate()
	level.zone = FinalFallRules.create(act)
	level.screen_size_override = DEFAULT_SCREEN
	t0 = Time.get_ticks_usec()
	level.load_level(collision, WATER, frame, level.zone.start_position, layout)
	_print_ms("level_load_level_caliente", _ms_since(t0))

	t0 = Time.get_ticks_usec()
	var player := level.add_start_player(HumanInput.new())
	_print_ms("add_start_player", _ms_since(t0))

	var objects_view: LevelObjectsView = OBJECTS_SCRIPT.new()
	t0 = Time.get_ticks_usec()
	objects_view.setup(level)
	_print_ms("objects_view_setup", _ms_since(t0))

	var hud := LevelHud.new()
	t0 = Time.get_ticks_usec()
	hud.setup(level, player)
	_print_ms("hud_setup", _ms_since(t0))

	var touch := TouchControls.new()
	t0 = Time.get_ticks_usec()
	touch.setup(level.camera.screen_size())
	_print_ms("touch_setup", _ms_since(t0))

	var audio := LevelAudio.new()
	t0 = Time.get_ticks_usec()
	audio.attach(level)
	_print_ms("audio_attach", _ms_since(t0))

	audio.free()
	touch.free()
	hud.free()
	objects_view.free()
	level.free()
	parallax.free()
	decor.free()
	cmap = null
	wr = []
	obj_res = null

	# 3. setup() completo en frío vs reinicio (caliente)
	LevelDataCache.clear()
	LevelDecor.clear_shared_cache()
	var sc1: Node2D = scene.instantiate()
	t0 = Time.get_ticks_usec()
	sc1.setup(DEFAULT_SCREEN, true, HumanInput.new())
	_print_ms("setup_completo_1_frio", _ms_since(t0))
	sc1.free()

	var sc2: Node2D = scene.instantiate()
	t0 = Time.get_ticks_usec()
	sc2.setup(DEFAULT_SCREEN, true, HumanInput.new())
	_print_ms("setup_completo_2_reinicio", _ms_since(t0))
	sc2.free()

	# 4. Entrada con tarjeta de acto (repartida) en frío y en reinicio
	LevelDataCache.clear()
	LevelDecor.clear_shared_cache()
	var cold_staged := _measure_staged_entry(scene)
	_print_ms("entrada_frio_frame0", cold_staged["frame0"])
	_print_ms("entrada_frio_peor_frame", cold_staged["worst"])
	_print_ms("entrada_frio_total", cold_staged["total"])

	var warm_staged := _measure_staged_entry(scene)
	_print_ms("reinicio_frame0", warm_staged["frame0"])
	_print_ms("reinicio_peor_frame", warm_staged["worst"])
	_print_ms("reinicio_total", warm_staged["total"])

	print("  decor_sprites=%d decor_tex=%d pasos_frio=%d pasos_reinicio=%d" % [
		decor_sprites, decor_tex, cold_staged["steps"], warm_staged["steps"]])
	print("")


func _measure_staged_entry(scene: PackedScene) -> Dictionary:
	var sc: Node2D = scene.instantiate()
	var t0 := Time.get_ticks_usec()
	root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var frame0 := _ms_since(t0)
	var worst := frame0
	var total := frame0
	var steps := 0
	var worst_step := 0.0
	var slow: Array = []
	while not sc.is_staged_setup_complete() and steps < 200:
		var stage: String = sc.staged_stage_name()
		var ts := Time.get_ticks_usec()
		sc.step_staged_setup()
		var dt := _ms_since(ts)
		worst = maxf(worst, dt)
		worst_step = maxf(worst_step, dt)
		if dt >= STEP_REPORT_MS:
			slow.append([stage, dt])
		total += dt
		steps += 1
	root.remove_child(sc)
	sc.free()
	return {"frame0": frame0, "worst": worst, "total": total, "steps": steps,
			"worst_step": worst_step, "slow": slow}


static func _time_json(path: String) -> float:
	var t0 := Time.get_ticks_usec()
	var text := FileAccess.get_file_as_string(path)
	var _data: Variant = JSON.parse_string(text)
	return _ms_since(t0)


static func _ms_since(t0: int) -> float:
	return float(Time.get_ticks_usec() - t0) / 1000.0


static func _print_ms(label: String, ms: float) -> void:
	print("%-28s %10.2f" % [label, ms])
