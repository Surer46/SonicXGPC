extends RefCounted
## A520: SUPER CANCEL, salir de la forma Super con el mismo botón en un salto.

const C = preload("res://engine/physics_constants.gd")
const S = preload("res://engine/tests/test_a467_super_fisica.gd")
const ACT_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const CONFIG := "user://test_a520.cfg"
const SUPER := &"super_transform"


func test_cancela_en_salto_y_conserva_anillos_y_velocidad() -> Variant:
	for who: int in S.WHO:
		var p := S._transformed(who)
		var seen: Array[String] = []
		p.super_form.reverted.connect(func() -> void: seen.append("revert"))
		p.xsp = 0x200
		p.ysp = 0x100
		S._press_super(p)
		if p.super_form.active or seen != ["revert"]:
			return S._done(p, "personaje %d: no salió de la forma Super" % who)
		if p.rings != 50 or p.xsp != 0x200 or p.ysp != 0x100 + C.GRAVITY:
			return S._done(p, "personaje %d: anillos %d, xsp %d, ysp %d" % [who, p.rings, p.xsp, p.ysp])
		# Con anillos puede volver a transformarse, sin límite.
		for i in 3:
			S._in_jump(p)
			S._press_super(p)
			if not p.super_form.active:
				return S._done(p, "personaje %d: no volvió a transformarse (%d)" % [who, i])
			while p.super_form.transform_ticks > 0:
				p.step()
			S._press_super(p)
			if p.super_form.active:
				return S._done(p, "personaje %d: no volvió a cancelar (%d)" % [who, i])
		p.free()
	return true


func test_no_cancela_en_el_suelo_ni_transformandose() -> Variant:
	for who: int in S.WHO:
		var p := S._player(who)
		S._in_jump(p)
		S._press_super(p)
		# Hasta el último tick de la espera.
		while p.super_form.transform_ticks > 0:
			S._press_super(p)
			if not p.super_form.active:
				return S._done(p, "personaje %d: canceló transformándose" % who)
		S._on_floor(p)
		S._press_super(p)
		if not p.super_form.active:
			return S._done(p, "personaje %d: canceló en el suelo" % who)
		# En el aire sin salto (caída desde un borde).
		S._in_jump(p)
		p.jumping = false
		S._press_super(p)
		if not p.super_form.active:
			return S._done(p, "personaje %d: canceló sin salto" % who)
		p.free()
	return true


func test_mantener_pulsado_no_encadena() -> Variant:
	for who: int in S.WHO:
		var p := S._player(who)
		p.input_source = HumanInput.new()
		S._in_jump(p)
		Input.action_press(SUPER)
		for _i in 40:
			p.step()
		var held_on := p.super_form.active and p.super_form.transform_ticks == 0
		Input.action_release(SUPER)
		p.step()
		Input.action_press(SUPER)
		for _i in 10:
			p.step()
		var held_off := not p.super_form.active and p.jumping
		Input.action_release(SUPER)
		if not held_on or not held_off:
			return S._done(p, "personaje %d: transformado %s, cancelado %s" % [who, held_on, held_off])
		p.free()
	return true


func test_opcion_de_fabrica_apagada_se_guarda_y_se_restablece() -> Variant:
	var s := UserSettings.new()
	if s.super_cancel or OptionValues.label(s, "super_cancel") != "OFF":
		return "de fábrica no está apagada"
	OptionValues.change(s, "super_cancel", 1, true)
	if not s.super_cancel or OptionValues.label(s, "super_cancel") != "ON":
		return "no se enciende"
	s.save_to(CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(CONFIG)
	var cfg := ConfigFile.new()
	cfg.set_value("game", "super_cancel", "quizas")
	cfg.save(CONFIG)
	var bad := UserSettings.new()
	bad.load_from(CONFIG)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	s.reset_to_defaults()
	if not loaded.super_cancel or bad.super_cancel or s.super_cancel:
		return "guardada: %s; inválida: %s; restablecida: %s" % [
			loaded.super_cancel, bad.super_cancel, s.super_cancel]
	return true


## En el nivel, ya en forma Super: apagada, el botón táctil no se ve y la
## pulsación no llega; encendida, se ve y cancela.
func test_en_el_nivel() -> Variant:
	var settings := UserSettings.active()
	var saved := settings.super_cancel
	var launched := MenuRoutes.launched_character_id
	var err := ""
	for who: String in ["sonic", "tails", "knuckles"]:
		MenuRoutes.launched_character_id = who
		settings.super_cancel = false
		var sc: Node2D = ACT_2.instantiate()
		if not sc.setup(Vector2i(426, 240)):
			err = "setup falló"
		else:
			var p: Player = sc.player
			for _i in 5:
				sc.level.tick()
			p.grounded = false
			p.jumping = true
			p.set_roll_radii()
			p.rolling = true
			p.set_pixel_position(p.pixel_x(), p.pixel_y() - 60)
			p.rings = 50
			p.super_form.active = true
			for on: bool in [false, true]:
				settings.super_cancel = on
				sc.level.tick()
				sc.touch_controls._physics_process(0.0)
				if sc.touch_controls.is_button_visible("super") != on:
					err += "%s %s: botón táctil mal; " % [who, on]
				Input.action_press(SUPER)
				sc.level.tick()
				var arrived := p.last_input.super_pressed
				Input.action_release(SUPER)
				sc.level.tick()
				if arrived != on or p.super_form.active == on:
					err += "%s %s: llegó %s, Super %s; " % [who, on, arrived, p.super_form.active]
		sc.free()
	settings.super_cancel = saved
	MenuRoutes.launched_character_id = launched
	return true if err == "" else err


func test_boton_tactil_oculto_transformandose() -> Variant:
	var settings := UserSettings.active()
	var saved := settings.super_cancel
	settings.super_cancel = true
	var p := S._player(C.CHARACTER_SONIC)
	S._in_jump(p)
	S._press_super(p)
	var during := TouchControls.can_use_super(p)
	while p.super_form.transform_ticks > 0:
		p.step()
	p.rings = 1
	var after := TouchControls.can_use_super(p)
	settings.super_cancel = saved
	return S._done(p, "" if not during and after else "transformándose %s, después %s" % [during, after])
