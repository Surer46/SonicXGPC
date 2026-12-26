extends RefCounted
## A341: la opción TAILS FLIGHT CANCEL de GAME enciende y apaga la cancelación del
## vuelo, con botón o tecla y en los controles táctiles.

const C := preload("res://engine/physics_constants.gd")
const ACT_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const CONFIG := "user://test_a341.cfg"


func test_de_fabrica_encendida_y_se_guarda() -> Variant:
	var s := UserSettings.new()
	if not s.tails_flight_cancel or OptionValues.label(s, "tails_flight_cancel") != "ON":
		return "de fábrica no está encendida"
	OptionValues.change(s, "tails_flight_cancel", 1, true)
	s.save_to(CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(CONFIG)
	var cfg := ConfigFile.new()
	cfg.set_value("game", "tails_flight_cancel", "quizas")
	cfg.save(CONFIG)
	var bad := UserSettings.new()
	bad.load_from(CONFIG)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	if loaded.tails_flight_cancel or not bad.tails_flight_cancel:
		return "guardada apagada: %s; valor inválido: %s" % [
			loaded.tails_flight_cancel, bad.tails_flight_cancel]
	return true


## En el nivel, volando: apagada no cancela ni enseña el botón; al encenderla a
## mitad del vuelo (desde la pausa) vuelve a cancelar.
func test_en_el_nivel() -> Variant:
	var settings := UserSettings.active()
	var saved := settings.tails_flight_cancel
	var launched := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "tails"
	settings.tails_flight_cancel = false
	var sc: Node2D = ACT_2.instantiate()
	var err := ""
	if not sc.setup(Vector2i(426, 240)):
		err = "setup falló"
	else:
		var p: Player = sc.player
		var flight: TailsFlight = (p.character as TailsMoves).flight
		for _i in 5:
			sc.level.tick()
		p.grounded = false
		p.jumping = true
		p.set_roll_radii()
		p.rolling = true
		p.set_pixel_position(p.pixel_x(), p.pixel_y() - 60)
		p.character.air_action(p, InputState.new())
		sc.level.tick()
		if not flight.active:
			err = "no vuela"
		for on: bool in [false, true]:
			settings.tails_flight_cancel = on
			sc.level.tick()
			if sc.touch_controls.is_button_visible("cambio") != on:
				err += "%s: botón táctil mal; " % on
			Input.action_press(&"character_swap")
			sc.level.tick()
			Input.action_release(&"character_swap")
			sc.level.tick()
			if flight.active == on:
				err += "%s: volando %s tras el botón; " % [on, flight.active]
	sc.free()
	settings.tails_flight_cancel = saved
	MenuRoutes.launched_character_id = launched
	return true if err == "" else err
