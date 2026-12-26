extends RefCounted
## A364: la plataforma de piedra y pasto se rompe en trozos; en vuelo, el jugador
## frena antes del borde; el rayo del robot suena al empezar a hacer daño.

const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const ACT := "res://levels/final_fall/act_%d/final_fall_%d.tscn"
const VIEWS := [Vector2i(320, 240), Vector2i(427, 240), Vector2i(576, 324)]


func test_la_plataforma_suelta_cinco_trozos() -> Variant:
	for act_index: int in [1, 2]:
		var act: Node = load(ACT % [act_index, act_index]).instantiate()
		act.setup(Vector2i(384, 240), true, ReplayInput.new())
		var level: Level = act.level
		var view: LevelObjectsView = act.find_children("*", "LevelObjectsView", true, false)[0]
		var block: CrumblingBlock = level.platforms.filter(func(o: LevelObject) -> bool: return o is CrumblingBlock)[0]
		# A la vista: los que caen por debajo de ella se borran.
		block.x = 200
		block.y = level.camera.cam_y + 100
		view.effects.tick(Rect2i(), false)
		block.active = false
		block.shattered.emit(block)
		var handles: Array = view.effects.CHUNK_HANDLES[level.frame_index]
		view.effects.tick(Rect2i(), false)
		var born := [view.effects.of_handle(handles[0]).size(), view.effects.of_handle(handles[1]).size()]
		for t in view.effects.DEBRIS_MAX_LIFE + 1:
			view.effects.tick(Rect2i(), false)
		var left: int = view.effects.of_handle(handles[0]).size() + view.effects.of_handle(handles[1]).size()
		act.free()
		if born != [3, 2] or left != 0:
			return "acto %d: trozos %s (esperado [3, 2]) y quedan %d" % [act_index, str(born), left]
	return true


func test_frena_antes_del_borde() -> Variant:
	for view: Vector2i in VIEWS:
		for down: bool in [true, false]:
			var p := FlightPlayer.new()
			var src := ReplayInput.new()
			p.input_source = src
			p.state = FlightPlayer.State.ACTIVE
			p.rings = 999
			p.x_sub = 100 * C.SUBPIXELS_PER_PIXEL
			p.y_sub = (view.y / 2) * C.SUBPIXELS_PER_PIXEL
			var worst := 0
			for t in 400:
				src.frames = [InputState.make(false, false, not down, down)] as Array[InputState]
				src.cursor = 0
				var before := absi(p.ysp_sub)
				p.tick(view)
				worst = maxi(worst, before - absi(p.ysp_sub))
			var edge := view.y - C.FLIGHT_BOUND_BOTTOM_MARGIN_PX if down else C.FLIGHT_BOUND_TOP_PX
			var got := [p.y_sub, p.ysp_sub]
			p.free()
			if got != [edge * C.SUBPIXELS_PER_PIXEL, 0] or worst > 2 * C.FLIGHT_BOUND_BRAKE_SUB:
				return "%s abajo %s: queda en %s y frena %d de golpe" % [view, down, str(got), worst]
	return true


func test_el_rayo_suena_en_el_tick_en_que_hace_dano() -> Variant:
	var boss := FlightBoss.new()
	var sounds := []
	var now := [0]
	boss.sound_requested.connect(func(n: String) -> void: sounds.append([now[0], n]))
	var players: Array[FlightPlayer] = []
	boss.spawn_laser(players, 100.0)
	for t in C.FLIGHT_LASER_DURATION_TICKS:
		now[0] = t
		boss._step_lasers(Vector2i(427, 240), players, null)
	boss.free()
	var want := [[0, SampleNames.FLIGHT_LASER_CHARGE], [C.FLIGHT_LASER_WARN_END_TICK, SampleNames.FLIGHT_LASER_SHOT]]
	return true if sounds == want else "sonidos %s, esperado %s" % [str(sounds), str(want)]
