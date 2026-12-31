extends RefCounted
## A513: el nivel arranca bajo la tarjeta del acto, antes de que el telón lo
## destape. El jugador no tiene el control, nada lo hiere, TIME no corre y los
## efectos callan hasta que el telón empieza a salir.

const ACTS := [
	"res://levels/final_fall/act_1/final_fall_1.tscn",
	"res://levels/final_fall/act_2/final_fall_2.tscn",
	"res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"res://levels/peak_panic/act_2/peak_panic_2.tscn",
	"res://levels/wood_works/act_1/wood_works_1.tscn",
	"res://levels/wood_works/act_2/wood_works_2.tscn",
]
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const PP2 :="res://levels/peak_panic/act_2/peak_panic_2.tscn"
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const CHARACTERS := ["sonic", "tails", "knuckles"]

var _default_reports: Dictionary = {}


static func _open(path: String) -> Node2D:
	var tree := Engine.get_main_loop() as SceneTree
	var sc: Node2D = (load(path) as PackedScene).instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	# Fuera del árbol no hay ventana que seguir.
	sc.set("_follows_window", false)
	return sc


static func _close(sc: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(sc)
	sc.free()
	GameAudio.shared().stop_all()
	AudioCatalog.set_zone("")
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()


## Un fotograma de física sin árbol: primero el nivel, si no está parado, y
## después la tarjeta, en el orden de la escena.
static func _run_card(sc: Node, upto: int) -> void:
	var card: ActCard = sc.get("act_card")
	card.auto_step = false
	var level: Node = sc.get("level")
	while card.tick < upto:
		if level.process_mode != Node.PROCESS_MODE_DISABLED:
			_tick(sc)
		card.step()


static func _tick(sc: Node) -> void:
	sc.get("level").tick()
	var player: Node = sc.get("player")
	var animator := player.get_node_or_null("Animator") as PlayerAnimator
	if animator != null:
		animator.tick()


func _default_report(path: String) -> Dictionary:
	if _default_reports.has(path):
		return _default_reports[path]
	var saved := MenuRoutes.launched_character_id
	var is_act := path != DOOMSDAY
	if is_act:
		MenuRoutes.launched_character_id = "sonic"
	var sc := _open(path)
	var pending: bool = not sc.is_staged_setup_complete()
	var p: Node = sc.get("player")
	var start := Vector2i.ZERO
	var lives := 0
	var dd_start: Array = []
	if is_act:
		start = Vector2i(p.pixel_x(), p.pixel_y())
		lives = p.lives
	else:
		var fl: FlightLevel = sc.level
		var fp: FlightPlayer = sc.player
		dd_start = [fl.hazards.small_timer, fl.boss.entry_ticks, fp.rings, fp.act_time]
	var ticks: Array = []
	_run_card(sc, ActCard.LEVEL_START_TICK - 1)
	ticks.append(sc.get("level").tick_count)
	_run_card(sc, ActCard.LEVEL_START_TICK)
	var staged_at_start: bool = sc.is_staged_setup_complete()
	var tick_at_start: int = sc.level.tick_count
	var stood := false
	if is_act:
		_run_card(sc, ActCard.LEVEL_START_TICK + 2)
		stood = p.grounded or p.board.riding
	_run_card(sc, ActCard.DRIFT_END)
	ticks.append(sc.get("level").tick_count)
	var drift_x := 0
	var drift_frame := 0
	if path == PP2:
		drift_x = p.pixel_x()
		drift_frame = (p.get_node("Animator") as PlayerAnimator).frame
	_run_card(sc, ActCard.END_TICK)
	ticks.append(sc.get("level").tick_count)
	var rep := {
		"pending": pending,
		"staged_at_start": staged_at_start,
		"tick_at_start": tick_at_start,
		"ticks": ticks,
		"start": start,
		"drift_x": drift_x,
		"drift_frame": drift_frame,
	}
	if is_act:
		rep["end_pos"] = Vector2i(p.pixel_x(), p.pixel_y())
		rep["lives"] = lives
		rep["end_lives"] = p.lives
		rep["dead"] = p.dead
		rep["hurt"] = p.hurt
		rep["gone"] = p.gone
		rep["act_time"] = p.act_time
		rep["stood"] = stood
		rep["end_stood"] = p.grounded or p.board.riding
	else:
		var fl: FlightLevel = sc.level
		var fp: FlightPlayer = sc.player
		rep["dd_start"] = dd_start
		rep["dd_end"] = [fl.hazards.small_timer, fl.boss.entry_ticks, fp.rings, fp.act_time]
		fl.tick()
		rep["dd_after"] = fl.boss.entry_ticks
	_close(sc)
	MenuRoutes.launched_character_id = saved
	_default_reports[path] = rep
	return rep


func test_a513_ticks_del_nivel_en_cada_marca() -> Variant:
	if ActCard.LEVEL_START_TICK != 125:
		return "LEVEL_START_TICK = %d" % ActCard.LEVEL_START_TICK
	for path: String in ACTS + [DOOMSDAY]:
		var got: Array = _default_report(path)["ticks"]
		if got != [0, 30, 70]:
			return "%s: ticks %s" % [path.get_file(), str(got)]
	return true


func test_a513_el_montaje_termina_antes_de_arrancar() -> Variant:
	for path: String in ACTS + [DOOMSDAY]:
		var rep := _default_report(path)
		var got := [rep["pending"], rep["staged_at_start"], rep["tick_at_start"]]
		if got != [true, true, 0]:
			return "%s: %s" % [path.get_file(), str(got)]
	return true


func test_a513_peak_panic_2_ya_va_en_la_tabla() -> Variant:
	var rep := _default_report(PP2)
	var x := int((rep["start"] as Vector2i).x)
	var drift_x := int(rep["drift_x"])
	var drift_frame := int(rep["drift_frame"])
	var got := [drift_x > x, drift_frame != 0]
	var detail := "x %d -> %d, cuadro %d" % [x, drift_x, drift_frame]
	return true if got == [true, true] else detail


## Los 70 ticks sin control dejan a cada personaje como empezó.
func test_a513_sin_tocar_nada_nadie_sufre_dano() -> Variant:
	var saved := MenuRoutes.launched_character_id
	var errors: Array[String] = []
	for path: String in ACTS:
		for id: String in CHARACTERS:
			if id == "sonic":
				var rep := _default_report(path)
				var moved := (rep["end_pos"] as Vector2i) - (rep["start"] as Vector2i)
				print("A513 %s %s: (%d, %d) px" % [path.get_file(), id, moved.x, moved.y])
				if bool(rep["dead"]) or bool(rep["hurt"]) or bool(rep["gone"]) \
						or int(rep["end_lives"]) != int(rep["lives"]) or int(rep["act_time"]) != 0:
					errors.append("%s %s: dead=%s hurt=%s t=%d" % [path.get_file(), id,
							rep["dead"], rep["hurt"], int(rep["act_time"])])
				if bool(rep["stood"]) and not bool(rep["end_stood"]):
					errors.append("%s %s: se quedó en el aire" % [path.get_file(), id])
				continue
			MenuRoutes.launched_character_id = id
			var sc := _open(path)
			var p: Player = sc.player
			var start := Vector2i(p.pixel_x(), p.pixel_y())
			var lives := p.lives
			# Antes del primer tick grounded no dice nada: en Final Fall 1
			# Sonic y Tails empiezan cayendo del cielo.
			_run_card(sc, ActCard.LEVEL_START_TICK + 2)
			var stood := p.grounded or p.board.riding
			_run_card(sc, ActCard.END_TICK)
			var moved := Vector2i(p.pixel_x(), p.pixel_y()) - start
			print("A513 %s %s: (%d, %d) px" % [path.get_file(), id, moved.x, moved.y])
			if p.dead or p.hurt or p.gone or p.lives != lives or p.act_time != 0:
				errors.append("%s %s: dead=%s hurt=%s t=%d" % [path.get_file(), id,
						p.dead, p.hurt, p.act_time])
			if stood and not (p.grounded or p.board.riding):
				errors.append("%s %s: se quedó en el aire" % [path.get_file(), id])
			_close(sc)
	MenuRoutes.launched_character_id = saved
	return true if errors.is_empty() else "; ".join(errors)


func test_a513_el_control_llega_al_acabar_la_tarjeta() -> Variant:
	var sc := _open(FF2)
	var p: Player = sc.player
	var x := p.pixel_x()
	Input.action_press("jump")
	Input.action_press("move_right")
	_run_card(sc, ActCard.END_TICK)
	var during := [p.pixel_x() - x, p.jumping, p.act_time]
	_tick(sc)
	var first := [p.gsp > 0, p.act_time]
	for i in 10:
		_tick(sc)
	var held := [p.jumping, p.grounded]
	Input.action_release("jump")
	_tick(sc)
	Input.action_press("jump")
	_tick(sc)
	var again := p.jumping
	Input.action_release("jump")
	Input.action_release("move_right")
	_close(sc)
	var got := [during, first, held, again]
	var want := [[0, false, 0], [true, 1], [false, true], true]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


func test_a513_nada_hiere_en_la_presentacion() -> Variant:
	var sc := _open(FF1)
	var p: Player = sc.player
	var level: Level = sc.level
	_run_card(sc, ActCard.LEVEL_START_TICK)
	p.rings = 5
	p.air_left = 3
	PlayerHealth.hurt(p, p.pixel_x() + 10, level)
	var touched := PlayerHealth.touch_chk_hurt2(p, p.pixel_x() + 10, level)
	PlayerHealth.kill(p)
	_tick(sc)
	var during := [p.dead, p.hurt, touched, p.rings, p.air_left]
	_run_card(sc, ActCard.END_TICK)
	PlayerHealth.kill(p)
	var got := [during, p.dead]
	var want := [[false, false, false, 5, PhysicsConstants.AIR_START], true]
	_close(sc)
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


func test_a513_reaparecer_en_checkpoint_hace_lo_mismo() -> Variant:
	var sc := _open(FF1)
	var p: Player = sc.player
	var level: Level = sc.level
	_run_card(sc, ActCard.END_TICK)
	p.act_time = 600
	level.lamp_posts[0].activate(p, level)
	var cp: LampPost.Checkpoint = level.checkpoints[p.get_instance_id()]
	level.restart_from_checkpoint(p)
	var card: ActCard = sc.act_card
	var ticks := level.tick_count
	var got: Array = [card.tick]
	Input.action_press("jump")
	Input.action_press("move_right")
	for mark: int in [ActCard.LEVEL_START_TICK - 1, ActCard.DRIFT_END, ActCard.END_TICK]:
		_run_card(sc, mark)
		got.append(level.tick_count - ticks)
	got.append_array([p.act_time - cp.time, p.jumping, p.pixel_x() - cp.x])
	_tick(sc)
	got.append(p.act_time - cp.time)
	Input.action_release("jump")
	Input.action_release("move_right")
	_close(sc)
	var want := [0, 0, 30, 70, 0, false, 0, 1]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


func test_a513_efectos_callados_hasta_que_sale_el_telon() -> Variant:
	GameAudio.shared().stop_all()
	var sc := _open(FF1)
	_run_card(sc, ActCard.DRIFT_END - 1)
	var la := sc.get_node("LevelAudio") as LevelAudio
	var audio := GameAudio.shared()
	la.play(SampleNames.RING)
	la.play("Sound_TailsFly")
	la.play("Sound_TailsFlyTired")
	la.stop("Sound_TailsFlyTired")
	var muted := [audio.sample_count(SampleNames.RING), audio.sample_count("Sound_TailsFly"),
			audio.effects_paused()]
	_run_card(sc, ActCard.DRIFT_END)
	var open := [audio.sample_count(SampleNames.RING), audio.sample_count("Sound_TailsFly"),
			audio.sample_count("Sound_TailsFlyTired"), audio.effects_paused(), sc.is_presenting()]
	la.play(SampleNames.RING)
	open.append(audio.sample_count(SampleNames.RING))
	_close(sc)
	var got := [muted, open]
	var want := [[0, 0, true], [0, 1, 0, false, true, 1]]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


## Peligros y jefe no cuentan ticks bajo la tarjeta: atacan cuando antes.
func test_a513_doomsday_peligros_y_jefe_esperan() -> Variant:
	var rep := _default_report(DOOMSDAY)
	var start: Array = rep["dd_start"]
	var end: Array = rep["dd_end"]
	var after: int = rep["dd_after"]
	if start != end or after != 1:
		return "antes %s, al acabar %s, entry_ticks %d" % [str(start), str(end), after]
	return true
