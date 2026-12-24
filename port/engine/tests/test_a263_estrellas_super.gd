extends RefCounted
## Pruebas de A263: la estrella de Super Sonic en The Doomsday pasa por chica,
## mediana, grande, mediana y chica, se queda en el mundo y vuelve a nacer cada
## 12 ticks.

const A104 := preload("res://engine/tests/test_a104_destellos.gd")

const CYCLE := 12
## Lado esperado en cada tick del ciclo; 0 = nada visible.
const SIZES_BY_AGE: Array[int] = [0, 0, 13, 13, 29, 29, 47, 47, 29, 29, 13, 13]


static func _super_setup(inp: InputSource) -> Dictionary:
	return A104._make_active_setup(UserSettings.DoomsdayForm.SUPER, inp, true)


static func _birth_of(p: FlightPlayer) -> Vector2:
	return Vector2(roundi(p.x_px()), roundi(p.collision_y_px()) - 6)


## Comprueba la estrella en la edad `age` de un ciclo nacido en `birth`.
static func _star_error(sv: FlightSparklesView, age: int, birth: Vector2) -> String:
	var side := SIZES_BY_AGE[age]
	if side == 0:
		return "" if sv.visible_super_count() == 0 else "edad %d: debe estar oculta" % age
	if sv.visible_super_count() != 1:
		return "edad %d: debe verse la estrella" % age
	var sp := sv.super_stars.sprite
	if sp.texture.get_size() != Vector2(side, side):
		return "edad %d: tamaño %s (esperado %d)" % [age, str(sp.texture.get_size()), side]
	var half := floori(side / 2.0)
	if sp.offset != Vector2(-half, -half):
		return "edad %d: hotspot mal, offset=%s" % [age, str(sp.offset)]
	var expected := birth - Vector2(12.0 * age, 0.0)
	if sp.position != expected:
		return "edad %d: posición %s (esperada %s)" % [age, str(sp.position), str(expected)]
	return ""


static func _white_error(tex: Texture2D) -> String:
	var img := tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and (c.r < 1.0 or c.g < 1.0 or c.b < 1.0):
				return "píxel visible no blanco en (%d,%d): %s" % [x, y, str(c)]
	return ""


func test_patron_de_cinco_pasos_fijo_en_el_mundo() -> Variant:
	var st := A104._isolate()
	var inp := A104.ScriptedInput.new()
	# Impulsa y sube mientras hay estrellas vivas; luego avanza y baja. El
	# impulso va al principio: más adelante en X ya no se permite.
	for i in 72:
		var up := i < 30
		inp.frames.append(InputState.make(false, i >= 32 and i < 50, up, not up, i == 2, i == 2))
	var ctx := _super_setup(inp)
	var lv: FlightLevel = ctx["level"]
	var p: FlightPlayer = ctx["player"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view

	var err := "" if bool(ctx["ok"]) else "FlightPlayerView.setup falló"
	var birth := Vector2.ZERO
	var births: Array[Vector2] = []
	var boosted := false
	var node: Sprite2D = sv.super_stars.sprite if err == "" else null

	# t = 0 es el estado tras setup, sin ningún tick.
	for t in 72:
		if err != "":
			break
		if t > 0:
			lv.tick()
			pv.tick()
		boosted = boosted or p.boost_timer > 0
		var age := t % CYCLE
		if age == 0:
			birth = _birth_of(p)
			births.append(birth)
		err = _star_error(sv, age, birth)
		if err == "" and (sv.super_stars.get_child_count() != 1 or sv.super_stars.sprite != node):
			err = "se crearon o cambiaron nodos de la estrella"
		if err == "" and sv.visible_hyper_count() != 0:
			err = "en SUPER apareció estrella Hyper"
		if err == "" and node.visible:
			if node.z_index >= pv.sprite.z_index or node.material != null:
				err = "la estrella debe ir detrás de Sonic y sin material"
			elif SIZES_BY_AGE[age] > 13:
				# La chica es «starl 4» tal cual, con sus bordes azulados.
				err = _white_error(node.texture)
		if err != "":
			err = "tick %d: %s" % [t, err]

	if err == "" and not boosted:
		err = "la prueba no llegó a usar el impulso"
	if err == "" and (births[1].x == births[0].x or births[1].y == births[0].y):
		err = "Sonic no se movió entre nacimientos: %s" % str(births)

	pv.free()
	lv.free()
	A104._restore(st)
	return true if err == "" else err


## Avanza hasta dejar la estrella visible.
static func _show_star(lv: FlightLevel, pv: FlightPlayerView) -> bool:
	for _t in CYCLE:
		if pv.sparkles_view.visible_super_count() == 1:
			return true
		lv.tick()
		pv.tick()
	return false


## Tras ocultarse, el ciclo nuevo arranca en el primer tick.
static func _new_cycle_error(lv: FlightLevel, pv: FlightPlayerView, p: FlightPlayer) -> String:
	var birth := Vector2.ZERO
	for age in CYCLE:
		lv.tick()
		pv.tick()
		if age == 0:
			birth = _birth_of(p)
		var err := _star_error(pv.sparkles_view, age, birth)
		if err != "":
			return "ciclo nuevo, " + err
	return ""


func test_opcion_y_forma_en_vivo() -> Variant:
	var st := A104._isolate()
	var ctx := _super_setup(A104.ScriptedInput.new())
	var lv: FlightLevel = ctx["level"]
	var p: FlightPlayer = ctx["player"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view
	var s := UserSettings.active()
	var err := ""

	for toggle: String in ["opcion", "forma"]:
		if err == "" and not _show_star(lv, pv):
			err = "no salió la estrella antes de cambiar %s" % toggle
		if err == "":
			if toggle == "opcion":
				s.super_stars = false
			else:
				s.doomsday_form = UserSettings.DoomsdayForm.HYPER
			s.apply_all(null)
			if sv.visible_super_count() != 0:
				err = "al cambiar %s la estrella no desapareció al momento" % toggle
		if err == "":
			for t in CYCLE:
				lv.tick()
				pv.tick()
				if sv.visible_super_count() != 0:
					err = "cambiada %s, salió estrella en tick %d" % [toggle, t]
					break
		if err == "":
			s.super_stars = true
			s.doomsday_form = UserSettings.DoomsdayForm.SUPER
			s.apply_all(null)
			err = _new_cycle_error(lv, pv, p)

	pv.free()
	lv.free()
	A104._restore(st)
	return true if err == "" else err


func test_estados_entrada_victoria_y_derrota() -> Variant:
	var st := A104._isolate()
	var s := UserSettings.active()
	s.doomsday_form = UserSettings.DoomsdayForm.SUPER
	s.apply_all(null)
	var err := ""

	# 1. Entrada con jefe: oculta en WAITING_BOSS, visible al entrar volando.
	var lv := FlightLevel.new()
	lv.auto_step = false
	lv.setup(A104.VIEW_16_9, 2)
	lv.set_spawning_enabled(false)
	lv.set_boss_enabled(false)
	var p := lv.add_player(A104.ScriptedInput.new())
	p.set_entry_waits_for_boss(true)
	var pv := FlightPlayerView.new()
	pv.setup(FlightSceneAssets.load_from_json(A104.SCENE_JSON), p, A104.OBJ_SONIC, A104.OBJ_SONIC_DEATH,
			FlightSparklesView.DEFAULT_SPARKLE_HANDLE, DeathEggFallSim.ESCENA_JSON_PATH)
	for t in CYCLE:
		lv.tick()
		pv.tick()
		if pv.sparkles_view.visible_super_count() != 0:
			err = "en WAITING_BOSS salió estrella (tick %d)" % t
			break
	if err == "":
		p.begin_entry_fly_in()
		if not _show_star(lv, pv) or p.state != FlightPlayer.State.ENTERING:
			err = "no salió estrella durante la entrada volando"
	pv.free()
	lv.free()

	# 2. Victoria: visible hasta salir de la pantalla.
	if err == "":
		var ctx := _super_setup(A104.ScriptedInput.new())
		var lv_v: FlightLevel = ctx["level"]
		var p_v: FlightPlayer = ctx["player"]
		var pv_v: FlightPlayerView = ctx["view"]
		p_v.trigger_victory()
		var seen := false
		for _t in 600:
			lv_v.tick()
			pv_v.tick()
			if p_v.victory_exited_screen:
				break
			seen = seen or pv_v.sparkles_view.visible_super_count() == 1
		if not seen or not p_v.victory_exited_screen:
			err = "VICTORY: vista=%s salida=%s" % [str(seen), str(p_v.victory_exited_screen)]
		elif pv_v.sparkles_view.visible_super_count() != 0:
			err = "tras salir en VICTORY sigue la estrella"
		pv_v.free()
		lv_v.free()

	# 3. Derrota: desaparece al momento.
	if err == "":
		var ctx_d := _super_setup(A104.ScriptedInput.new())
		var lv_d: FlightLevel = ctx_d["level"]
		var p_d: FlightPlayer = ctx_d["player"]
		var pv_d: FlightPlayerView = ctx_d["view"]
		if not _show_star(lv_d, pv_d):
			err = "no salió estrella antes de la derrota"
		else:
			p_d.trigger_defeat()
			lv_d.tick()
			pv_d.tick()
			if pv_d.sparkles_view.visible_super_count() != 0:
				err = "en DEFEATED sigue la estrella"
		pv_d.free()
		lv_d.free()

	A104._restore(st)
	return true if err == "" else err
