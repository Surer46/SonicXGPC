extends RefCounted
## A271: fundido a negro antes de la tarjeta de un acto, y presentación otra vez
## al reaparecer (CHECKPOINT de la pausa o muerte).

const FF1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const DOOMSDAY := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const MAX_ADVANCES := 20000


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _open(packed: PackedScene) -> Node2D:
	var tree := Engine.get_main_loop() as SceneTree
	var sc: Node2D = packed.instantiate()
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
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()


static func _cards(sc: Node) -> int:
	var n := 0
	for child in sc.get_children():
		if child is ActCard and not child.is_queued_for_deletion():
			n += 1
	return n


static func _finish_card(sc: Node) -> void:
	var card: ActCard = sc.get("act_card")
	card.auto_step = false
	for i in ActCard.END_TICK:
		card.step()


static func _key(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return ev


func test_a271_el_negro_es_total_antes_de_cambiar_con_todo_cargado() -> Variant:
	LevelGate.reset()
	var tree := Engine.get_main_loop() as SceneTree
	var path := FF1.resource_path
	LevelGate.prepare(path)
	var i := 0
	while not LevelGate.job().is_done() and i < MAX_ADVANCES:
		LevelGate.job().advance()
		OS.delay_msec(1)
		i += 1
	# Una cinemática saltada: sigue en pantalla con su música.
	var previous := tree.current_scene
	var cutscene := Node.new()
	tree.root.add_child(cutscene)
	tree.current_scene = cutscene
	GameAudio.shared().play_music("final_fall_act_1")
	LevelGate.go(tree, path)
	var gate: LevelGate = null
	for child in tree.root.get_children():
		if child is LevelGate:
			gate = child
	var msg := ""
	if gate == null:
		msg = "con todo cargado cambió sin fundido"
	elif cutscene.process_mode != Node.PROCESS_MODE_DISABLED:
		msg = "la escena que se deja sigue avanzando"
	elif GameAudio.shared().is_music_playing():
		msg = "la escena que se deja sigue sonando"
	elif gate.veil_color() != Color(Color.BLACK, 0.0):
		msg = "la capa no empieza negra transparente: %s" % str(gate.veil_color())
	var frame := 0
	var last := 0.0
	while msg == "" and not gate.advance_fade():
		frame += 1
		var c := gate.veil_color()
		if Color(c, 1.0) != Color.BLACK or not is_equal_approx(c.a - last, 1.0 / LevelGate.CARD_FADE_FRAMES):
			msg = "fotograma %d: %s" % [frame, str(c)]
		last = c.a
		if frame > LevelGate.CARD_FADE_FRAMES:
			msg = "el fundido no termina"
	if msg == "" and (frame != LevelGate.CARD_FADE_FRAMES or gate.veil_color() != Color.BLACK):
		msg = "cambió en el fotograma %d con %s" % [frame, str(gate.veil_color())]
	if gate != null:
		gate.free()
	tree.current_scene = previous
	tree.root.remove_child(cutscene)
	cutscene.free()
	GameAudio.shared().stop_all()
	LevelGate.reset()
	return true if msg == "" else msg


func test_a271_checkpoint_oscurece_recoloca_y_presenta_una_vez() -> Variant:
	var sc := _open(FF1)
	_finish_card(sc)
	var level: Level = sc.level
	var player: Player = sc.player
	level.lamp_posts[0].activate(player, level)
	var cp: LampPost.Checkpoint = level.checkpoints[player.get_instance_id()]
	player.set_pixel_position(cp.x + 300, cp.y)
	player.lives = 3
	player.rings = 12
	var pause := sc.get_node("LevelPause") as LevelPause
	var menu := pause.menu
	menu.open()
	for i in menu.row_ids().size():
		if menu.selected_id() == "checkpoint":
			break
		menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_ENTER))
	var msg := ""
	var frames := 0
	var alpha := 0.0
	while msg == "" and _cards(sc) == 0 and frames <= LevelGate.CARD_FADE_FRAMES + 1:
		if player.pixel_x() != cp.x + 300 or level.process_mode != Node.PROCESS_MODE_DISABLED:
			msg = "se movió o avanzó antes de estar en negro (fotograma %d)" % frames
		elif menu.open():
			msg = "la pausa se abrió durante el fundido"
		alpha = sc.curtain_alpha()
		sc._physics_process(0.0)
		frames += 1
	if msg == "" and alpha != 1.0:
		msg = "recolocó con el telón en %f" % alpha
	if msg == "":
		var got := [_cards(sc), sc.act_card.tick, player.pixel_x(), player.pixel_y(),
				player.act_time, player.lives, player.rings,
				level.process_mode == Node.PROCESS_MODE_DISABLED, sc.is_presenting(),
				sc.touch_controls.suppressed, menu.open()]
		var res: Variant = _expect("tarjeta", got,
				[1, 0, cp.x, cp.y, cp.time, 3, 0, true, true, true, false])
		if typeof(res) != TYPE_BOOL:
			msg = res
	if msg == "":
		_finish_card(sc)
		var res: Variant = _expect("control de vuelta",
				[level.process_mode, sc.is_presenting(), sc.touch_controls.suppressed],
				[Node.PROCESS_MODE_INHERIT, false, false])
		if typeof(res) != TYPE_BOOL:
			msg = res
	_close(sc)
	return true if msg == "" else msg


## Como al caer muerto por debajo del nivel: empieza la espera.
static func _fall_dead(p: Player) -> void:
	PlayerHealth.kill(p)
	PlayerHealth.consume_life(p)


## Mata al jugador y avanza hasta que reaparece, mirando el telón.
static func _die(sc: Node2D) -> String:
	var level: Level = sc.level
	var player: Player = sc.player
	_fall_dead(player)
	var alpha := 0.0
	var ticks := 0
	while player.gone and ticks <= PhysicsConstants.RESTART_COUNTDOWN:
		alpha = sc.curtain_alpha()
		level.tick()
		ticks += 1
	if player.gone:
		return "no reapareció"
	if ticks != PhysicsConstants.RESTART_COUNTDOWN:
		return "la espera cambió: %d ticks" % ticks
	if alpha != 1.0:
		return "reapareció con el telón en %f" % alpha
	if _cards(sc) != 1 or sc.act_card.tick != 0:
		return "tarjetas tras reaparecer: %d" % _cards(sc)
	if level.process_mode != Node.PROCESS_MODE_DISABLED or sc.curtain_alpha() != 0.0:
		return "nivel sin detener o telón puesto"
	return ""


func test_a271_muerte_con_y_sin_lamp_post() -> Variant:
	var sc := _open(FF1)
	_finish_card(sc)
	var level: Level = sc.level
	var player: Player = sc.player
	var msg := _die(sc)
	if msg == "" and Vector2i(player.pixel_x(), player.pixel_y()) != level.start_position:
		msg = "sin Lamp Post no volvió al inicio"
	if msg == "":
		_finish_card(sc)
		if level.process_mode != Node.PROCESS_MODE_INHERIT:
			msg = "no devolvió el control"
	if msg == "":
		level.lamp_posts[0].activate(player, level)
		var cp: LampPost.Checkpoint = level.checkpoints[player.get_instance_id()]
		msg = _die(sc)
		if msg == "" and [player.pixel_x(), player.pixel_y(), player.act_time] != [cp.x, cp.y, cp.time]:
			msg = "con Lamp Post: %d,%d t=%d" % [player.pixel_x(), player.pixel_y(), player.act_time]
	_close(sc)
	return true if msg == "" else msg


func test_a271_otro_jugador_y_nivel_suelto_sin_tarjeta() -> Variant:
	var sc := _open(FF1)
	_finish_card(sc)
	var level: Level = sc.level
	var other := level.add_player(ReplayInput.new(), level.start_position.x, level.start_position.y)
	_fall_dead(other)
	for i in PhysicsConstants.RESTART_COUNTDOWN:
		level.tick()
	var msg := ""
	if other.gone or _cards(sc) != 0:
		msg = "otro jugador: gone=%s tarjetas=%d" % [str(other.gone), _cards(sc)]
	_close(sc)
	if msg != "":
		return msg

	var loose: Node2D = FF1.instantiate()
	loose.setup(Vector2i.ZERO, true, ReplayInput.new())
	_fall_dead(loose.player)
	for i in PhysicsConstants.RESTART_COUNTDOWN:
		loose.level.tick()
	if loose.player.gone or _cards(loose) != 0 or loose.curtain_alpha() != 0.0 \
			or loose.level.process_mode == Node.PROCESS_MODE_DISABLED:
		msg = "nivel suelto: gone=%s tarjetas=%d" % [str(loose.player.gone), _cards(loose)]
	loose.free()
	return true if msg == "" else msg


func test_a271_doomsday_presenta_al_reiniciar() -> Variant:
	var sc := _open(DOOMSDAY)
	_finish_card(sc)
	sc.level.restart_level()
	var got := [_cards(sc), sc.level.process_mode == Node.PROCESS_MODE_DISABLED,
			sc.touch_controls.suppressed]
	_finish_card(sc)
	got.append_array([sc.level.process_mode == Node.PROCESS_MODE_DISABLED,
			sc.touch_controls.suppressed])
	_close(sc)
	return _expect("Doomsday", got, [1, true, true, false, false])


## Al volver de una fase especial el acto se presenta como con CHECKPOINT: el
## nivel espera a la tarjeta y el jugador sale junto al anillo con su reloj.
func test_a328_la_vuelta_de_la_fase_presenta_el_acto() -> Variant:
	var ticket := EmeraldTrip.Ticket.new()
	ticket.act_scene = FF1.resource_path
	ticket.position = Vector2i(400, 400)
	ticket.act_time = 1234
	ticket.returning = true
	ticket.emeralds.resize(SpecialStageConstants.STAGE_COUNT)
	EmeraldTrip.ticket = ticket
	var sc := _open(FF1)
	sc.flush_staged_setup()
	var got := [_cards(sc), sc.level.process_mode == Node.PROCESS_MODE_DISABLED,
			sc.touch_controls.suppressed]
	_finish_card(sc)
	got.append_array([_cards(sc), sc.level.process_mode == Node.PROCESS_MODE_DISABLED,
			sc.touch_controls.suppressed, sc.player.pixel_x(), sc.player.act_time])
	_close(sc)
	EmeraldTrip.reset()
	return _expect("vuelta de la fase", got, [1, true, true, 0, false, false, 400, 1234])
