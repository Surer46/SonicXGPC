extends SceneTree
## T585 / A592: mide en qué se va el tiempo de un tick de juego.
##
## Uso, desde la raíz del repo:
##   C:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path port \
##       --script C:/ruta/al/repo/cosmic/herramientas/mide_tick.gd
##
## Abre cada acto (sin dibujo: setup(..., false, entrada)) y mide:
##   - TICKS ticks seguidos de level.tick() con entrada aleatoria de semilla fija
##     (mediana y p99 en us/tick, con el reloj de Godot alrededor de cada tick);
##   - aparte, REPS llamadas sueltas de player.step(), camara.tick(),
##     water_level.update(), los step() de los objetos agrupados por guion,
##     y los pasos/especiales del nivel (anillos gigantes, ruedas, fin de acto,
##     disparadores y escenas de zona);
##   - las rampas y túneles en su propio bloque (corkscrew_ramp.find_entry,
##     roll_tunnel.update_player/touches, curved_tube.step y demás);
##   - The Doomsday: FlightLevel.tick(), FlightPlayer.tick(), hazards y jefe.
##
## El "resto" es la mediana/p99 del tick menos la suma de las medianas/p99 de
## jugador, objetos, cámara y agua (por diferencia, ver cosmic/MEDIDAS.md).
## Solo mide: no cambia nada del juego ni escribe archivos.

const VIEW := Vector2i(427, 240)
const TICKS := 1800
const REPS := 5000
const SEED := 20261230
const C := preload("res://engine/physics_constants.gd")

const ACTS: Array = [
	["Final Fall 1", "res://levels/final_fall/act_1/final_fall_1.tscn"],
	["Final Fall 2", "res://levels/final_fall/act_2/final_fall_2.tscn"],
	["Peak Panic 1", "res://levels/peak_panic/act_1/peak_panic_1.tscn"],
	["Peak Panic 2", "res://levels/peak_panic/act_2/peak_panic_2.tscn"],
	["Wood Works 1", "res://levels/wood_works/act_1/wood_works_1.tscn"],
	["Wood Works 2", "res://levels/wood_works/act_2/wood_works_2.tscn"],
]

const DOOMSDAY_SCENE := "res://levels/the_doomsday/flight/the_doomsday.tscn"

## Nombres de guion que se informan aparte, en el bloque RAMPAS/TÚNELES.
const RAMP_TUNNEL_STEMS: Array[String] = [
	"corkscrew_ramp", "curved_tube", "roll_tunnel", "loop_interior", "player_ramps",
]


var _inner_map := {}
var _inner_map_built := false


func _initialize() -> void:
	print("mide_tick seed=%d ticks=%d reps=%d godot=%s" % [
		SEED, TICKS, REPS, str(Engine.get_version_info().get("string", "?"))])
	_build_inner_map()
	for act: Array in ACTS:
		_measure_act(str(act[0]), str(act[1]))
	_measure_doomsday()
	quit(0)


## Entrada aleatoria determinista: direcciones, salto con flanco (jump_pressed
## solo al pulsar y jump_held mientras dura), swap y super ocasionales.
func _make_replay(count: int, seed_value: int) -> ReplayInput:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := ReplayInput.new()
	var jump_left := 0
	for _i in count:
		var roll := rng.randf()
		var l := roll < 0.22
		var r := roll >= 0.22 and roll < 0.44
		var u := rng.randf() < 0.06
		var d := rng.randf() < 0.15
		var jp := false
		var jh := false
		if jump_left > 0:
			jh = true
			jump_left -= 1
		elif rng.randf() < 0.06:
			jp = true
			jh = true
			jump_left = rng.randi_range(2, 18)
		var sp := rng.randf() < 0.004
		var su := rng.randf() < 0.004
		out.add(InputState.make(l, r, u, d, jp, jh, sp, su))
	return out


func _pct(sorted_times: Array, p: float) -> float:
	if sorted_times.is_empty():
		return 0.0
	var idx := clampi(int(ceil(p * float(sorted_times.size()))) - 1, 0, sorted_times.size() - 1)
	return float(sorted_times[idx])


func _stats(times: Array) -> Dictionary:
	if times.is_empty():
		return {"n": 0, "mean": 0.0, "p50": 0.0, "p99": 0.0, "min": 0.0, "max": 0.0}
	var s := times.duplicate()
	s.sort()
	var sum := 0.0
	for t in s:
		sum += float(t)
	return {
		"n": s.size(),
		"mean": sum / float(s.size()),
		"p50": _pct(s, 0.5),
		"p99": _pct(s, 0.99),
		"min": float(s[0]),
		"max": float(s[s.size() - 1]),
	}


## Los objetos de clase interna (p. ej. Emitter/Block dentro de icer.gd) tienen
## un GDScript sin resource_path. Se busca su archivo externo cargando los
## guiones de levels/ y comparando las clases internas que exponen.
func _build_inner_map() -> void:
	if _inner_map_built:
		return
	_inner_map_built = true
	_scan_scripts("res://levels")
	_scan_scripts("res://engine/simulation/objects")


func _scan_scripts(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir():
			if entry != "." and entry != ".." and entry != "tests" and entry != ".godot":
				_scan_scripts(dir_path.path_join(entry))
		elif entry.ends_with(".gd"):
			var full := dir_path.path_join(entry)
			var s: Script = load(full) as Script
			if s != null:
				var constants: Dictionary = s.get_script_constant_map()
				for key: Variant in constants:
					var value: Variant = constants[key]
					if value is Script:
						var inner: Script = value as Script
						if inner.resource_path == "":
							_inner_map[inner.get_instance_id()] = full
		entry = dir.get_next()
	dir.list_dir_end()


func _script_path(o: Object) -> String:
	var s: Script = o.get_script() as Script
	if s == null:
		return "<sin guion>"
	var path := s.resource_path
	if path == "":
		var inner_path: String = str(_inner_map.get(s.get_instance_id(), ""))
		if inner_path != "":
			return inner_path + " (clase interna)"
		return "<guion sin ruta>"
	return path


func _es_rampa_tunel(path: String) -> bool:
	var lower := path.to_lower()
	for stem in RAMP_TUNNEL_STEMS:
		if lower.find(stem) >= 0:
			return true
	return false


func _add_script(script_total: Dictionary, script_calls: Dictionary, path: String, dt: int) -> void:
	script_total[path] = int(script_total.get(path, 0)) + dt
	script_calls[path] = int(script_calls.get(path, 0)) + 1


func _cmp_rows(a: Dictionary, b: Dictionary) -> bool:
	if int(a["total"]) != int(b["total"]):
		return int(a["total"]) > int(b["total"])
	return str(a["path"]) < str(b["path"])


func _print_stats_line(prefix: String, label: String, st: Dictionary) -> void:
	print("%s %-22s p50=%.1f p99=%.1f media=%.1f n=%d" % [
		prefix, label, float(st["p50"]), float(st["p99"]), float(st["mean"]), int(st["n"])])


func _collect_objects(level: Level) -> Array:
	var out: Array = []
	var lists: Array = [
		level.springs, level.spikes, level.spiked_rams, level.knux_rocks,
		level.monitors, level.platforms, level.zone_objects, level.badniks,
		level.projectiles, level.boss_platforms, level.bosses, level.lamp_posts,
	]
	for list: Array in lists:
		for o: Variant in list:
			if o != null:
				out.append({"obj": o, "path": _script_path(o)})
	return out


## Final Fall 2 conecta las señales de sus tres escenas a lambdas que capturan
## al propio FinalFallAct2Scenes (ciclo de RefCounted). Se deshacen al cerrar
## para que la herramienta termine sin avisos de objetos filtrados.
func _soltar_ciclos_de_zona(level: Level) -> void:
	if level.zone_scenes == null:
		return
	var zs: Object = level.zone_scenes
	var signals: Array[String] = [
		"sound_requested", "music_requested", "effect_requested",
		"shake_requested", "background_requested",
	]
	for field: String in ["_eggman", "_fang", "_metal"]:
		var sc: Object = zs.get(field) as Object
		if sc == null:
			continue
		for sig in signals:
			if not sc.has_signal(sig):
				continue
			for conn: Dictionary in sc.get_signal_connection_list(sig):
				var cb: Callable = conn["callable"]
				if cb.is_valid():
					sc.disconnect(sig, cb)


func _measure_act(label: String, scene_path: String) -> void:
	print("")
	print("=== ACTO %s ===" % label)
	var input := _make_replay(TICKS, SEED)
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
	var t_open := Time.get_ticks_usec()
	var ok: bool = scene.setup(VIEW, false, input)
	var open_us := Time.get_ticks_usec() - t_open
	var level: Level = scene.get("level")
	if not ok or level == null:
		print("ERROR: no se pudo abrir %s" % scene_path)
		scene.free()
		AudioCatalog.set_zone("")
		return
	print("apertura_ms=%.1f jugadores=%d" % [open_us / 1000.0, level.players.size()])

	# 1. TICKS ticks reales del nivel, cronometrados uno a uno.
	var tick_times: Array = []
	tick_times.resize(TICKS)
	var t_all := Time.get_ticks_usec()
	for i in TICKS:
		var t0 := Time.get_ticks_usec()
		level.tick()
		tick_times[i] = Time.get_ticks_usec() - t0
	var all_us := Time.get_ticks_usec() - t_all
	var tick_st := _stats(tick_times)
	print("TICK1800 total_ms=%.1f media_us=%.1f p50_us=%.1f p99_us=%.1f max_us=%.1f" % [
		all_us / 1000.0, float(tick_st["mean"]), float(tick_st["p50"]),
		float(tick_st["p99"]), float(tick_st["max"])])

	# 2. Subpartes sueltas con el nivel abierto.
	var p: Player = level.players[0]
	var start := Vector2i(level.start_position.x, level.start_position.y)
	var player_st := {"p50": 0.0, "p99": 0.0, "mean": 0.0, "n": 0}
	var player_respawns := 0
	if p != null:
		p.input_source = _make_replay(REPS, SEED + 17)
		PlayerHealth.respawn(p, start.x, start.y)
		var player_times: Array = []
		player_times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			p.step()
			player_times[i] = Time.get_ticks_usec() - t0
			if p.dead or p.gone or p.fell_out or p.drowning or p.time_over \
					or p.game_over or absi(p.x_sub) > 100000000 or absi(p.y_sub) > 100000000:
				PlayerHealth.respawn(p, start.x, start.y)
				player_respawns += 1
		player_st = _stats(player_times)

	var cam_st := {"p50": 0.0, "p99": 0.0, "mean": 0.0, "n": 0}
	if level.camera != null:
		var cam_times: Array = []
		cam_times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			level.camera.tick()
			cam_times[i] = Time.get_ticks_usec() - t0
		cam_st = _stats(cam_times)

	var water_st := {"p50": 0.0, "p99": 0.0, "mean": 0.0, "n": 0}
	if level.water_level != null:
		var water_times: Array = []
		water_times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			level.water_level.update(level.players)
			water_times[i] = Time.get_ticks_usec() - t0
		water_st = _stats(water_times)

	# 3. Objetos: step() de cada uno, agrupado por guion, REPS repeticiones.
	var objs := _collect_objects(level)
	var script_total := {}
	var script_calls := {}
	var obj_samples: Array = []
	obj_samples.resize(REPS)
	for rep in REPS:
		var rep_total := 0
		for e: Dictionary in objs:
			var o: Object = e["obj"]
			if not is_instance_valid(o):
				continue
			var t0 := Time.get_ticks_usec()
			o.call("step", level)
			var dt := Time.get_ticks_usec() - t0
			rep_total += dt
			_add_script(script_total, script_calls, str(e["path"]), dt)

		# Pasos del nivel que no son step(level) de una colección de objetos.
		if not level.giant_rings.is_empty():
			var t0 := Time.get_ticks_usec()
			GiantRing.step_all(level, level.giant_rings)
			var dt := Time.get_ticks_usec() - t0
			rep_total += dt
			_add_script(script_total, script_calls,
				"res://engine/simulation/objects/items/giant_ring.gd (step_all)", dt)
		if not level.wheels.is_empty():
			var wpath := _script_path(level.wheels[0])
			var t0 := Time.get_ticks_usec()
			for w: RotateWheel in level.wheels:
				w.step(level.tick_count)
			var dt := Time.get_ticks_usec() - t0
			rep_total += dt
			_add_script(script_total, script_calls, wpath, dt)
		if level.act_end != null:
			var t0 := Time.get_ticks_usec()
			level.act_end.step(level)
			var dt := Time.get_ticks_usec() - t0
			rep_total += dt
			_add_script(script_total, script_calls,
				"res://engine/simulation/level/act_end.gd", dt)
		if level.triggers != null:
			var t0 := Time.get_ticks_usec()
			level.triggers.step(level)
			var dt := Time.get_ticks_usec() - t0
			rep_total += dt
			_add_script(script_total, script_calls,
				"res://engine/simulation/level/level_triggers.gd", dt)
		if level.zone_scenes != null:
			var zpath := _script_path(level.zone_scenes)
			var t0 := Time.get_ticks_usec()
			level.zone_scenes.call("step", level, level.players,
				Rect2i(Vector2i(level.camera.cam_x, level.camera.view_y()), level.camera.screen_size()))
			var dt := Time.get_ticks_usec() - t0
			rep_total += dt
			_add_script(script_total, script_calls, zpath, dt)
		obj_samples[rep] = rep_total
	var obj_st := _stats(obj_samples)

	_print_stats_line("PARTE", "level.tick", tick_st)
	_print_stats_line("PARTE", "player.step", player_st)
	_print_stats_line("PARTE", "objetos", obj_st)
	_print_stats_line("PARTE", "camara.tick", cam_st)
	_print_stats_line("PARTE", "agua.update", water_st)
	print("  (player.step suelto: reposiciones=%d; medido con Time.get_ticks_usec alrededor de cada llamada)" % player_respawns)
	var parts_p50 := float(player_st["p50"]) + float(obj_st["p50"]) + float(cam_st["p50"]) + float(water_st["p50"])
	var parts_p99 := float(player_st["p99"]) + float(obj_st["p99"]) + float(cam_st["p99"]) + float(water_st["p99"])
	print("PARTE %-22s p50=%.1f p99=%.1f (tick - jugador - objetos - camara - agua)" % [
		"resto", float(tick_st["p50"]) - parts_p50, float(tick_st["p99"]) - parts_p99])

	# 4. Top 10 de guiones por tiempo acumulado (equivalente a TICKS ticks).
	var rows: Array = []
	for path: Variant in script_total:
		var key := str(path)
		var total: int = int(script_total[key])
		var calls: int = int(script_calls[key])
		rows.append({
			"path": key,
			"total": total,
			"calls": calls,
			"per_call": float(total) / maxf(1.0, float(calls)),
			"per_tick": float(total) / float(REPS),
			"instances": int(round(float(calls) / float(REPS))),
		})
	rows.sort_custom(_cmp_rows)
	var tick_p50 := float(tick_st["p50"])
	var rank := 0
	print("TOP10 guiones de objetos (tiempo acumulado normalizado a %d ticks):" % TICKS)
	for row: Dictionary in rows:
		if _es_rampa_tunel(str(row["path"])):
			continue
		rank += 1
		if rank > 10:
			break
		var pct := 100.0 * float(row["per_tick"]) / maxf(0.001, tick_p50)
		var acum := float(row["per_tick"]) * float(TICKS)
		print("TOP%d acum_1800_us=%.1f us_tick=%.2f pct_tick=%.2f llamada_us=%.2f n=%d inst=%d %s" % [
			rank, acum, float(row["per_tick"]), pct, float(row["per_call"]),
			int(row["calls"]), int(row["instances"]), str(row["path"])])

	# 5. Rampas y túneles aparte.
	print("RAMPAS_TUNELES:")
	var any_ramp := false
	for row: Dictionary in rows:
		if not _es_rampa_tunel(str(row["path"])):
			continue
		any_ramp = true
		print("  OBJ us_tick=%.2f llamada_us=%.2f n=%d inst=%d %s" % [
			float(row["per_tick"]), float(row["per_call"]), int(row["calls"]),
			int(row["instances"]), str(row["path"])])
	if p != null and not level.ramps.is_empty():
		any_ramp = true
		PlayerHealth.respawn(p, start.x, start.y)
		p.grounded = true
		p.xsp = 0
		var ramp_times: Array = []
		ramp_times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			CorkscrewRamp.find_entry(p, level.ramps)
			ramp_times[i] = Time.get_ticks_usec() - t0
		var rs := _stats(ramp_times)
		any_ramp = true
		print("  CorkscrewRamp.find_entry rampas=%d p50=%.2f p99=%.2f media=%.2f us/llamada" % [
			level.ramps.size(), float(rs["p50"]), float(rs["p99"]), float(rs["mean"])])
	if p != null and level.roll_tunnel != null and not level.roll_tunnel.is_empty():
		any_ramp = true
		PlayerHealth.respawn(p, start.x, start.y)
		p.grounded = true
		p.xsp = 0
		var up_times: Array = []
		up_times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			level.roll_tunnel.update_player(p)
			up_times[i] = Time.get_ticks_usec() - t0
			if i % 100 == 99:
				PlayerHealth.respawn(p, start.x, start.y)
				p.grounded = true
				p.xsp = 0
		var us := _stats(up_times)
		print("  RollTunnel.update_player p50=%.2f p99=%.2f media=%.2f us/llamada" % [
			float(us["p50"]), float(us["p99"]), float(us["mean"])])
		var touch_times: Array = []
		touch_times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			level.roll_tunnel.touches(RollTunnel.sensor_rect(p))
			touch_times[i] = Time.get_ticks_usec() - t0
		var ts := _stats(touch_times)
		print("  RollTunnel.touches p50=%.2f p99=%.2f media=%.2f us/llamada" % [
			float(ts["p50"]), float(ts["p99"]), float(ts["mean"])])
	if not any_ramp:
		print("  (sin rampas ni túneles en este acto)")

	_soltar_ciclos_de_zona(level)
	scene.free()
	AudioCatalog.set_zone("")


func _measure_doomsday() -> void:
	print("")
	print("=== THE DOOMSDAY ===")
	var input := _make_replay(TICKS, SEED)
	var scene: Node = (load(DOOMSDAY_SCENE) as PackedScene).instantiate()
	var t_open := Time.get_ticks_usec()
	var ok: bool = scene.setup(VIEW, false, input)
	var open_us := Time.get_ticks_usec() - t_open
	var level: FlightLevel = scene.get("level")
	var p: FlightPlayer = scene.get("player")
	if not ok or level == null or p == null:
		print("ERROR: no se pudo abrir %s" % DOOMSDAY_SCENE)
		scene.free()
		AudioCatalog.set_zone("")
		return
	print("apertura_ms=%.1f jugadores=%d" % [open_us / 1000.0, level.players.size()])

	var tick_times: Array = []
	tick_times.resize(TICKS)
	var t_all := Time.get_ticks_usec()
	for i in TICKS:
		var t0 := Time.get_ticks_usec()
		level.tick()
		tick_times[i] = Time.get_ticks_usec() - t0
	var all_us := Time.get_ticks_usec() - t_all
	var tick_st := _stats(tick_times)
	print("TICK1800 total_ms=%.1f media_us=%.1f p50_us=%.1f p99_us=%.1f max_us=%.1f" % [
		all_us / 1000.0, float(tick_st["mean"]), float(tick_st["p50"]),
		float(tick_st["p99"]), float(tick_st["max"])])

	# FlightPlayer.tick() suelto, reiniciando si termina derrotado o vencido.
	p.input_source = _make_replay(REPS, SEED + 31)
	var fp_times: Array = []
	fp_times.resize(REPS)
	var resets := 0
	for i in REPS:
		var t0 := Time.get_ticks_usec()
		p.tick(level.view_size)
		fp_times[i] = Time.get_ticks_usec() - t0
		if p.state == FlightPlayer.State.DEFEATED or p.state == FlightPlayer.State.VICTORY:
			p.reset_entry()
			if p.state == FlightPlayer.State.ENTERING \
					and p.entry_phase == FlightPlayer.EntryPhase.WAITING_BOSS:
				p.begin_entry_fly_in()
			resets += 1
	var fp_st := _stats(fp_times)

	var hazards_st := {"p50": 0.0, "p99": 0.0, "mean": 0.0, "n": 0}
	if level.hazards != null:
		var times: Array = []
		times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			level.hazards.tick(level, level.view_size, level.players)
			times[i] = Time.get_ticks_usec() - t0
		hazards_st = _stats(times)

	var boss_st := {"p50": 0.0, "p99": 0.0, "mean": 0.0, "n": 0}
	if level.boss != null:
		var times: Array = []
		times.resize(REPS)
		for i in REPS:
			var t0 := Time.get_ticks_usec()
			level.boss.tick(level, level.view_size, level.players)
			times[i] = Time.get_ticks_usec() - t0
		boss_st = _stats(times)

	_print_stats_line("PARTE", "FlightLevel.tick", tick_st)
	_print_stats_line("PARTE", "FlightPlayer.tick", fp_st)
	_print_stats_line("PARTE", "FlightHazards.tick", hazards_st)
	_print_stats_line("PARTE", "FlightBoss.tick", boss_st)
	print("  (FlightPlayer.tick suelto: reinicios=%d)" % resets)
	var parts_p50 := float(fp_st["p50"]) + float(hazards_st["p50"]) + float(boss_st["p50"])
	var parts_p99 := float(fp_st["p99"]) + float(hazards_st["p99"]) + float(boss_st["p99"])
	print("PARTE %-22s p50=%.1f p99=%.1f (tick - jugador - hazards - jefe)" % [
		"resto", float(tick_st["p50"]) - parts_p50, float(tick_st["p99"]) - parts_p99])

	scene.free()
	AudioCatalog.set_zone("")
