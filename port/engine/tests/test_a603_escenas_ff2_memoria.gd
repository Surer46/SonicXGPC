extends RefCounted
## A603: al salir de Final Fall 2 las tres escenas hijas no se liberan porque
## cada señal conectada en FinalFallAct2Scenes._init() captura self y forma un
## ciclo escena -> señal -> función -> escena. Se comprueba que no queda viva
## ninguna de las cuatro (madre y tres hijas) al soltarlas, tanto creadas a
## mano como dentro de la escena real del acto, y que las cinco señales de
## cada hija siguen llegando a la madre una sola vez con los mismos datos.

const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(426, 240)


static func _refs(s: FinalFallAct2Scenes) -> Array:
	return [
		weakref(s),
		weakref(s._eggman),
		weakref(s._fang),
		weakref(s._metal),
	]


static func _make_and_drop() -> Array:
	var s := FinalFallAct2Scenes.new()
	return _refs(s)


static func _open_and_drop() -> Array:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (SCENE_2 as PackedScene).instantiate()
	var ok: bool = scene.setup(SCREEN, true, ReplayInput.new())
	MenuRoutes.launched_character_id = previous
	if not ok:
		scene.free()
		AudioCatalog.set_zone("")
		return []
	scene.flush_staged_setup()
	for i in 5:
		scene.player.invulnerable_time = 100
		scene.level.tick()
	var refs := _refs(scene.level.zone_scenes as FinalFallAct2Scenes)
	scene.free()
	AudioCatalog.set_zone("")
	return refs


static func _alive_names(refs: Array, names: Array) -> String:
	var alive: Array = []
	for i in refs.size():
		if (refs[i] as WeakRef).get_ref() != null:
			alive.append(names[i])
	return ", ".join(alive)


func test_a603_soltar_escenas_creadas_no_deja_vivas() -> Variant:
	var refs := _make_and_drop()
	var alive := _alive_names(refs, ["madre", "eggman", "fang", "metal"])
	if alive != "":
		return "siguen vivas al soltar: %s" % alive
	return true


func test_a603_soltar_acto_real_no_deja_vivas_sus_escenas() -> Variant:
	var refs := _open_and_drop()
	if refs.is_empty():
		return "no carga el acto real"
	var alive := _alive_names(refs, ["madre", "eggman", "fang", "metal"])
	if alive != "":
		return "siguen vivas al liberar el acto: %s" % alive
	return true


func test_a603_cada_senal_de_cada_hija_llega_una_vez() -> Variant:
	var s := FinalFallAct2Scenes.new()
	var got := {
		"sound": [],
		"music": [],
		"effect": [],
		"shake": [],
		"background": [],
	}
	s.sound_requested.connect(func(n: String) -> void: got["sound"].append(n))
	s.music_requested.connect(func(a: String, n: String, v: int) -> void:
		got["music"].append([a, n, v]))
	s.effect_requested.connect(func(n: String, pos: Vector2i) -> void:
		got["effect"].append([n, pos]))
	s.shake_requested.connect(func(amt: int) -> void: got["shake"].append(amt))
	s.background_requested.connect(func(st: int) -> void: got["background"].append(st))
	var children: Array = [s._eggman, s._fang, s._metal]
	for i in children.size():
		var c: FinalFallAct2SceneCommon = children[i]
		var tag := "h%d" % i
		c.sound_requested.emit(tag + "_sound")
		c.music_requested.emit(tag + "_action", tag + "_sample", 10 + i)
		c.effect_requested.emit(tag + "_effect", Vector2i(100 + i, 200 + i))
		c.shake_requested.emit(30 + i)
		c.background_requested.emit(40 + i)
	var expected := {
		"sound": ["h0_sound", "h1_sound", "h2_sound"],
		"music": [
			["h0_action", "h0_sample", 10],
			["h1_action", "h1_sample", 11],
			["h2_action", "h2_sample", 12],
		],
		"effect": [
			["h0_effect", Vector2i(100, 200)],
			["h1_effect", Vector2i(101, 201)],
			["h2_effect", Vector2i(102, 202)],
		],
		"shake": [30, 31, 32],
		"background": [40, 41, 42],
	}
	for key: String in expected.keys():
		if got[key] != expected[key]:
			return "señal %s llegó %s, esperado %s" % [key, str(got[key]), str(expected[key])]
	return true
