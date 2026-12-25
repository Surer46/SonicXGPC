extends RefCounted
## A298: el personaje elegido llega al nivel; Tails camina, rueda y salta con sus
## medidas.

const C = preload("res://engine/physics_constants.gd")

const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const VIEW := Vector2i(320, 224)
const TICKS := 3000


## Entradas al azar (con semilla): cada tramo mantiene una combinación.
class RandomInput:
	extends InputSource
	var rng := RandomNumberGenerator.new()
	var state := InputState.new()
	var left_ticks := 0

	func _init(seed_value: int) -> void:
		rng.seed = seed_value

	func poll() -> InputState:
		var was := state.jump_held
		if left_ticks <= 0:
			left_ticks = rng.randi_range(5, 90)
			var next := InputState.new()
			var dir := rng.randi_range(0, 9)
			next.right = dir < 6
			next.left = dir >= 6 and dir < 8
			next.down = rng.randi_range(0, 4) == 0
			next.jump_held = rng.randi_range(0, 2) == 0
			state = next
		left_ticks -= 1
		var out := InputState.new()
		out.left = state.left
		out.right = state.right
		out.down = state.down
		out.jump_held = state.jump_held
		out.jump_pressed = state.jump_held and not was
		return out


static func _scene(path: String, input: InputSource) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	# El runner no mete la escena en el árbol: la ruta la pone instantiate().
	if not scene.setup(VIEW, false, input):
		scene.free()
		return null
	return scene


static func _launch(path: String, character_id: String) -> void:
	MenuRoutes.reset_character_session()
	if character_id != "":
		MenuRoutes.register_act_launch(path, character_id, MenuRoutes.ACT_SELECT_SCENE)


static func _clean() -> void:
	MenuRoutes.reset_character_session()
	PlayerArt.use([C.CHARACTER_SONIC])
	GameProgress.reset_overrides()


func test_ficha_y_medidas_de_tails() -> Variant:
	var tails := CharacterFactory.create(C.CHARACTER_TAILS)
	var knux := CharacterFactory.create(C.CHARACTER_KNUCKLES)
	var got := [tails.id, tails.width_radius, tails.height_radius, tails.roll_width_radius,
			tails.roll_height_radius, tails.jump_force, tails.uw_jump_force,
			knux.id, knux.height_radius, knux.jump_force, knux.uw_jump_force,
			CharacterFactory.create(C.CHARACTER_SONIC) is SonicMoves,
			tails.shield_move(), tails.is_boosting(null)]
	var want := [1, 9, 15, 7, 14, 1664, 896, 2, 19, 1536, 768, true, 0, false]
	return true if got == want else "fichas %s, esperadas %s" % [str(got), str(want)]


## Rodar baja el centro 1 px (no los 5 de Sonic) y levantarse lo devuelve.
func test_rodar_desplaza_segun_la_ficha() -> Variant:
	var lv := Level.new()
	lv.screen_size_override = VIEW
	lv.load_level("res://assets/final_fall/collision/act1.json", "res://assets/water/water.json",
			C.FRAME_FINAL_FALL_1, Vector2i.ZERO)
	var p := lv.add_player(ReplayInput.new(), 200, 200, C.CHARACTER_TAILS)
	var y := p.y_sub
	PlayerRoll.enter_roll_tunnel(p)
	var rolled := [p.height_radius, (p.y_sub - y) >> C.SUBPIXEL_SHIFT]
	var other := lv.add_player(ReplayInput.new(), 200, 200)
	var got := [rolled, p.character_id, p.height_radius, other.character_id, other.height_radius]
	lv.free()
	var want := [[14, 1], C.CHARACTER_TAILS, 14, C.CHARACTER_SONIC, 19]
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


func test_tails_recorre_final_fall_1() -> Variant:
	return _run_act(FF1, 298)


func test_tails_recorre_final_fall_2() -> Variant:
	return _run_act(FF2, 299)


static func _run_act(path: String, seed_value: int) -> Variant:
	_launch(path, CharacterCatalog.ID_TAILS)
	var scene := _scene(path, RandomInput.new(seed_value))
	if scene == null:
		_clean()
		return "no montó %s" % path
	var p: Player = scene.player
	var animator := p.get_node("Animator") as PlayerAnimator
	var err := ""
	var rolled := 0
	var walked := 0
	for i in TICKS:
		scene.level.tick()
		animator.tick()
		if p.dead or p.hurt or p.drowning or p.hang_wheel != null:
			continue
		var height := C.TAILS_ROLL_HEIGHT_RADIUS if p.rolling or p.jumping else C.TAILS_HEIGHT_RADIUS
		rolled += int(p.rolling)
		walked += int(p.grounded and not p.rolling and p.gsp != 0)
		if p.character_id != C.CHARACTER_TAILS:
			err = "tick %d: personaje %d" % [i, p.character_id]
		elif p.grounded and p.height_radius != height:
			err = "tick %d: radio %d, esperado %d" % [i, p.height_radius, height]
		elif PlayerTerrain.center_in_solid(p):
			err = "tick %d: centro dentro del terreno en (%d, %d)" % [i, p.pixel_x(), p.pixel_y()]
		if err != "":
			break
	if err == "" and (animator.object_handle != PlayerArt.TAILS_HANDLE or animator.data == null
			or animator.sprite.texture == null):
		err = "Tails no se dibuja (objeto %d)" % animator.object_handle
	if err == "" and (rolled == 0 or walked == 0):
		err = "no llegó a caminar (%d) y rodar (%d)" % [walked, rolled]
	if err == "":
		PlayerAnimationData.clear_level_cache()
		var kept := PlayerAnimationData.for_object(PlayerArt.TAILS_HANDLE)
		if kept != animator.data:
			err = "la caché soltó las animaciones de Tails en uso"
	scene.free()
	_clean()
	return true if err == "" else err


func test_reaparecer_conserva_a_tails() -> Variant:
	_launch(FF1, CharacterCatalog.ID_TAILS)
	var scene := _scene(FF1, ReplayInput.new())
	var p: Player = scene.player
	var sheet := p.character
	for i in 60:
		scene.level.tick()
	PlayerHealth.kill(p)
	var lives := p.lives
	var died := false
	var back := false
	for i in 900:
		scene.level.tick()
		died = died or p.dead
		if died and not p.dead and p.lives < lives:
			back = true
			break
	var got := [back, p.character == sheet, p.character_id, p.height_radius]
	scene.free()
	_clean()
	var want := [true, true, C.CHARACTER_TAILS, C.TAILS_HEIGHT_RADIUS]
	return true if got == want else "tras morir %s, esperado %s" % [str(got), str(want)]


func test_pasar_de_acto_y_reiniciar_conservan_a_tails() -> Variant:
	_launch(FF1, CharacterCatalog.ID_TAILS)
	var first := _scene(FF1, ReplayInput.new())
	var session := LevelSession.attach(first)
	session.auto_change_scene = false
	session._on_act_finished(0)
	first.free()
	var got: Array = []
	for path: String in [FF2, FF2]:
		var scene := _scene(path, ReplayInput.new())
		got.append(scene.player.character_id)
		got.append(scene.level.character_id)
		scene.free()
	MenuRoutes.reset_character_session()
	var plain := _scene(FF1, ReplayInput.new())
	got.append(plain.player.character_id)
	plain.free()
	_clean()
	var want := [C.CHARACTER_TAILS, C.CHARACTER_TAILS, C.CHARACTER_TAILS, C.CHARACTER_TAILS,
			C.CHARACTER_SONIC]
	return true if got == want else "personajes %s, esperados %s" % [str(got), str(want)]


func test_tails_solo_en_depuracion_con_marca_dev() -> Variant:
	var got: Array = []
	for debug: bool in [true, false]:
		GameProgress.force_debug_build = debug
		var tails := CharacterCatalog.all_characters()[1]
		got.append([CharacterCatalog.is_ready(CharacterCatalog.ID_TAILS), tails["jugable"],
				tails["listo"], CharacterCatalog.is_ready(CharacterCatalog.ID_KNUCKLES),
				CharacterCatalog.default_character_id()])
		var view := ActSelectClassicView.new()
		view.set_state([], 0, 0, CharacterCatalog.all_characters(), 0, "sonic", debug, true)
		var tags: Array = []
		for i in [1, 2]:
			var tag := view.find_child("CharLocked_%d" % i, true, false) as UiText
			tags.append([tag.visible, tag.text])
		got.append(tags)
		view.free()
	_clean()
	var want := [
		[true, true, false, false, "sonic"], [[true, "DEV"], [true, "LOCKED"]],
		[false, false, false, false, "sonic"], [[true, "LOCKED"], [true, "LOCKED"]],
	]
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


## La cinemática de comienzo de Tails entrega la partida al acto que sigue.
func test_cinematica_de_tails_entrega_la_partida() -> Variant:
	var scene: Node = (load(MenuRoutes.FLIGHT_CUTSCENE_SCENE) as PackedScene).instantiate()
	_launch(MenuRoutes.FLIGHT_CUTSCENE_SCENE, CharacterCatalog.ID_TAILS)
	scene.auto_change_scene = false
	scene._finish()
	var got := [MenuRoutes.launched_act_scene, MenuRoutes.launched_character_id]
	scene.free()
	_clean()
	var want := [FF1, CharacterCatalog.ID_TAILS]
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]
