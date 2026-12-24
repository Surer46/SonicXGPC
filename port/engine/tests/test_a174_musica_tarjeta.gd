extends RefCounted
## A174: la música del nivel empieza con la tarjeta del acto.
##
## Con las escenas reales: la música suena con la tarjeta en su primer tick y el
## nivel aún parado, no se reinicia al terminar la tarjeta, ningún efecto suena
## durante ella, el menú de pausa la congela y la reanuda en el mismo punto y
## RESTART la empieza de nuevo con la tarjeta.

const FF1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const FF2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const DOOMSDAY := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _key(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return ev


## Lleva la selección de la lista principal a id y la acepta.
static func _choose(menu: PauseMenu, id: String) -> void:
	for _i in menu.row_ids().size():
		if menu.selected_id() == id:
			break
		menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_ENTER))


static func _open(tree: SceneTree, packed: PackedScene) -> Node2D:
	var sc: Node2D = packed.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	return sc


static func _close(tree: SceneTree, sc: Node) -> void:
	tree.root.remove_child(sc)
	sc.free()


static func _audio_of(sc: Node) -> LevelAudio:
	return sc.get_node_or_null("LevelAudio") as LevelAudio


## Primeras etapas del montaje, hasta la de la música (A244: antes va la de
## pedir los sonidos y la música espera a que su lectura en hilo termine).
static func _step_until_music(sc: Node) -> void:
	var guard := 0
	while _audio_of(sc) == null and guard < 200:
		sc.step_staged_setup()
		OS.delay_msec(1)
		guard += 1


## Termina la tarjeta paso a paso (sin depender de fotogramas reales).
static func _finish_card(sc: Node) -> void:
	var card: ActCard = sc.get("act_card")
	if card == null:
		return
	card.auto_step = false
	var guard := 0
	while card.tick < ActCard.END_TICK and guard < ActCard.END_TICK + 2:
		card.step()
		guard += 1


func test_musica_con_la_tarjeta_en_escenas_reales() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	GameAudio.shared().stop_all()
	var res: Variant = true
	# [escena, pista al empezar, volumen, ¿montaje repartido?]
	var casos := [
		[FF1, "final_fall_act_1", 80, true],
		[FF2, "final_fall_act_1", 80, true],
		[DOOMSDAY, "doomsday_2007", 64, false],
	]
	for caso: Array in casos:
		if typeof(res) != TYPE_BOOL:
			break
		var sc := _open(tree, caso[0] as PackedScene)
		var card: ActCard = sc.get("act_card")
		var level: Node = sc.get("level")
		if card == null:
			res = "sin tarjeta en %s" % str((caso[0] as PackedScene).resource_path)
			_close(tree, sc)
			continue
		# Primer tick de la tarjeta y primeros pasos del montaje: la música suena.
		card.auto_step = false
		card.step()
		_step_until_music(sc)
		var la := _audio_of(sc)
		if la != null:
			la.sync_pause()
		var audio := GameAudio.shared()
		var during := [
			audio.current_music_id(), audio.music_volume(), audio.music_paused(),
			level.process_mode == Node.PROCESS_MODE_DISABLED, int(level.get("tick_count")),
			audio.effects_paused(), audio.active_effect_count(),
		]
		res = _expect("con la tarjeta (%s)" % str(caso[0]), during,
			[caso[1], caso[2], false, true, 0, true, 0])
		if typeof(res) != TYPE_BOOL:
			_close(tree, sc)
			break
		# Al terminar la tarjeta sigue la misma reproducción, sin reiniciarse.
		var stream_before: AudioStream = audio.music_player().stream
		_finish_card(sc)
		if la != null:
			la.sync_pause()
			if la.music != null:
				la.music.sync()
		var after := [
			audio.current_music_id(), audio.music_player().stream == stream_before,
			audio.music_paused(), level.process_mode == Node.PROCESS_MODE_DISABLED,
			audio.music_start_position(),
		]
		res = _expect("tras la tarjeta (%s)" % str(caso[0]), after,
			[caso[1], true, false, false, 0.0])
		_close(tree, sc)
		GameAudio.shared().stop_all()
	return res


func test_salir_durante_la_tarjeta_corta_la_musica() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	GameAudio.shared().stop_all()
	var sc := _open(tree, FF1)
	var card: ActCard = sc.get("act_card")
	if card == null:
		_close(tree, sc)
		return "sin tarjeta"
	card.auto_step = false
	card.step()
	_step_until_music(sc)
	var la := _audio_of(sc)
	if la != null:
		la.sync_pause()
	var audio := GameAudio.shared()
	var playing: bool = audio.is_music_playing()
	_close(tree, sc)
	var res: Variant = _expect("sonaba antes de salir", playing, true)
	if typeof(res) == TYPE_BOOL:
		res = _expect("al salir", [audio.is_music_playing(), audio.current_music_id()], [false, ""])
	return res


func test_pausa_congela_y_reanuda_en_el_mismo_punto() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	GameAudio.shared().stop_all()
	var sc := _open(tree, FF1)
	_finish_card(sc)
	var pause := sc.get_node_or_null("LevelPause") as LevelPause
	if pause == null:
		_close(tree, sc)
		return "sin LevelPause"
	var audio := GameAudio.shared()
	# Emula que la pista va por 2.5 s para comprobar que se reanuda ahí.
	audio.play_music(audio.current_music_id(), true, false, audio.music_volume(), 2.5)
	var stream: AudioStream = audio.music_player().stream
	var opened: bool = pause.menu.open()
	var during := [
		opened, audio.music_paused(), audio.effects_paused(),
		audio.music_player().stream == stream, audio.music_start_position(),
	]
	pause.menu.close()
	var after := [
		audio.music_paused(), audio.effects_paused(),
		audio.music_player().stream == stream, audio.music_start_position(),
	]
	_close(tree, sc)
	GameAudio.shared().stop_all()
	var res: Variant = _expect("pausa", during, [true, true, true, true, 2.5])
	if typeof(res) == TYPE_BOOL:
		res = _expect("reanuda", after, [false, false, true, 2.5])
	return res


func test_restart_empieza_de_nuevo_con_la_tarjeta() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	GameAudio.shared().stop_all()
	var sc := _open(tree, FF1)
	_finish_card(sc)
	var pause := sc.get_node_or_null("LevelPause") as LevelPause
	if pause == null:
		_close(tree, sc)
		return "sin LevelPause"
	pause.auto_change_scene = false
	var asked: Array[String] = []
	pause.scene_requested.connect(func(path: String) -> void: asked.append(path))
	pause.menu.open()
	_choose(pause.menu, "restart")
	pause.menu.handle_input(_key(KEY_RIGHT))
	pause.menu.handle_input(_key(KEY_ENTER))
	_close(tree, sc)

	var again := _open(tree, FF1)
	var card: ActCard = again.get("act_card")
	_step_until_music(again)
	var la := _audio_of(again)
	if la != null:
		la.sync_pause()
	var audio := GameAudio.shared()
	var got := [
		card != null, asked, audio.current_music_id(), audio.music_volume(),
		audio.music_paused(), audio.music_start_position(),
		again.get("level").process_mode == Node.PROCESS_MODE_DISABLED,
	]
	_close(tree, again)
	GameAudio.shared().stop_all()
	return _expect("RESTART", got,
		[true, [FF1.resource_path], "final_fall_act_1", 80, false, 0.0, true])
