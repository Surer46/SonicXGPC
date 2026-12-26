extends RefCounted
## Pruebas de A349: base común CutsceneScene para las tres cinemáticas.
##
## Comprueba:
## - DeathEggFall, AngelIslandDestruction y KnucklesCutscene heredan de CutsceneScene.
## - En cada una, saltar termina una sola vez, detiene la música y pide la escena
##   siguiente correcta (incluyendo Sonic, Tails y Knuckles en Death Egg Fall).
## - Cambiar la vista a 427, 520 y 576 a mitad de la cinemática no reinicia el tick.

const DEF_SCENE := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn")
const AID_SCENE := preload("res://levels/angel_island_destruction/angel_island_destruction.tscn")
const KC_SCENE := preload("res://levels/knuckles_cutscene/knuckles_cutscene.tscn")

const DD_SCENE := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1_SCENE := "res://levels/final_fall/act_1/final_fall_1.tscn"
const VIEW_427 := Vector2i(427, 240)
const VIEW_520 := Vector2i(520, 240)
const VIEW_576 := Vector2i(576, 240)


static func _check(errors: Array[String], ok: bool, msg: String) -> void:
	if not ok:
		errors.append(msg)


static func _result(errors: Array[String]) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _save_routes() -> Dictionary:
	return {
		"act": MenuRoutes.launched_act_scene,
		"char": MenuRoutes.launched_character_id,
		"ret": MenuRoutes.cutscene_return_scene,
	}


static func _restore_routes(saved: Dictionary) -> void:
	MenuRoutes.launched_act_scene = str(saved["act"])
	MenuRoutes.launched_character_id = str(saved["char"])
	MenuRoutes.cutscene_return_scene = str(saved["ret"])


static func _verify_skip(
	errors: Array[String],
	label: String,
	packed: PackedScene,
	expected_next: String,
	expected_music: String
) -> void:
	var audio := GameAudio.new()
	var sc: CutsceneScene = packed.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = false
	var ok := bool(sc.call("setup", VIEW_427, false, audio))
	_check(errors, ok, "%s: setup() devolvió false" % label)
	if expected_music != "":
		_check(errors, audio.current_music_id() == expected_music,
				"%s: música esperada %s, actual %s" % [label, expected_music, audio.current_music_id()])
	else:
		# Verifica también que saltar silencia cualquier música activa.
		audio.play_music(DeathEggFallSim.MUSIC_ID, false)
	for _i in 5:
		sc.step()
	var requests: Array[String] = []
	sc.next_scene_requested.connect(func(path: String) -> void: requests.append(path))
	sc.skip()
	sc.skip()
	_check(errors, sc.is_finished(), "%s: no quedó terminada tras skip()" % label)
	_check(errors, requests == [expected_next],
			"%s: escena siguiente esperada [%s], recibida %s" % [label, expected_next, str(requests)])
	_check(errors, audio.current_music_id() == "" and not audio.is_music_playing(),
			"%s: la música siguió activa tras skip()" % label)
	sc.free()
	audio.free()


func test_tres_cinematicas_heredan_de_cutscene_scene() -> Variant:
	var errors: Array[String] = []
	var cases := [
		["DeathEggFall", DEF_SCENE],
		["AngelIslandDestruction", AID_SCENE],
		["KnucklesCutscene", KC_SCENE],
	]
	for item: Array in cases:
		var name_str: String = item[0]
		var packed: PackedScene = item[1]
		var inst := packed.instantiate()
		_check(errors, inst is CutsceneScene, "%s no hereda de CutsceneScene" % name_str)
		inst.free()
	return _result(errors)


func test_saltar_termina_una_vez_para_musica_y_pide_siguiente() -> Variant:
	var saved := _save_routes()
	var errors: Array[String] = []

	# Death Egg Fall: partida nueva con Sonic (viene de The Doomsday -> FF1).
	MenuRoutes.launched_act_scene = DD_SCENE
	MenuRoutes.launched_character_id = CharacterCatalog.ID_SONIC
	_verify_skip(errors, "DeathEggFall (Sonic)", DEF_SCENE, FF1_SCENE, DeathEggFallSim.MUSIC_ID)

	# Death Egg Fall: partida nueva con Tails (arranca en DEF -> FF1).
	MenuRoutes.launched_act_scene = DeathEggFall.SCENE_PATH
	MenuRoutes.launched_character_id = CharacterCatalog.ID_TAILS
	_verify_skip(errors, "DeathEggFall (Tails)", DEF_SCENE, FF1_SCENE, DeathEggFallSim.MUSIC_ID)
	_check(errors, MenuRoutes.launched_act_scene == FF1_SCENE,
			"DeathEggFall (Tails): launched_act_scene debe pasar a FF1")

	# Death Egg Fall: partida nueva con Knuckles (arranca en DEF -> KnucklesCutscene).
	MenuRoutes.launched_act_scene = DeathEggFall.SCENE_PATH
	MenuRoutes.launched_character_id = CharacterCatalog.ID_KNUCKLES
	_verify_skip(errors, "DeathEggFall (Knuckles)", DEF_SCENE,
			KnucklesCutscene.SCENE_PATH, DeathEggFallSim.MUSIC_ID)
	_check(errors, MenuRoutes.launched_act_scene == KnucklesCutscene.SCENE_PATH,
			"DeathEggFall (Knuckles): launched_act_scene debe pasar a KnucklesCutscene")

	# KnucklesCutscene -> FF1.
	MenuRoutes.launched_act_scene = KnucklesCutscene.SCENE_PATH
	MenuRoutes.launched_character_id = CharacterCatalog.ID_KNUCKLES
	_verify_skip(errors, "KnucklesCutscene", KC_SCENE, FF1_SCENE, KnucklesCutsceneSim.MUSIC_ID)
	_check(errors, MenuRoutes.launched_act_scene == FF1_SCENE,
			"KnucklesCutscene: launched_act_scene debe pasar a FF1")

	# AngelIslandDestruction -> destino guardado en MenuRoutes.
	MenuRoutes.set_cutscene_return(MenuRoutes.DATA_SELECT_SCENE)
	_verify_skip(errors, "AngelIslandDestruction", AID_SCENE,
			MenuRoutes.DATA_SELECT_SCENE, "")

	_restore_routes(saved)
	return _result(errors)


static func _current_tick(sc: CutsceneScene) -> int:
	if sc is DeathEggFall:
		return (sc as DeathEggFall).tick_count()
	if sc is AngelIslandDestruction:
		return (sc as AngelIslandDestruction).sim().tick_count()
	if sc is KnucklesCutscene:
		return (sc as KnucklesCutscene).sim().tick_count()
	return -1


func test_cambiar_vista_a_mitad_no_reinicia_tick() -> Variant:
	var errors: Array[String] = []
	var cases := [
		["DeathEggFall", DEF_SCENE],
		["AngelIslandDestruction", AID_SCENE],
		["KnucklesCutscene", KC_SCENE],
	]
	var widths: Array[Vector2i] = [VIEW_427, VIEW_520, VIEW_576]
	for item: Array in cases:
		var name_str: String = item[0]
		var packed: PackedScene = item[1]
		var audio := GameAudio.new()
		var sc: CutsceneScene = packed.instantiate()
		sc.auto_step = false
		sc.auto_change_scene = false
		sc.call("setup", VIEW_427, false, audio)
		for _i in 20:
			sc.step()
		var expected_tick := 20
		_check(errors, _current_tick(sc) == expected_tick,
				"%s: tick inicial esperado %d, actual %d" % [name_str, expected_tick, _current_tick(sc)])
		for sz: Vector2i in widths:
			sc.resize_view(sz)
			_check(errors, sc.view_size == sz,
					"%s: view_size esperado %s, actual %s" % [name_str, str(sz), str(sc.view_size)])
			_check(errors, _current_tick(sc) == expected_tick,
					"%s: resize_view(%s) cambió tick de %d a %d" % [name_str, str(sz), expected_tick, _current_tick(sc)])
			for _j in 5:
				sc.step()
			expected_tick += 5
			_check(errors, _current_tick(sc) == expected_tick,
					"%s: tras 5 ticks en %s esperado %d, actual %d" % [name_str, str(sz), expected_tick, _current_tick(sc)])
		_check(errors, not sc.is_finished(), "%s: terminó antes de tiempo" % name_str)
		sc.free()
		audio.free()
	return _result(errors)
