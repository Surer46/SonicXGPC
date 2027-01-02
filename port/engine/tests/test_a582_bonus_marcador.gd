extends RefCounted
## A582: marcador, resultados y controles táctiles de las fases de bonus.
## Guía: docs/eventos/bonus-stages.md, §2.5 y §2.6.

const SCENE := "res://levels/bonus_stages/bonus_stage.tscn"
const VIEW := Vector2i(427, 240)
const WIDTHS: Array[int] = [427, 480, 533]


static func _stage(view := VIEW, source: InputSource = null) -> BonusStage:
	var stage: BonusStage = (load(SCENE) as PackedScene).instantiate()
	stage.setup(1, PhysicsConstants.CHARACTER_SONIC, view,
			source if source != null else InputSource.new())
	return stage


static func _close(stage: BonusStage) -> void:
	stage.audio.stop()
	stage.free()


static func _steps(stage: BonusStage, count: int) -> void:
	for i in count:
		stage.step()


## El número que pintan las cifras 'id', o -1 si no se dibuja.
static func _value(blits: Array[Dictionary], id: String) -> int:
	var digits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			BonusRun.STAGES_PATH))["hud"]["blueorbs"]
	var files: Array[String] = []
	for i in 10:
		files.append("%d.png" % int(digits["images"][i]))
	var found: Array[Dictionary] = []
	for blit in blits:
		if blit["id"] == id:
			found.append(blit)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["rect"].position.x < b["rect"].position.x)
	var text := ""
	for blit in found:
		var file: String = (blit["tex"] as Texture2D).resource_path.get_file()
		if file.begins_with("big_"):
			text += file.trim_prefix("big_").trim_suffix(".png")
		else:
			text += str(files.find(file))
	return text.to_int() if text != "" else -1


static func _find(blits: Array[Dictionary], id: String) -> Dictionary:
	for blit in blits:
		if blit["id"] == id:
			return blit
	return {}


static func _outside(blits: Array[Dictionary], view: Vector2i) -> String:
	for blit in blits:
		if blit["id"] in ["veil", "flash"]:
			continue
		if not Rect2(Vector2.ZERO, view).encloses(blit["rect"]):
			return "%s en %s con vista %s" % [blit["id"], blit["rect"], view]
	return ""


## Deja la fase ganada en el primer tick de los resultados.
static func _win(stage: BonusStage) -> void:
	stage.run.blue_orbs = 70
	stage.run.rings = 23
	stage.run.score = 5400
	stage.run.combo.max_link_chain = 12
	stage.run._end(BonusRun.END_WON)


func test_el_marcador_muestra_la_partida() -> Variant:
	var stage := _stage()
	stage.run.blue_orbs = 37
	stage.run.rings = 105
	stage.run.score = 2480
	stage.run.time_left = 14
	stage.run.combo.count = 6
	stage.run.combo.timer = 60
	stage.sync()
	var blits := stage.hud.blits()
	var shown := [_value(blits, "orbs"), _value(blits, "quota"), _value(blits, "rings"),
			_value(blits, "score"), _value(blits, "clock"), _value(blits, "chain"),
			_value(blits, "clock_zero")]
	stage.run.time_left = 9
	stage.run.combo.count = 1
	blits = stage.hud.blits()
	var clock_count := 0
	for blit in blits:
		if blit["id"] == "clock":
			clock_count += 1
	var low := [_value(blits, "clock"), clock_count, _value(blits, "chain")]
	_close(stage)
	if shown != [37, 60, 105, 2480, 14, 5, -1]:
		return "marcador: %s" % [shown]
	if low != [9, 2, -1]:
		return "reloj bajo 10 y sin cadena: %s" % [low]
	return true


func test_los_anillos_de_tres_cifras_no_pisan_su_icono() -> Variant:
	var stage := _stage()
	stage.run.rings = 999
	var blits := stage.hud.blits()
	var icon: Rect2 = _find(blits, "ring_icon")["rect"]
	var problem := ""
	for blit in blits:
		if blit["id"] == "rings" and icon.intersects(blit["rect"]):
			problem = "cifra %s sobre el icono %s" % [blit["rect"], icon]
	_close(stage)
	if problem != "":
		return problem
	return true


func test_rotulo_de_inicio_aviso_de_fuera_y_tiempo_agotado() -> Variant:
	var stage := _stage()
	var seen := {}
	for tick in range(1, 290):
		stage.step()
		if tick in [160, 200, 280]:
			seen[tick] = not _find(stage.hud.blits(), "start").is_empty()
	if seen != {160: false, 200: true, 280: false}:
		_close(stage)
		return "rótulo de inicio: %s" % seen
	stage.run.flight.speed = 0
	stage.run.flight.y_sub = (stage.run.flight.area.position.y - 50) \
			* PhysicsConstants.SUBPIXELS_PER_PIXEL
	_steps(stage, 20)
	var warned := not _find(stage.hud.blits(), "off_course").is_empty()
	stage.run.flight.y_sub = stage.run.flight.area.get_center().y \
			* PhysicsConstants.SUBPIXELS_PER_PIXEL
	_steps(stage, 20)
	var cleared := _find(stage.hud.blits(), "off_course").is_empty()
	var early := not _find(stage.hud.blits(), "time_over").is_empty()
	stage.run._end(BonusRun.END_TIME)
	_steps(stage, 20)
	var over := not _find(stage.hud.blits(), "time_over").is_empty()
	_close(stage)
	if not warned or not cleared:
		return "aviso de fuera: sale %s, se quita %s" % [warned, cleared]
	if early or not over:
		return "tiempo agotado: antes %s, después %s" % [early, over]
	return true


func test_nada_se_sale_de_la_vista() -> Variant:
	for width in WIDTHS:
		var view := Vector2i(width, 240)
		var stage := _stage(view)
		_steps(stage, 200)
		stage.run.rings = 999
		stage.run.score = 999999
		stage.run.blue_orbs = 999
		stage.run.time_left = 5
		stage.run.combo.count = 100
		var blits := stage.hud.blits()
		var problem := _outside(blits, view)
		var score := _find(blits, "score_label")
		if problem == "" and score["rect"].end.x < width - 120:
			problem = "puntos lejos del borde con %d: %s" % [width, score["rect"]]
		if problem == "":
			_win(stage)
			_steps(stage, 300)
			var rows := stage.results_view.blits()
			problem = _outside(rows, view)
			var title := _find(rows, "title")
			if problem == "" and absf(title["rect"].get_center().x - width / 2.0) > 3.0:
				problem = "título sin centrar con %d: %s" % [width, title["rect"]]
			var veil: Rect2 = _find(rows, "veil")["rect"]
			if problem == "" and not veil.encloses(Rect2(Vector2.ZERO, view)):
				problem = "velo corto con %d: %s" % [width, veil]
		_close(stage)
		if problem != "":
			return problem
	return true


func test_los_rotulos_entran_escalonados() -> Variant:
	var stage := _stage()
	_win(stage)
	_steps(stage, 95)
	var first := [_find(stage.results_view.blits(), "title").is_empty(),
			_find(stage.results_view.blits(), "score_label").is_empty(),
			_find(stage.results_view.blits(), "total_label").is_empty()]
	var x_then: float = _find(stage.results_view.blits(), "title")["rect"].position.x
	_steps(stage, 100)
	var x_now: float = _find(stage.results_view.blits(), "title")["rect"].position.x
	var shown := stage.results_view.visible
	_close(stage)
	if first != [false, false, true]:
		return "a T = 95 (vacíos título, score, total): %s" % [first]
	if x_then <= x_now or not shown:
		return "el título no desliza: %s -> %s" % [x_then, x_now]
	return true


func test_el_conteo_termina_en_los_numeros_de_bonus_results() -> Variant:
	var stage := _stage()
	stage.results_view.entry_score = 1000
	_win(stage)
	_steps(stage, 200)
	var blits := stage.results_view.blits()
	var before := [_value(blits, "link"), _value(blits, "rings"), _value(blits, "orbs"),
			_value(blits, "total"), _value(blits, "score")]
	var flash_early := not _find(blits, "flash").is_empty()
	var flash := false
	for i in 800:
		if stage.run.done:
			break
		stage.step()
		flash = flash or not _find(stage.results_view.blits(), "flash").is_empty()
	blits = stage.results_view.blits()
	var results := stage.run.results
	var after := [_value(blits, "link"), _value(blits, "rings"), _value(blits, "orbs"),
			_value(blits, "total"), _value(blits, "score")]
	var expected := [results.link_bonus, results.ring_bonus, results.orb_bonus,
			results.total, 1000 + 5400 + results.awarded]
	var done := stage.run.done
	_close(stage)
	if before != [1200, 2300, 7000, 5400, 6400]:
		return "antes del conteo: %s" % [before]
	if not done or after != expected or after != [0, 0, 0, 15900, 16900]:
		return "tras el conteo: %s, se esperaba %s" % [after, expected]
	if flash_early or not flash:
		return "destello: antes %s, al final %s" % [flash_early, flash]
	return true


func test_con_el_dedo_se_gira_se_frena_y_se_acelera() -> Variant:
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var stage := _stage(VIEW, HumanInput.new())
	var controls := stage.touch_controls
	var hidden_in_intro := controls.suppressed
	_steps(stage, PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS + 5)
	var pieces := [controls.is_button_visible("jump"), controls.is_button_visible("pause"),
			controls.is_button_visible("super"), controls.is_button_visible("cambio")]
	var flight := stage.run.flight
	var stick := Vector2(controls.piece_rect("stick").get_center())

	var angle := flight.angle_units
	_touch(controls, stick + Vector2(30, 0), true)
	_steps(stage, 5)
	var turned := flight.angle_units != angle
	_touch(controls, stick + Vector2(30, 0), false)

	var speed := flight.speed
	var jump := Vector2(controls.piece_rect("jump").get_center())
	_touch(controls, jump, true)
	_steps(stage, 1)
	var boosted := flight.speed > speed
	_touch(controls, jump, false)

	flight.speed = PhysicsConstants.BONUS_FLIGHT_BOOST_SPEED
	_steps(stage, 10)
	var coast := PhysicsConstants.BONUS_FLIGHT_BOOST_SPEED - flight.speed
	flight.speed = PhysicsConstants.BONUS_FLIGHT_BOOST_SPEED
	_touch(controls, stick + Vector2(0, 30), true)
	_steps(stage, 10)
	var braked := PhysicsConstants.BONUS_FLIGHT_BOOST_SPEED - flight.speed > coast
	_touch(controls, stick + Vector2(0, 30), false)

	_touch(controls, Vector2(controls.piece_rect("pause").get_center()), true)
	_touch(controls, Vector2(controls.piece_rect("pause").get_center()), false)
	var paused := stage.pause_controller.is_paused and stage.pause_controller.menu.is_open()

	controls.release_all()
	_close(stage)
	TouchAvailability.reset_runtime_state()
	if not hidden_in_intro or pieces != [true, true, false, false]:
		return "piezas (jump, pause, super, cambio): %s, ocultas al entrar %s" % [pieces,
				hidden_in_intro]
	if not turned or not boosted or not braked:
		return "girar %s, acelerar %s, frenar %s" % [turned, boosted, braked]
	if not paused:
		return "el botón de pausa no abrió el menú"
	return true


static func _touch(controls: TouchControls, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = at
	event.pressed = pressed
	controls.handle_input(event)
