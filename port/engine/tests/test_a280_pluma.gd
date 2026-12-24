extends RefCounted
## A280: efecto del monitor Feather (pluma): gravedad reducida, duración,
## música con reinicio/prioridad e icono en la barra de efectos.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN_16_9 := Vector2i(427, 240)
const EXPECTED_OFF_ALPHA := 56.0 / 128.0


static func _make_level(rules: ZoneRules = null, frame: int = 9) -> Level:
	var lv := Level.new()
	lv.zone = rules
	lv.load_map(H.flat_floor_map(), null, frame)
	lv.add_player(ReplayInput.new(), 200, 140)
	return lv


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _sim_jump(p: Player, lv: Level, underwater: bool,
		with_feather: bool) -> Dictionary:
	p.underwater = underwater
	p.grounded = true
	p.jumping = false
	p.rolling = false
	p.width_radius = C.SONIC_WIDTH_RADIUS
	p.height_radius = C.SONIC_HEIGHT_RADIUS
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.set_pixel_position(200, 140)
	p.input_source = ReplayInput.new()
	lv.tick()
	var start_y := p.pixel_y()
	if with_feather:
		PlayerHealth.give_feather(p)
	else:
		p.feather = false
		p.feather_time = 0
	var s := InputState.new()
	s.jump_pressed = true
	s.jump_held = true
	var hold := InputState.new()
	hold.jump_held = true
	p.input_source = ReplayInput.new().add(s, 1).add(hold, 240)
	lv.tick()
	var min_y := p.pixel_y()
	var ticks := 1
	for _i in 240:
		if p.grounded:
			break
		lv.tick()
		ticks += 1
		if p.pixel_y() < min_y:
			min_y = p.pixel_y()
	return {"height": start_y - min_y, "ticks": ticks}


static func _expected_jump(jump_force: int, gravity: int) -> Dictionary:
	# Sonic_Jump baja el centro ROLL_Y_SHIFT px; luego ObjectMoveAndFall mueve
	# con la velocidad vieja y suma gravedad en cada tick en el aire.
	var y_sub := C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	var ysp := -jump_force
	var min_y := y_sub >> C.SUBPIXEL_SHIFT
	var ticks := 1
	for _i in 240:
		y_sub += ysp
		ysp = mini(ysp + gravity, C.MAX_FALL_SPEED)
		ticks += 1
		var py := y_sub >> C.SUBPIXEL_SHIFT
		if py < min_y:
			min_y = py
		if y_sub >= 0:
			break
	return {"height": -min_y, "ticks": ticks}


static func _air_gravity_delta(p: Player, lv: Level) -> int:
	p.grounded = false
	p.jumping = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.set_pixel_position(200, 64)
	p.input_source = ReplayInput.new()
	var before := p.ysp
	lv.tick()
	return p.ysp - before


func test_constantes_y_monitor() -> Variant:
	var res: Variant = _expect("constantes", [C.FEATHER_GRAVITY, C.FEATHER_UW_GRAVITY, C.FEATHER_TIME], [38, 11, 1320])
	if typeof(res) == TYPE_BOOL and not ("feather" in Monitor.EFFECTS):
		res = "feather no está en Monitor.EFFECTS"
	if typeof(res) == TYPE_BOOL and "feather" in Monitor.PENDING:
		res = "feather sigue en Monitor.PENDING"
	if typeof(res) == TYPE_BOOL and ObjectSampleNames.MONITOR_EFFECTS.has("feather"):
		res = "feather no debe tener muestra de efecto (es música)"
	if typeof(res) != TYPE_BOOL:
		return res
	var lv := _make_level()
	var p := lv.players[0]
	Monitor.create(1, "m", 240, 140, "feather").apply_effect(p, lv)
	var got := [p.feather, p.feather_time]
	lv.free()
	return _expect("apply_effect feather", got, [true, C.FEATHER_TIME])


func test_salto_con_pluma_aire() -> Variant:
	var lv := _make_level()
	var p := lv.players[0]
	var normal := _sim_jump(p, lv, false, false)
	var feather := _sim_jump(p, lv, false, true)
	lv.free()
	var exp_normal := _expected_jump(C.JUMP_FORCE, C.GRAVITY)
	var exp_feather := _expected_jump(C.JUMP_FORCE, C.FEATHER_GRAVITY)
	if feather["height"] <= normal["height"] or feather["ticks"] <= normal["ticks"]:
		return "la pluma debe saltar más alto y durar más: normal=%s feather=%s" % [str(normal), str(feather)]
	if normal["height"] != exp_normal["height"] or feather["height"] != exp_feather["height"]:
		return "alturas fuera de las constantes: normal=%s/%s feather=%s/%s" % [
			str(normal["height"]), str(exp_normal["height"]),
			str(feather["height"]), str(exp_feather["height"])]
	return true


func test_salto_con_pluma_agua() -> Variant:
	var lv := _make_level()
	var p := lv.players[0]
	var normal := _sim_jump(p, lv, true, false)
	var feather := _sim_jump(p, lv, true, true)
	lv.free()
	if feather["height"] <= normal["height"] or feather["ticks"] <= normal["ticks"]:
		return "en agua la pluma debe saltar más alto y durar más: normal=%s feather=%s" % [str(normal), str(feather)]
	return true


func test_duracion_dos_plumas_y_agua() -> Variant:
	var lv := _make_level()
	var p := lv.players[0]
	PlayerHealth.give_feather(p)
	var g1 := _air_gravity_delta(p, lv)
	if g1 != C.FEATHER_GRAVITY:
		lv.free()
		return "gravedad con pluma: %d; esperado %d" % [g1, C.FEATHER_GRAVITY]

	# Segunda pluma: no acumula reducción y reinicia el tiempo.
	PlayerHealth.give_feather(p)
	var res: Variant = _expect("tiempo tras segunda pluma", p.feather_time, C.FEATHER_TIME)
	var g2 := _air_gravity_delta(p, lv)
	if typeof(res) == TYPE_BOOL:
		res = _expect("gravedad tras segunda pluma", g2, C.FEATHER_GRAVITY)

	# Entrar y salir del agua con pluma activa.
	if typeof(res) == TYPE_BOOL:
		p.underwater = true
		res = _expect("gravedad pluma en agua", _air_gravity_delta(p, lv), C.FEATHER_UW_GRAVITY)
	if typeof(res) == TYPE_BOOL:
		p.underwater = false
		res = _expect("gravedad pluma fuera de agua", _air_gravity_delta(p, lv), C.FEATHER_GRAVITY)

	# Duración exacta FEATHER_TIME.
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_feather(p)
		for _i in C.FEATHER_TIME - 1:
			PlayerHealth.display_timers(p)
		res = _expect("pluma activa en tick FEATHER_TIME - 1", [p.feather, p.feather_time], [true, 1])
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.display_timers(p)
		res = _expect("pluma terminada en tick FEATHER_TIME", [p.feather, p.feather_time], [false, 0])
	if typeof(res) == TYPE_BOOL:
		res = _expect("gravedad normal tras terminar pluma", _air_gravity_delta(p, lv), C.GRAVITY)
	if typeof(res) == TYPE_BOOL:
		p.underwater = true
		res = _expect("gravedad normal en agua tras terminar pluma", _air_gravity_delta(p, lv), C.UW_GRAVITY)

	lv.free()
	return res


func test_morir_y_reaparecer_quitan_pluma() -> Variant:
	var lv := _make_level()
	var p := lv.players[0]
	PlayerHealth.give_feather(p)
	PlayerHealth.kill(p)
	var after_kill := p.feather
	PlayerHealth.give_feather(p)
	PlayerHealth.respawn(p, 200, 140)
	var after_respawn := [p.feather, p.feather_time]
	lv.free()
	if after_kill:
		return "kill() no quitó feather"
	return _expect("respawn() debe limpiar feather y feather_time", after_respawn, [false, 0])


func test_musica_prioridad_y_reinicio() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var p := lv.players[0]
	var m := LevelMusic.new()
	m.attach(lv, audio)

	# Pluma activa: pista feather, vol 65, sin bucle.
	PlayerHealth.give_feather(p)
	m.sync()
	var res: Variant = _expect("música pluma activa",
		[m.current_state(), audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
		[LevelMusic.State.FEATHER, "feather", 65, false])

	# Segundo monitor de pluma reinicia la pista una sola vez.
	if typeof(res) == TYPE_BOOL:
		for _i in 400:
			PlayerHealth.display_timers(p)
		audio.play_music(SampleNames.FEATHER, false, false, 65, 5.0)
		m.sync()
		res = _expect("sin reinicio sin subir tiempo", audio.music_start_position(), 5.0)
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_feather(p)
		m.sync()
		res = _expect("segundo monitor pluma reinicia",
			[p.feather_time, audio.current_music_id(), audio.music_start_position()],
			[C.FEATHER_TIME, "feather", 0.0])
	if typeof(res) == TYPE_BOOL:
		audio.play_music(SampleNames.FEATHER, false, false, 65, 3.0)
		m.sync()
		m.sync()
		res = _expect("un solo reinicio de pluma", audio.music_start_position(), 3.0)

	# Prioridad: Invencibilidad > Pluma > Zapatillas > Nivel.
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_speed_shoes(p)
		m.sync()
		res = _expect("pluma gana a zapatillas", m.current_state(), LevelMusic.State.FEATHER)
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_invincibility(p)
		m.sync()
		res = _expect("invencibilidad gana a pluma", m.current_state(), LevelMusic.State.INVINCIBLE)
	if typeof(res) == TYPE_BOOL:
		p.invincible = false
		p.invincibility_time = 0
		m.sync()
		res = _expect("vuelve a pluma al acabar invencibilidad", m.current_state(), LevelMusic.State.FEATHER)
	if typeof(res) == TYPE_BOOL:
		p.feather = false
		p.feather_time = 0
		m.sync()
		res = _expect("pasa a zapatillas al acabar pluma", m.current_state(), LevelMusic.State.SPEED_SHOES)
	if typeof(res) == TYPE_BOOL:
		p.speed_shoes = false
		p.speedshoes_time = 0
		m.sync()
		res = _expect("vuelve al nivel", m.current_state(), LevelMusic.State.LEVEL)

	m.detach()
	m.free()
	lv.free()
	audio.free()
	return res


func test_icono_hud_pluma() -> Variant:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN_16_9, true, ReplayInput.new())
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	var sprite: Sprite2D = hud.effect_icons["pluma"]
	hud.tick()
	var off_a := sprite.modulate.a
	PlayerHealth.give_feather(p)
	hud.tick()
	var on_a := sprite.modulate.a
	p.feather = false
	hud.tick()
	var back_a := sprite.modulate.a
	sc.free()
	if not is_equal_approx(off_a, EXPECTED_OFF_ALPHA):
		return "icono pluma apagado inicial: %.4f; esperado %.4f" % [off_a, EXPECTED_OFF_ALPHA]
	if not is_equal_approx(on_a, 1.0):
		return "icono pluma encendido: %.4f; esperado 1.0" % on_a
	if not is_equal_approx(back_a, EXPECTED_OFF_ALPHA):
		return "icono pluma vuelto a apagar: %.4f; esperado %.4f" % [back_a, EXPECTED_OFF_ALPHA]
	return true
