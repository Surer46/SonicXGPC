extends RefCounted
## Bloque A306: Knuckles en Final Fall (inicio, Fang, rocas, muro, resorte,
## caída inicial, HUD, resultados, escenas del Acto 2) sobre los actos reales, y
## lo que no cambia con Sonic y Tails.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const A298 := preload("res://engine/tests/test_a298_tails_nivel.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const WATER := "res://assets/water/water.json"
const VIEW := Vector2i(320, 224)
const ALL := [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]
const IDS := ["sonic", "tails", "knuckles"]


## Entrada que la prueba cambia a mano tick a tick.
class Pilot:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		return state.duplicate_state()


static func _level(act: int, character: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = VIEW
	lv.zone = H.ff_rules(act)
	lv.character_id = character
	if not lv.load_level(lv.zone.collision_path(), WATER, 8 + act,
			lv.zone.start_for(character), lv.zone.layout_path()):
		lv.free()
		return null
	return lv


static func _run(lv: Level, ticks: int) -> void:
	for i in ticks:
		lv.tick()


static func _result(got: Variant, want: Variant) -> Variant:
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


static func _barrier(lv: Level) -> LevelObject:
	for o: LevelObject in lv.platforms:
		if o is CharacterBarrier:
			return o
	return null


# 1. Inicio y reaparición por personaje, en las escenas reales de los dos actos.
func test_inicio_y_reaparicion_por_personaje() -> Variant:
	var want := {
		A298.FF1: [[381, -915, false], [381, -911, false], [1451, 3042, true]],
		A298.FF2: [[587, 821, true], [587, 825, true], [609, 819, true]],
	}
	for path: String in want:
		for i in ALL.size():
			A298._launch(path, IDS[i])
			var scene: Node = A298._scene(path, ReplayInput.new())
			if scene == null:
				A298._clean()
				return "no montó %s con %s" % [path, IDS[i]]
			var lv: Level = scene.level
			var p: Player = scene.player
			var start := [p.pixel_x(), p.pixel_y(), p.facing_left]
			p.set_pixel_position(start[0] + 200, start[1] - 100)
			lv._respawn(p)
			var again := Vector2i(p.pixel_x(), p.pixel_y())
			scene.free()
			A298._clean()
			if start != want[path][i] or again != Vector2i(start[0], start[1]):
				return "%s %s: inicio %s, reaparece %s (esperado %s)" % [
					path.get_file(), IDS[i], str(start), str(again), str(want[path][i])]
	return true


## El inicio de Knuckles está apoyado en el suelo, no hundido ni en el aire.
func test_inicio_de_knuckles_apoyado() -> Variant:
	var got := []
	for act: int in [1, 2]:
		var lv := _level(act, C.CHARACTER_KNUCKLES)
		var p := lv.add_start_player(ReplayInput.new())
		var y := p.pixel_y()
		_run(lv, 60)
		got.append([p.grounded, p.pixel_y() - y])
		lv.free()
	return _result(got, [[true, 0], [true, 0]])


# 2. Fang solo con Knuckles; el jefe del acto para todos. Las piezas de Fang no
# quedan dibujadas como objetos inertes.
func test_fang_solo_con_knuckles() -> Variant:
	var got := []
	for who: int in ALL:
		var lv := _level(1, who)
		var loose := 0
		for e: Dictionary in lv.inert_objects:
			if str(e["object"]) == "Active 8":
				loose += 1
		got.append([H.fang(lv) != null, H.eggman(lv) != null, loose])
		lv.free()
	return _result(got, [[false, true, 0], [false, true, 0], [true, true, 0]])


## Con Knuckles jugable, andar hasta la franja empieza la pelea de Fang.
func test_fang_empieza_con_knuckles() -> Variant:
	var lv := _level(1, C.CHARACTER_KNUCKLES)
	var p := lv.add_player(H.hold(true, false, 600), 6000, 2500)
	var fang := H.fang(lv)
	for i in 600:
		lv.tick()
		if fang.fight_on:
			break
	var got := [fang.entry_started, fang.fight_on, p.dead]
	lv.free()
	return _result(got, [true, true, false])


# 3a. Knux Rocks del layout: Knuckles las rompe cayendo encima; Sonic se apoya.
func test_rocas_en_el_nivel() -> Variant:
	var got := []
	for who: int in ALL:
		var lv := _level(1, who)
		var rock: KnuxRock = null
		for r: KnuxRock in lv.knux_rocks:
			if r.x < 8300 and r.x > 8100 and (rock == null or r.y < rock.y):
				rock = r
		var p := lv.add_player(ReplayInput.new(), rock.x, rock.y - C.KNUX_ROCK_Y_RADIUS - 40)
		_run(lv, 40)
		got.append(rock.broken)
		p = null
		lv.free()
	return _result(got, [false, false, true])


# 3b. "Great! A WALL!": para a Knuckles (sin agarrarse) y "cutscebe 4" la quita;
# al reaparecer vuelve.
func test_muro_frena_a_knuckles_y_cutscebe_lo_quita() -> Variant:
	var lv := _level(1, C.CHARACTER_KNUCKLES)
	var wall := _barrier(lv)
	var p := lv.add_player(H.hold(true, false, 240), 4480, 1088 - C.SONIC_HEIGHT_RADIUS)
	p.grounded = true
	_run(lv, 120)
	var stopped_x := p.pixel_x()
	var blocked := [stopped_x < wall.x - wall.width_pixels, stopped_x > 4480,
			(p.character as KnucklesMoves).climb.state]
	var gate: Rect2i = lv.triggers.rect_of(C.TRIGGER_BARRIER_OPEN_TYPE)
	p.set_pixel_position(gate.get_center().x, gate.get_center().y)
	_run(lv, 2)
	var opened := not wall.active
	lv._respawn(p)
	var back := wall.active
	lv.free()
	return _result([blocked, opened, back], [[true, true, KnucklesClimb.State.NONE], true, true])


# 3c. El filtro quita el resorte de la ruta de Sonic solo con Knuckles.
func test_resorte_filtrado_solo_con_knuckles() -> Variant:
	var got := []
	for who: int in ALL:
		var lv := _level(1, who)
		lv.add_start_player(ReplayInput.new())
		var before := lv.springs.size()
		_run(lv, 2)
		got.append(before - lv.springs.size())
		lv.free()
	return _result(got, [0, 0, 1])


# 3d. La caída inicial bloquea la entrada de Sonic y Tails, no la de Knuckles.
func test_caida_inicial_por_personaje() -> Variant:
	var got := []
	for who: int in ALL:
		var lv := _level(1, who)
		var lock: Rect2i = lv.triggers.rect_of("fall_intro_lock")
		var p := lv.add_player(ReplayInput.new(), lock.get_center().x, lock.get_center().y)
		lv.tick()
		got.append([lock.has_area(), lv.triggers.is_player_intro_locked(p)])
		lv.free()
	return _result(got, [[true, true], [true, true], [true, false]])


# 4. Icono de vidas, icono del monitor 1-UP, letrero y cartel de resultados.
func test_hud_monitor_y_resultados() -> Variant:
	var names := ["got_sonic", "got_tails", "got_knuckles"]
	for i in ALL.size():
		A298._launch(A298.FF1, IDS[i])
		var scene: Node = (load(A298.FF1) as PackedScene).instantiate()
		scene.setup(VIEW, true, ReplayInput.new())
		var lv: Level = scene.level
		var end := lv.act_end
		scene.hud.tick()
		var icon_data := PlayerAnimationData.for_object(LevelHud.ICON_OBJECT)
		var icon_dir := icon_data.get_direction(LevelHud.CHARACTER_ICON_ANIMS[ALL[i]], 0)
		var up := PlayerAnimationData.for_object(EFFECTS.ICON_HANDLES["1up"])
		var up_dir := up.get_direction(EFFECTS.ICON_1UP_ANIMS[ALL[i]], 0)
		var got := [scene.hud.character, icon_dir != null, up_dir != null, end.character,
				Signpost.anim_for(end.character, false)]
		end.finished = 1
		var view := ActResultsView.new()
		view.setup()
		view.update(end, VIEW)
		got.append(view.panels[0].texture.resource_path.get_file().get_basename())
		view.free()
		scene.free()
		A298._clean()
		var want := [ALL[i], true, true, ALL[i], [1, 7, 6][i], names[i]]
		if got != want:
			return "%s: %s, esperado %s" % [IDS[i], str(got), str(want)]
	return true


# 5. Escenas del Acto 2: con Knuckles cada una bloquea y devuelve el control.
func test_escenas_del_acto2_sueltan_a_knuckles() -> Variant:
	# Disparadores de Eggman, Fang y Metal Sonic (act2_scene_*.gd).
	var spots := [Vector2i(1182, 900), Vector2i(9330, 1225), Vector2i(6075, 1750)]
	var got := []
	for spot: Vector2i in spots:
		var lv := _level(2, C.CHARACTER_KNUCKLES)
		var p := lv.add_player(ReplayInput.new(), spot.x, spot.y)
		var locked := false
		for i in 900:
			lv.tick()
			locked = locked or p.control_locked
			if locked and not p.control_locked:
				break
		got.append([locked, p.control_locked])
		lv.free()
	return _result(got, [[true, false], [true, false], [true, false]])


## La cinemática que sigue al Acto 2 acaba sola con Knuckles elegido.
func test_cinematica_final_acaba_con_knuckles() -> Variant:
	A298._launch(A298.FF2, "knuckles")
	var path := ActCatalog.cutscene_after(A298.FF2)
	var scene: Node = (load(path) as PackedScene).instantiate()
	scene.auto_change_scene = false
	var ok: bool = scene.setup(VIEW)
	var ticks := 0
	while ok and not scene.is_finished() and ticks < 20000:
		scene.step()
		ticks += 1
	var got := [ok, scene.is_finished()]
	scene.free()
	A298._clean()
	return _result(got, [true, true])


# Acompañante del Tornado (F10 #9-#11): Tails, o Sonic cuando se juega con Tails.
func test_acompanante_del_tornado() -> Variant:
	var images := PlayerAnimationData.for_object(LevelSpriteLayer.HANDLE_ENDING_TAILS)
	var got := []
	for i in ALL.size():
		A298._launch(A298.FF2, IDS[i])
		var scene: Node = (load(A298.FF2) as PackedScene).instantiate()
		scene.setup(VIEW, true, ReplayInput.new())
		var lv: Level = scene.level
		scene.player.set_pixel_position(14316, 1480)
		lv.camera.reset_to_target()
		scene.objects_view.tick()
		var sprite: Sprite2D = scene.objects_view.sprite_of("inert309")
		var anim := -1
		for a: int in [0, 11]:
			if sprite != null and sprite.visible and sprite.texture in images.get_direction(a, 0).textures:
				anim = a
		got.append(anim)
		scene.free()
		A298._clean()
	return _result(got, [0, 11, 0])


# 6. Paso estrecho de la ruta tras Fang: el único modo de subir el muro de
# x = 9163 es correr por su curva; Knuckles lo pasa con Spin Dash y sigue.
func test_knuckles_sube_el_muro_de_la_ruta() -> Variant:
	var lv := _level(1, C.CHARACTER_KNUCKLES)
	var pilot := Pilot.new()
	var p := lv.add_player(pilot, 8700, 1881)
	_run(lv, 60)
	var top := p.pixel_y()
	for i in 360:
		var s := InputState.new()
		if i < 80:
			s.down = i < 60
			s.right = i == 0
			s.jump_pressed = i > 2 and i < 50 and i % 6 == 0
			s.jump_held = s.jump_pressed
		else:
			s.right = true
		pilot.state = s
		lv.tick()
		top = mini(top, p.pixel_y())
	var got := [p.pixel_x() > 9800, top < 1520, p.dead]
	lv.free()
	return _result(got, [true, true, false])
