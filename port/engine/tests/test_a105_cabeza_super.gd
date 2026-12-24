extends RefCounted
## Pruebas de A105: cabeza de Super/Hyper en el HUD de The Doomsday.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const FINAL_FALL_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const DOOMSDAY_JSON := "res://assets/doomsday/escena.json"
const SUPER_ICON_IMAGE_ID := 9917

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a105_settings.cfg"


class DummyInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var prev_args: Variant = LevelHud.cmdline_args_override
	var s := UserSettings.active()
	var prev_form := s.doomsday_form
	var prev_hud_style := s.hud_style
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	LevelHud.cmdline_args_override = PackedStringArray()
	s.reset_to_defaults()
	s.apply_all(null)
	return {
		"config_path": prev_cfg,
		"cmdline_args": prev_args,
		"doomsday_form": prev_form,
		"hud_style": prev_hud_style,
	}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	LevelHud.cmdline_args_override = state["cmdline_args"]
	TouchAvailability.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.doomsday_form = state["doomsday_form"] as UserSettings.DoomsdayForm
	s.hud_style = state["hud_style"] as UserSettings.HudStyle
	s.apply_all(null)


static func _super_icon_data() -> Dictionary:
	var assets := FlightSceneAssets.load_from_json(DOOMSDAY_JSON)
	var tex := assets.load_image_texture(SUPER_ICON_IMAGE_ID)
	var hotspot := assets.image_hotspot(SUPER_ICON_IMAGE_ID)
	return {"texture": tex, "hotspot": hotspot}


static func _tint_color(mat: ShaderMaterial) -> Color:
	var v: Variant = mat.get_shader_parameter("target_tint")
	if v is Vector3:
		var vec := v as Vector3
		return Color(vec.x, vec.y, vec.z, 1.0)
	return Color.BLACK


func test_doomsday_icono_super_y_hyper() -> Variant:
	var st := _isolate()
	var err := ""
	var expected := _super_icon_data()
	var expected_tex: Texture2D = expected["texture"]
	var s := UserSettings.active()

	# 1. Arranque en HYPER: textura 9917 + mismo material HyperPalette que Sonic.
	s.doomsday_form = UserSettings.DoomsdayForm.HYPER
	s.apply_all(null)
	var dd: Node2D = DOOMSDAY_SCENE.instantiate()
	var ok: bool = dd.setup(VIEW_16_9, true, DummyInput.new())
	if not ok or dd.hud == null or dd.player_view == null:
		err = "no se pudo armar The Doomsday en HYPER"
	elif dd.hud.icon.texture != expected_tex:
		err = "HYPER: icono de HUD no es la textura 9917"
	elif not (dd.hud.icon.material is ShaderMaterial):
		err = "HYPER: icono de HUD no lleva ShaderMaterial de HyperPalette"
	elif dd.hud.icon.material != dd.player_view.sprite.material:
		err = "HYPER: icono de HUD no comparte material con sprite de Sonic"
	else:
		var mat := dd.hud.icon.material as ShaderMaterial
		if mat.shader != HyperPalette.SHADER or not bool(mat.get_shader_parameter("active")):
			err = "HYPER: shader o active inválido en material del icono"
		else:
			var t0 := _tint_color(mat)
			for _i in 6:
				dd.level.tick()
			var t6 := _tint_color(mat)
			var exp_t6 := HyperPalette.tint_for_tick(dd.player_view.color_tick)
			if t0.is_equal_approx(t6) or not t6.is_equal_approx(exp_t6):
				err = "HYPER: tinte del icono no avanza con Sonic (t0=%s t6=%s esperado=%s)" % [
					str(t0), str(t6), str(exp_t6)
				]

	# 2. Cambio en caliente a SUPER: conserva textura 9917, quita material.
	if err == "":
		s.doomsday_form = UserSettings.DoomsdayForm.SUPER
		s.apply_all(null)
		if dd.hud.icon.texture != expected_tex:
			err = "SUPER tras cambio: icono perdió la textura 9917"
		elif dd.hud.icon.material != null:
			err = "SUPER tras cambio: icono conservó material (%s)" % str(dd.hud.icon.material)
		else:
			for _i in 4:
				dd.level.tick()
			if dd.hud.icon.material != null or dd.hud.icon.texture != expected_tex:
				err = "SUPER tras ticks: material o textura cambiaron"

	# 3. Vuelta en caliente a HYPER: recupera material compartido con Sonic.
	if err == "":
		s.doomsday_form = UserSettings.DoomsdayForm.HYPER
		s.apply_all(null)
		if dd.hud.icon.texture != expected_tex:
			err = "vuelta a HYPER: icono perdió la textura 9917"
		elif not (dd.hud.icon.material is ShaderMaterial) or dd.hud.icon.material != dd.player_view.sprite.material:
			err = "vuelta a HYPER: icono no recuperó material de HyperPalette"

	dd.free()

	# 4. Arranque directo en SUPER: textura 9917 sin material.
	if err == "":
		s.doomsday_form = UserSettings.DoomsdayForm.SUPER
		s.apply_all(null)
		var dd_super: Node2D = DOOMSDAY_SCENE.instantiate()
		var ok_s: bool = dd_super.setup(VIEW_16_9, true, DummyInput.new())
		if not ok_s or dd_super.hud == null:
			err = "no se pudo armar The Doomsday en SUPER"
		elif dd_super.hud.icon.texture != expected_tex:
			err = "arranque SUPER: icono no es la textura 9917"
		elif dd_super.hud.icon.material != null:
			err = "arranque SUPER: icono no debe llevar material (%s)" % str(dd_super.hud.icon.material)
		dd_super.free()

	_restore(st)
	return true if err == "" else err


func test_posicion_coincide_pc_y_movil_en_todas_las_vistas() -> Variant:
	var st := _isolate()
	var err := ""
	var expected := _super_icon_data()
	var expected_tex: Texture2D = expected["texture"]
	var super_hs: Vector2i = expected["hotspot"]
	var normal_hs: Vector2i = PlayerAnimationData.for_object(LevelHud.ICON_OBJECT).get_direction(0, 0).hotspots[0]

	for view in ALL_VIEWS:
		if err != "":
			break
		var ff: Node2D = FINAL_FALL_1.instantiate()
		var dd: Node2D = DOOMSDAY_SCENE.instantiate()
		if not ff.setup(view, true, DummyInput.new()) or not dd.setup(view, true, DummyInput.new()):
			err = "no se pudo armar escena en vista %s" % str(view)
			ff.free()
			dd.free()
			break
		for layout_id in [HudLayout.PC, HudLayout.MOBILE]:
			if not ff.hud.set_layout(layout_id) or not dd.hud.set_layout(layout_id):
				err = "set_layout(%s) falló en %s" % [layout_id, str(view)]
				break
			var anchor: Vector2i = ff.hud.layouts.position_of(layout_id, "icono", view)
			var ff_hotspot_pos := Vector2i(ff.hud.icon.position) + normal_hs
			var dd_hotspot_pos := Vector2i(dd.hud.icon.position) + super_hs
			if ff_hotspot_pos != anchor or dd_hotspot_pos != anchor:
				err = "hotspot distinto en %s/%s: normal=%s doomsday=%s ancla=%s" % [
					str(view), layout_id, str(ff_hotspot_pos), str(dd_hotspot_pos), str(anchor)
				]
				break
			if dd.hud.icon.texture != expected_tex:
				err = "textura 9917 perdida al cambiar a %s/%s" % [str(view), layout_id]
				break
		ff.free()
		dd.free()

	_restore(st)
	return true if err == "" else err


func test_estilo_classic_plus_y_nivel_normal() -> Variant:
	var st := _isolate()
	var err := ""
	var expected := _super_icon_data()
	var expected_tex: Texture2D = expected["texture"]
	var normal_dir := PlayerAnimationData.for_object(LevelHud.ICON_OBJECT).get_direction(0, 0)
	var normal_tex: Texture2D = normal_dir.textures[0]

	# 1. En Final Fall (sin sustitución), icono normal intacto y sin material.
	var ff: Node2D = FINAL_FALL_1.instantiate()
	if not ff.setup(VIEW_16_9, true, DummyInput.new()):
		err = "no se pudo armar Final Fall"
		ff.free()
		_restore(st)
		return err
	if ff.hud.icon.texture != normal_tex or ff.hud.icon.material != null:
		err = "nivel normal alteró icono (tex_ok=%s mat=%s)" % [
			str(ff.hud.icon.texture == normal_tex), str(ff.hud.icon.material)
		]

	# 2. En The Doomsday, Sonic en CLASSIC y PLUS conserva 9917 intacta (emblema azul).
	if err == "":
		var dd: Node2D = DOOMSDAY_SCENE.instantiate()
		if not dd.setup(VIEW_16_9, true, DummyInput.new()):
			err = "no se pudo armar The Doomsday"
		else:
			dd.hud.style = LevelHud.Style.CLASSIC
			if dd.hud.icon.texture != expected_tex:
				err = "CLASSIC con Sonic alteró la textura 9917"
			dd.hud.style = LevelHud.Style.PLUS
			if dd.hud.icon.texture != expected_tex:
				err = "PLUS con Sonic alteró la textura 9917"
			# Con Tails (personaje con emblem_swap), CLASSIC respeta 9917 intacta y
			# PLUS recolorea únicamente el emblema sin tocar la cabeza amarilla.
			dd.hud.character = 1
			dd.hud.style = LevelHud.Style.CLASSIC
			if dd.hud.icon.texture != expected_tex:
				err = "CLASSIC con Tails no dejó la textura 9917 tal cual"
			dd.hud.style = LevelHud.Style.PLUS
			if dd.hud.icon.texture == expected_tex:
				err = "PLUS con Tails no recoloreó el emblema de 9917"
			# Restaurar icono normal con set_icon_override(null).
			dd.hud.character = 0
			dd.hud.set_icon_override(null)
			if dd.hud.icon.texture != normal_tex or dd.hud.icon.material != null:
				err = "set_icon_override(null) no restauró icono normal sin material"
		dd.free()

	ff.free()
	_restore(st)
	return true if err == "" else err
