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


static func _ticks_at_marks(path: String) -> String:
	var sc := _open(path)
	var got: Array = []
	for mark: int in [ActCard.LEVEL_START_TICK - 1, ActCard.DRIFT_END, ActCard.END_TICK]:
		_run_card(sc, mark)
		got.append(sc.get("level").tick_count)
	_close(sc)
	return "" if got == [0, 30, 70] else "%s: ticks %s" % [path.get_file(), str(got)]


func test_a513_ticks_del_nivel_en_cada_marca() -> Variant:
	if ActCard.LEVEL_START_TICK != 125:
		return "LEVEL_START_TICK = %d" % ActCard.LEVEL_START_TICK
	for path: String in ACTS + [DOOMSDAY]:
		var msg := _ticks_at_marks(path)
		if msg != "":
			return msg
	return true


func test_a513_el_montaje_termina_antes_de_arrancar() -> Variant:
	for path: String in ACTS + [DOOMSDAY]:
		var sc := _open(path)
		var pending: bool = not sc.is_staged_setup_complete()
		_run_card(sc, ActCard.LEVEL_START_TICK)
		var got := [pending, sc.is_staged_setup_complete(), sc.level.tick_count]
		_close(sc)
		if got != [true, true, 0]:
			return "%s: %s" % [path.get_file(), str(got)]
	return true


func test_a513_peak_panic_2_ya_va_en_la_tabla() -> Variant:
	var sc := _open(PP2)
	var player: Player = sc.player
	var x := player.pixel_x()
	_run_card(sc, ActCard.DRIFT_END)
	var animator := player.get_node("Animator") as PlayerAnimator
	var got := [player.pixel_x() > x, animator.frame != 0]
	var detail := "x %d -> %d, cuadro %d" % [x, player.pixel_x(), animator.frame]
	_close(sc)
	return true if got == [true, true] else detail


## Los 70 ticks sin control dejan a cada personaje como empezó.
func test_a513_sin_tocar_nada_nadie_sufre_dano() -> Variant:
	var saved := MenuRoutes.launched_character_id
	var errors: Array[String] = []
	for path: String in ACTS:
		for id: String in CHARACTERS:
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
	var sc := _open(DOOMSDAY)
	var level: FlightLevel = sc.level
	var p: FlightPlayer = sc.player
	var start := [level.hazards.small_timer, level.boss.entry_ticks, p.rings, p.act_time]
	_run_card(sc, ActCard.END_TICK)
	var end := [level.hazards.small_timer, level.boss.entry_ticks, p.rings, p.act_time]
	level.tick()
	var after: int = level.boss.entry_ticks
	_close(sc)
	if start != end or after != 1:
		return "antes %s, al acabar %s, entry_ticks %d" % [str(start), str(end), after]
	return true
