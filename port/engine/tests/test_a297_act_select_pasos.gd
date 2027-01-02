extends RefCounted
## Pruebas de A297: el Act Select clásico elige primero el personaje y luego el
## acto, solo con las direcciones.

const A97 := preload("res://engine/tests/test_a97_act_select_completo.gd")
const A176 := preload("res://engine/tests/test_a176_sonido_menus.gd")

const SECTION := ActSelectScreen.PickStep.SECTION
const CHARACTER := ActSelectScreen.PickStep.CHARACTER
const ACT := ActSelectScreen.PickStep.ACT


static func _isolate() -> Dictionary:
	var state := A97._isolate()
	GameProgress.force_debug_build = true
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary) -> void:
	GameAudio.shared().stop_all()
	A97._restore(state)


## TAILS y KNUCKLES bloqueados (en el catálogo real ya están los tres, A312).
static func _locked() -> Array:
	var out := _all_ready()
	out[1]["listo"] = false
	out[2]["listo"] = false
	return out


## Publicación con todos los actos alcanzados.
static func _publication() -> void:
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 99


static func _all_ready() -> Array:
	var out: Array = []
	for id: String in ["sonic", "tails", "knuckles"]:
		out.append({
			"id": id, "nombre": id.to_upper(),
			"retrato": "res://assets/ui/personajes/%s.png" % id, "listo": true,
		})
	return out


## Pantalla abierta, con los efectos de abrir ya vaciados. characters = null: el
## catálogo real.
static func _open(characters: Variant, size := A97.VIEW_16_9, mobile := false) -> ActSelectScreen:
	var scr := A97._make_act_select(size, mobile, null, null, true, characters)
	GameAudio.shared().stop_effects(true)
	return scr


## Manda el evento y exige el paso en que queda y el sonido ("" = ninguno).
static func _send(scr: ActSelectScreen, ev: InputEvent, what: String, step: int, sound: String) -> String:
	scr.handle_input(ev)
	var err := A176._heard(what, sound)
	if scr.pick_step != step:
		err += "%s: paso %d, se esperaba %d; " % [what, scr.pick_step, step]
	return err


## Qué lado manda, según lo que se ve.
static func _look(scr: ActSelectScreen, what: String) -> String:
	var view := scr.classic_view()
	var picking := scr.pick_step == CHARACTER
	var err := ""
	if view.arrows_visible() == picking or view.underline_rect().visible == picking:
		err += "%s: flechas=%s subrayado=%s; " % [what, view.arrows_visible(), view.underline_rect().visible]
	var zone_dimmed := view.frame_sprite().modulate.r < 1.0 and view.thumb_sprite().modulate.r < 1.0
	if zone_dimmed != picking:
		err += "%s: zona atenuada=%s; " % [what, zone_dimmed]
	var golden := not picking and scr.is_selected_act_playable()
	if view.act_nodes()[scr.selected_act_index].selected != golden:
		err += "%s: acto en dorado, se esperaba %s; " % [what, golden]
	var gold := UiStyle.gradient_selected()[0]
	for i in view.char_slot_count():
		var marked := i == scr.selected_character_index
		if view.char_slot_border_color(i).is_equal_approx(gold) != marked:
			err += "%s: borde dorado mal en la casilla %d; " % [what, i]
		if (view.char_slot_sprite(i).modulate.r < 0.5) == picking and bool(scr.characters()[i]["listo"]):
			err += "%s: casilla %d atenuada al revés; " % [what, i]
	if (view.char_name_node().modulate.r < 1.0) == picking:
		err += "%s: nombre atenuado al revés; " % what
	return err


func test_recorrido_con_teclado() -> Variant:
	var st := _isolate()
	var scr := _open(_all_ready())
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	var err := "" if scr.pick_step == CHARACTER else "no entra eligiendo personaje; "
	err += _look(scr, "al entrar")
	var key := func(code: Key) -> InputEventKey: return A97._key(code)

	err += _send(scr, key.call(KEY_LEFT), "izquierda", CHARACTER, "")
	err += _send(scr, key.call(KEY_Q), "Q", CHARACTER, "")
	err += _send(scr, key.call(KEY_E), "E", CHARACTER, "")
	if scr.selected_character_id() != "sonic" or scr.selected_zone_index != 0:
		err += "izquierda, Q o E cambiaron algo; "
	err += _send(scr, key.call(KEY_DOWN), "a Tails", CHARACTER, "blip")
	err += _send(scr, key.call(KEY_DOWN), "a Knuckles", CHARACTER, "blip")
	err += _send(scr, key.call(KEY_DOWN), "vuelta a Sonic", CHARACTER, "blip")
	err += _send(scr, key.call(KEY_UP), "a Knuckles hacia arriba", CHARACTER, "blip")
	if scr.selected_character_id() != "knuckles" or scr.selected_zone_index != 0 \
			or not scr.classic_view().char_name_node().selected:
		err += "arriba y abajo no recorren la columna; "
	err += _look(scr, "señalando Knuckles")

	err += _send(scr, key.call(KEY_RIGHT), "derecha confirma", ACT, "ding_fix")
	err += _look(scr, "paso acto")
	err += _send(scr, key.call(KEY_DOWN), "zona", ACT, "blip")
	err += _send(scr, key.call(KEY_RIGHT), "acto", ACT, "blip")
	err += _send(scr, key.call(KEY_E), "E en el paso acto", ACT, "")
	if scr.selected_character_id() != "knuckles" or scr.selected_zone_index != 1:
		err += "el paso acto no mueve zonas o cambia de personaje; "

	err += _send(scr, key.call(KEY_ESCAPE), "atrás al personaje", CHARACTER, "ding_fix")
	err += _look(scr, "de vuelta")
	if not requested.is_empty():
		err += "atrás en el paso acto salió al menú; "
	err += _send(scr, key.call(KEY_ENTER), "aceptar confirma", ACT, "ding_fix")
	err += _send(scr, key.call(KEY_ESCAPE), "atrás otra vez", CHARACTER, "ding_fix")
	err += _send(scr, key.call(KEY_ESCAPE), "atrás a la sección", SECTION, "ding_fix")
	err += _send(scr, key.call(KEY_ESCAPE), "atrás al menú", SECTION, "ding_fix")
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		err += "atrás en el paso personaje no volvió al menú: %s; " % str(requested)
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_recorrido_con_mando() -> Variant:
	var st := _isolate()
	var scr := _open(_all_ready())
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	var pad := func(button: JoyButton) -> InputEventJoypadButton: return A97._joy(button)

	var err := _send(scr, pad.call(JOY_BUTTON_RIGHT_SHOULDER), "R", CHARACTER, "")
	err += _send(scr, pad.call(JOY_BUTTON_LEFT_SHOULDER), "L", CHARACTER, "")
	err += _send(scr, pad.call(JOY_BUTTON_DPAD_LEFT), "izquierda", CHARACTER, "")
	err += _send(scr, pad.call(JOY_BUTTON_DPAD_DOWN), "abajo", CHARACTER, "blip")
	err += _send(scr, pad.call(JOY_BUTTON_A), "A confirma", ACT, "ding_fix")
	err += _send(scr, pad.call(JOY_BUTTON_DPAD_DOWN), "zona", ACT, "blip")
	err += _send(scr, pad.call(JOY_BUTTON_B), "B al personaje", CHARACTER, "ding_fix")
	err += _send(scr, pad.call(JOY_BUTTON_DPAD_RIGHT), "derecha confirma", ACT, "ding_fix")
	if scr.selected_character_id() != "tails" or not requested.is_empty():
		err += "mando: personaje %s, pedidas %s; " % [scr.selected_character_id(), str(requested)]
	err += _send(scr, pad.call(JOY_BUTTON_B), "B al personaje", CHARACTER, "ding_fix")
	err += _send(scr, pad.call(JOY_BUTTON_B), "B a la sección", SECTION, "ding_fix")
	err += _send(scr, pad.call(JOY_BUTTON_B), "B al menú", SECTION, "ding_fix")
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		err += "B no volvió al menú: %s; " % str(requested)
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_bloqueado_suena_a_rechazo_y_no_pasa() -> Variant:
	var st := _isolate()
	_publication()
	var scr := _open(_locked())
	var view := scr.classic_view()
	var err := _send(scr, A97._key(KEY_DOWN), "a Tails", CHARACTER, "blip")
	for code: Key in [KEY_ENTER, KEY_RIGHT]:
		var used := scr.handle_input(A97._key(code))
		err += A176._heard("aceptar un LOCKED", "blip")
		if used or scr.pick_step != CHARACTER or scr.phase != ActSelectScreen.Phase.SELECT:
			err += "un LOCKED dejó pasar; "
	if not view.char_slot_border_color(1).is_equal_approx(UiStyle.COLOR_LOCKED) \
			or view.char_slot_border_color(2).is_equal_approx(UiStyle.COLOR_LOCKED) \
			or view.char_slot_border_color(0).is_equal_approx(UiStyle.gradient_selected()[0]):
		err += "el LOCKED señalado no se distingue; "
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_volver_de_un_nivel_entra_en_el_paso_acto() -> Variant:
	var st := _isolate()
	var scr := _open(_all_ready())
	scr.handle_input(A97._key(KEY_DOWN)) # Tails
	scr.handle_input(A97._key(KEY_ENTER))
	scr.handle_input(A97._key(KEY_DOWN)) # Final Fall
	scr.handle_input(A97._key(KEY_RIGHT)) # Act 2
	var chosen_scene := scr.selected_act_scene()
	scr.handle_input(A97._key(KEY_ENTER))
	scr.handle_input(A97._key(KEY_ENTER)) # HYPER
	for _i in ActSelectScreen.FADE_OUT_TICKS:
		scr.step()
	scr.free()

	var back := _open(_all_ready())
	var err := ""
	if back.pick_step != ACT or back.selected_character_id() != "tails" \
			or back.selected_act_scene() != chosen_scene:
		err += "al volver: paso %d, %s, %s; " % [
			back.pick_step, back.selected_character_id(), back.selected_act_scene()]
	err += _look(back, "al volver")
	back.free()
	# Sin lanzar nada, la vez siguiente vuelve a empezar por el personaje.
	var again := _open(_all_ready())
	if again.pick_step != CHARACTER:
		err += "la vez siguiente no empieza por el personaje; "
	again.free()
	_restore(st)
	return true if err == "" else err


func test_raton() -> Variant:
	var st := _isolate()
	var scr := _open(_all_ready())
	var view := scr.classic_view()
	var click := func(rect: Rect2) -> InputEventMouseButton: return A97._click(rect.get_center())

	var err := _send(scr, click.call(view.char_slot_rect(1)), "pulsar Tails", ACT, "ding_fix")
	if scr.chosen_character_id() != "tails":
		err += "pulsar no eligió a Tails; "
	err += _send(scr, click.call(view.arrow_right_hit_rect()), "flecha", ACT, "blip")
	err += _send(scr, A97._key(KEY_ESCAPE), "atrás", CHARACTER, "ding_fix")
	err += _send(scr, click.call(view.act_hit_rect(0)), "acto desde el personaje", ACT, "blip")
	err += _send(scr, A97._key(KEY_ESCAPE), "atrás", CHARACTER, "ding_fix")
	err += _send(scr, click.call(view.char_slot_rect(1)), "pulsar el ya señalado", ACT, "ding_fix")
	scr.free()

	_publication()
	var locked := _open(_locked())
	view = locked.classic_view()
	err += _send(locked, click.call(view.char_slot_rect(1)), "pulsar LOCKED", CHARACTER, "blip")
	# El acto devuelve la selección al personaje elegido.
	err += _send(locked, click.call(view.act_hit_rect(0)), "acto señalando LOCKED", ACT, "blip")
	if locked.selected_character_id() != "sonic":
		err += "el paso acto quedó con %s; " % locked.selected_character_id()
	err += _send(locked, click.call(view.char_slot_rect(1)), "LOCKED desde el acto", CHARACTER, "blip")
	locked.free()
	_restore(st)
	return true if err == "" else err


func test_atras_tactil_va_directo_al_menu() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var scr := _open(_all_ready(), A97.VIEW_16_9, true)
	scr.pick_step = ACT
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	scr.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	scr.free()
	_restore(st)
	return true if requested == [MenuRoutes.MAIN_MENU_SCENE] \
			else "táctil: atrás no volvió al menú: %s" % str(requested)


func test_paso_acto_sin_solapes_y_con_sus_ayudas() -> Variant:
	var st := _isolate()
	var err := ""
	for size: Vector2i in A97.ALL_VIEWS:
		var scr := _open(_all_ready(), size)
		for step: String in ["personaje", "acto"]:
			var tag := "%s %s" % [step, str(size)]
			err += A97._check_rects(scr.all_visible_rects(), Rect2(Vector2.ZERO, Vector2(size)), tag)
			if not scr.classic_view().input_hints().visible:
				err += "%s: sin ayudas; " % tag
			scr.handle_input(A97._key(KEY_ENTER))
		scr.free()
	_restore(st)
	return true if err == "" else err
