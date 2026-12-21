extends RefCounted
## Pruebas de A104: destellos orbitales de Hyper y estela de impulso de Super
## en The Doomsday (FlightSparklesView integrada en FlightPlayerView).

const VIEW_16_9 := Vector2i(427, 240)
const SCENE_JSON := "res://assets/doomsday/escena.json"
const OBJ_SONIC := 768
const OBJ_SONIC_DEATH := 727
const TEST_CONFIG := "user://test_a104_settings.cfg"


class ScriptedInput extends InputSource:
	var frames: Array = []
	var index: int = 0

	func poll() -> InputState:
		if index < frames.size():
			var s: InputState = frames[index]
			index += 1
			return s
		return InputState.new()


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var s := UserSettings.active()
	var prev_form := s.doomsday_form
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg, "doomsday_form": prev_form}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.doomsday_form = state["doomsday_form"] as UserSettings.DoomsdayForm
	s.apply_all(null)


static func _make_active_setup(form: UserSettings.DoomsdayForm, inp: InputSource) -> Dictionary:
	var s := UserSettings.active()
	s.doomsday_form = form
	s.apply_all(null)

	var lv := FlightLevel.new()
	lv.auto_step = false
	lv.setup(VIEW_16_9, 104)
	lv.set_spawning_enabled(false)
	lv.set_boss_enabled(false)
	var p := lv.add_player(ScriptedInput.new())
	while p.state == FlightPlayer.State.ENTERING:
		lv.tick()
	p.input_source = inp

	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	var pv := FlightPlayerView.new()
	var ok := pv.setup(assets, p, OBJ_SONIC, OBJ_SONIC_DEATH)
	return {"level": lv, "player": p, "view": pv, "ok": ok}


func test_hyper_tres_destellos_orbita_z_y_bucle() -> Variant:
	var st := _isolate()
	var ctx := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new())
	var lv: FlightLevel = ctx["level"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view

	var err := ""
	if not bool(ctx["ok"]) or sv == null or sv.get_parent() != pv:
		err = "FlightPlayerView no creó FlightSparklesView como hija"

	if err == "":
		var count0 := sv.visible_hyper_count()
		var super0 := sv.active_super_count()
		if count0 != 3 or super0 != 0:
			err = "tras setup en HYPER se esperan 3 destellos y 0 de super: hyper=%d super=%d" % [count0, super0]

	var seen_textures: Dictionary = {}
	var seen_behind := false
	var seen_front := false
	var angle_start := sv.hyper_angle if sv != null else 0.0
	var prev_angle := angle_start

	if err == "":
		for t in 32:
			lv.tick()
			pv.tick()
			if sv.visible_hyper_count() != 3:
				err = "tick %d: destellos Hyper visibles=%d (esperado 3)" % [t, sv.visible_hyper_count()]
				break
			var expected_angle := fposmod(angle_start + float(t + 1) * FlightSparklesView.HYPER_ANGLE_STEP, TAU)
			if absf(sv.hyper_angle - expected_angle) > 0.001:
				err = "tick %d: ángulo=%.4f esperado=%.4f" % [t, sv.hyper_angle, expected_angle]
				break
			if t < 31 and is_equal_approx(sv.hyper_angle, prev_angle):
				err = "tick %d: el ángulo no avanzó" % t
				break
			prev_angle = sv.hyper_angle

			var center := sv.hyper_center()
			for i in 3:
				var sp := sv.hyper_sprites[i]
				var ang_i := sv.hyper_sparkle_angle(i)
				var ang_next := sv.hyper_sparkle_angle((i + 1) % 3)
				var diff := fposmod(ang_next - ang_i, TAU)
				if absf(diff - (TAU / 3.0)) > 0.001:
					err = "tick %d: separación entre %d y %d = %.4f (esperado 120°)" % [t, i, (i + 1) % 3, diff]
					break
				var dist := sp.position.distance_to(center)
				if absf(dist - FlightSparklesView.HYPER_RADIUS_PX) > 1.5:
					err = "tick %d: radio destello %d = %.2f (esperado ~%.1f)" % [t, i, dist, FlightSparklesView.HYPER_RADIUS_PX]
					break
				if sin(ang_i) < -0.05:
					seen_behind = true
					if sp.z_index >= pv.sprite.z_index:
						err = "tick %d: destello superior %d no está detrás de Sonic (z=%d)" % [t, i, sp.z_index]
						break
				elif sin(ang_i) > 0.05:
					seen_front = true
					if sp.z_index <= pv.sprite.z_index:
						err = "tick %d: destello inferior %d no está delante de Sonic (z=%d)" % [t, i, sp.z_index]
						break
				if not (sp.material is ShaderMaterial):
					err = "tick %d: destello %d sin ShaderMaterial de HyperPalette" % [t, i]
					break
				seen_textures[sp.texture] = true
			if err != "":
				break

	if err == "" and (not seen_behind or not seen_front):
		err = "no se observaron ambas mitades de órbita: behind=%s front=%s" % [str(seen_behind), str(seen_front)]
	if err == "" and seen_textures.size() < 2:
		err = "los destellos Hyper no animaron entre ambos cuadros (texturas vistas=%d)" % seen_textures.size()

	pv.free()
	lv.free()
	_restore(st)
	return true if err == "" else err


func test_super_estela_solo_en_impulso_cada_4_ticks_y_desaparece() -> Variant:
	var st := _isolate()
	var inp := ScriptedInput.new()
	# 10 ticks sin impulso, luego impulso en tick 10 (jump_pressed), luego 60 ticks libres.
	for i in 80:
		var jp := (i == 10)
		inp.frames.append(InputState.make(false, false, false, false, jp, jp))

	var ctx := _make_active_setup(UserSettings.DoomsdayForm.SUPER, inp)
	var lv: FlightLevel = ctx["level"]
	var p: FlightPlayer = ctx["player"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view

	var err := ""
	# 1. 10 ticks sin impulso: sin destellos Hyper ni estela Super.
	for t in 10:
		lv.tick()
		pv.tick()
		if sv.visible_hyper_count() != 0 or sv.active_super_count() != 0:
			err = "sin impulso (tick %d) no debe haber destellos: hyper=%d super=%d" % [
				t, sv.visible_hyper_count(), sv.active_super_count()
			]
			break

	# 2. Durante el impulso (30 ticks, boost_timer > 0 en ticks 0..28 del impulso):
	#    aparece 1 destello en ticks 0, 4, 8, 12, 16, 20, 24, 28 (cada 4 ticks).
	var spawned_ticks: Array[int] = []
	var first_sprite: Sprite2D = null
	var first_pos := Vector2.ZERO
	var first_spawn_player_x := 0.0
	var first_stayed_fixed := true
	var prev_total_spawns := 0
	var seen_ys: Array[float] = []

	if err == "":
		for bt in 35:
			var before_ids: Dictionary = {}
			for e in sv.super_entries:
				before_ids[e["sprite"]] = true

			var was_boosting := p.boost_timer > 0
			lv.tick()
			pv.tick()

			if sv.visible_hyper_count() != 0:
				err = "en SUPER apareció destello Hyper (bt=%d)" % bt
				break

			var newly_spawned := 0
			for e in sv.super_entries:
				var sp: Sprite2D = e["sprite"]
				if not before_ids.has(sp):
					newly_spawned += 1
					if sp.position.x >= p.x_px():
						err = "destello Super en bt=%d no está detrás de Sonic (sp.x=%.1f, p.x=%.1f)" % [bt, sp.position.x, p.x_px()]
						break
					if sp.z_index >= pv.sprite.z_index:
						err = "destello Super en bt=%d no está detrás de Sonic en Z (z=%d)" % [bt, sp.z_index]
						break
					seen_ys.append(sp.position.y)
					if first_sprite == null:
						first_sprite = sp
						first_pos = sp.position
						first_spawn_player_x = p.x_px()
			if err != "":
				break

			if newly_spawned > 0:
				spawned_ticks.append(bt)
				prev_total_spawns += newly_spawned

			# Comprobar que el primer destello queda fijo en pantalla mientras Sonic avanza.
			if first_sprite != null and is_instance_valid(first_sprite) and absf(p.x_px() - first_spawn_player_x) > 4.0:
				if first_sprite.position != first_pos:
					first_stayed_fixed = false

			# En ticks sin boost_timer > 0 (y sin haber iniciado boost en este tick) no debe crear nuevos.
			if p.boost_timer == 0 and not was_boosting and newly_spawned > 0:
				err = "apareció destello Super sin boost_timer > 0 (bt=%d)" % bt
				break

	if err == "":
		if spawned_ticks.size() < 4:
			err = "se esperaban varios destellos durante el impulso, hubo %s" % str(spawned_ticks)
		else:
			for i in range(1, spawned_ticks.size()):
				if spawned_ticks[i] - spawned_ticks[i - 1] != 4:
					err = "intervalo entre destellos Super != 4 ticks: %s" % str(spawned_ticks)
					break
	if err == "" and not first_stayed_fixed:
		err = "destello Super no quedó fijo en pantalla al avanzar Sonic"

	# 3. Tras acabar el impulso, esperar suficientes ticks para que todos terminen su animación y desaparezcan.
	if err == "":
		for _t in 30:
			lv.tick()
			pv.tick()
		if sv.active_super_count() != 0:
			err = "los destellos Super no desaparecieron al terminar su animación: quedan %d" % sv.active_super_count()

	pv.free()
	lv.free()
	_restore(st)
	return true if err == "" else err


func test_no_hay_destellos_en_derrota_victoria_ni_entrada() -> Variant:
	var st := _isolate()
	var err := ""

	# 1. En ENTERING (HYPER): no visibles.
	var s := UserSettings.active()
	s.doomsday_form = UserSettings.DoomsdayForm.HYPER
	s.apply_all(null)
	var lv_ent := FlightLevel.new()
	lv_ent.auto_step = false
	lv_ent.setup(VIEW_16_9, 1)
	lv_ent.set_spawning_enabled(false)
	lv_ent.set_boss_enabled(false)
	var p_ent := lv_ent.add_player(ScriptedInput.new())
	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	var pv_ent := FlightPlayerView.new()
	pv_ent.setup(assets, p_ent, OBJ_SONIC, OBJ_SONIC_DEATH)
	lv_ent.tick()
	pv_ent.tick()
	if pv_ent.sparkles_view.visible_hyper_count() != 0 or pv_ent.sparkles_view.active_super_count() != 0:
		err = "en ENTERING no debe haber destellos: hyper=%d super=%d" % [
			pv_ent.sparkles_view.visible_hyper_count(), pv_ent.sparkles_view.active_super_count()
		]
	pv_ent.free()
	lv_ent.free()

	# 2. En DEFEATED y VICTORY (HYPER).
	if err == "":
		var ctx_h := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new())
		var lv_h: FlightLevel = ctx_h["level"]
		var p_h: FlightPlayer = ctx_h["player"]
		var pv_h: FlightPlayerView = ctx_h["view"]
		lv_h.tick()
		pv_h.tick()
		p_h.trigger_defeat()
		lv_h.tick()
		pv_h.tick()
		if pv_h.sparkles_view.visible_hyper_count() != 0:
			err = "en DEFEATED (HYPER) siguen visibles %d destellos" % pv_h.sparkles_view.visible_hyper_count()
		pv_h.free()
		lv_h.free()

	if err == "":
		var ctx_v := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new())
		var lv_v: FlightLevel = ctx_v["level"]
		var p_v: FlightPlayer = ctx_v["player"]
		var pv_v: FlightPlayerView = ctx_v["view"]
		lv_v.tick()
		pv_v.tick()
		p_v.trigger_victory()
		lv_v.tick()
		pv_v.tick()
		if pv_v.sparkles_view.visible_hyper_count() != 0:
			err = "en VICTORY (HYPER) siguen visibles %d destellos" % pv_v.sparkles_view.visible_hyper_count()
		pv_v.free()
		lv_v.free()

	# 3. En DEFEATED (SUPER durante impulso): desaparecen los destellos activos.
	if err == "":
		var inp_s := ScriptedInput.new()
		for _i in 5:
			inp_s.frames.append(InputState.make(true, false, false, false, false, false))
		inp_s.frames.append(InputState.make(false, false, false, false, true, true))
		var ctx_s := _make_active_setup(UserSettings.DoomsdayForm.SUPER, inp_s)
		var lv_s: FlightLevel = ctx_s["level"]
		var p_s: FlightPlayer = ctx_s["player"]
		var pv_s: FlightPlayerView = ctx_s["view"]
		for _i in 6:
			lv_s.tick()
			pv_s.tick()
		var had_super := pv_s.sparkles_view.active_super_count() > 0
		p_s.trigger_defeat()
		lv_s.tick()
		pv_s.tick()
		if not had_super or pv_s.sparkles_view.active_super_count() != 0:
			err = "en DEFEATED (SUPER) fallo al limpiar estela: had=%s now=%d" % [
				str(had_super), pv_s.sparkles_view.active_super_count()
			]
		pv_s.free()
		lv_s.free()

	_restore(st)
	return true if err == "" else err
