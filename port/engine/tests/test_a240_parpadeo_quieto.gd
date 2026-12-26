extends RefCounted
## A240: durante el parpadeo solo cambia el aspecto; placas, letras e iconos se
## quedan en el mismo píxel. En Act Select la franja a cuadros no pisa las letras.

const A224 := preload("res://engine/tests/test_a224_parpadeo_tactil.gd")
const A214 := preload("res://engine/tests/test_a214_data_select_tactil.gd")
const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const SOUND_TEST_SCENE := preload("res://menus/sound_test/sound_test_screen.tscn")

const WIDTHS: Array[int] = [320, 426, 520]
const STEP := 1.0 / 60.0
const MAX_TICKS := 60
const CHECKER_COLORS: Array[Color] = [Color8(216, 32, 16), Color8(24, 8, 16)]


static func _accept() -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = true
	return ev


static func _dir(button: JoyButton) -> InputEventJoypadButton:
	var ev := _accept()
	ev.button_index = button
	return ev


static func _tap(screen: Node, pos: Vector2) -> void:
	A224._touch(screen, pos)


## Posición global de cada pieza, texto e imagen que se ve (sin los fondos animados).
static func _snap(node: Node, path := "", out := {}) -> Dictionary:
	for child in node.get_children():
		var item := child as CanvasItem
		if child is MenuBackground or child is TouchRibbon or (item != null and not item.visible):
			continue
		var key := "%s/%s" % [path, child.name]
		if child is TouchPiece or child is UiText or child is Sprite2D:
			var value: Array = [(child as Node2D).get_global_transform().origin]
			if child is UiText:
				value.append((child as UiText).align_offset_x())
			if child is TouchPiece:
				value.append((child as TouchPiece).logical_rect())
				value.append((child as TouchPiece).is_pressed())
			if child is TouchTitle:
				value.append((child as TouchTitle).blits().map(
						func(b: Dictionary) -> Rect2: return b["rect"]))
			out[key] = value
		_snap(child, key, out)
	return out


## Lanza el toque y compara cada destello con el reposo de antes.
static func _still(what: String, view: Node, trigger: Callable) -> String:
	if what.contains("mando") and not view.show_cursor:
		return "%s: sin cursor, no se prueba el mando. " % what
	var rest := _snap(view)
	trigger.call()
	# MainMenuTouchView no publica is_blinking().
	var blink: TouchBlink = view._blink
	if not blink.is_running():
		return "%s: no parpadea. " % what
	var ticks := 0
	while blink.is_running() and ticks < MAX_TICKS:
		var now := _snap(view)
		for key: String in rest:
			if now.get(key) != rest[key]:
				return "%s: tick %d se mueve %s: %s -> %s. " % [
						what, ticks, key, str(rest[key]), str(now.get(key))]
		view.advance(STEP)
		ticks += 1
	return ""


static func _pause(width: int) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.checkpoint_state = func() -> int: return PauseMenu.Checkpoint.READY
	menu.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
	menu.setup(Vector2i(width, 240), UserSettings.active(), true)
	menu.open()
	menu.touch_view().advance(1.0)
	return menu


static func _pad_select(view: PauseTouchView, id: String) -> void:
	for _i in 8:
		if view._selected == id:
			break
		view.handle_pad(_dir(JOY_BUTTON_DPAD_DOWN))
	# El menú apaga el cursor al refrescar sin un mando de verdad.
	view.show_cursor = true


func test_pausa_no_se_mueve() -> Variant:
	var state := A224._isolate()
	var err := ""
	for width in WIDTHS:
		for pad: bool in [false, true]:
			var how := "pausa %d %s" % [width, "mando" if pad else "dedo"]
			for id: String in ["continue", "checkpoint", "restart", "options", "exit"]:
				var menu := _pause(width)
				var view := menu.touch_view()
				if pad:
					_pad_select(view, id)
					if view._selected != id:
						err += "%s: el cursor no llegó a %s (%s). " % [how, id, view._selected]
					err +=_still("%s %s" % [how, id], view,
							func() -> void: view.handle_pad(_accept()))
				else:
					err += _still("%s %s" % [how, id], view,
							func() -> void: _tap(menu, menu.row_hit_rect(id).get_center()))
				menu.free()
			if not pad:
				var menu := _pause(width)
				var view := menu.touch_view()
				err += _still(how + " miniatura", view,
						func() -> void: _tap(menu, view.thumbnail_rect().get_center()))
				menu.free()
			for id: String in ["restart", "exit"]:
				for yes: bool in [false, true]:
					var menu := _pause(width)
					var view := menu.touch_view()
					_tap(menu, menu.row_hit_rect(id).get_center())
					view.advance(1.0)
					var what := "%s %s %s" % [how, id, "YES" if yes else "NO"]
					if pad:
						view.show_cursor = true
						view._confirm_yes = yes
						view._apply()
						err += _still(what, view, func() -> void: view.handle_pad(_accept()))
					else:
						err += _still(what, view,
								func() -> void: _tap(menu, menu.answer_hit_rect(yes).get_center()))
					menu.free()
	A224._restore(state)
	return true if err == "" else err


static func _acts(width: int, names: Array) -> ActSelectScreen:
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	var acts := names.map(func(n: String) -> Dictionary:
		return {"nombre": n, "escena": "res://levels/final_fall/act1.tscn"})
	ActSelectScreen.reset_remembered_selection()
	scr.setup(Vector2i(width, 240), true, UserSettings.active(), [{
		"id": "final_fall", "nombre": "FINAL FALL",
		"miniatura": "res://assets/ui/zonas/final_fall.png", "actos": acts,
	}], false)
	scr.touch_view().advance(1.0)
	return scr


func test_act_select_no_se_mueve() -> Variant:
	var state := A224._isolate()
	var err := ""
	for width in WIDTHS:
		for names: Array in [["START"], ["ACT 1", "ACT 2"]]:
			for pad: bool in [false, true]:
				for i in names.size():
					var scr := _acts(width, names)
					var view := scr.touch_view()
					var what := "actos %d %s %s" % [width, "mando" if pad else "dedo", names[i]]
					if pad:
						view.show_cursor = true
						if i == 1:
							view.handle_pad(_dir(JOY_BUTTON_DPAD_RIGHT))
						err += _still(what, view, func() -> void: view.handle_pad(_accept()))
					else:
						err += _still(what, view,
								func() -> void: _tap(scr, view.act_plate(i).hit_rect().get_center()))
					scr.free()
			var scr := _acts(width, names)
			var view := scr.touch_view()
			err += _still("actos %d medallón" % width, view,
					func() -> void: _tap(scr, view.zone_medal(0).position))
			scr.free()
			scr = _acts(width, names)
			view = scr.touch_view()
			err += _still("actos %d volver" % width, view,
					func() -> void: _tap(scr, view.back_button().position))
			scr.free()
	A224._restore(state)
	return true if err == "" else err


func test_menu_principal_y_sound_test_no_se_mueven() -> Variant:
	var state := A224._isolate()
	var err := ""
	for width in WIDTHS:
		var menu := MainMenuScreen.new()
		menu.auto_step = false
		menu.auto_change_scene = false
		menu.auto_quit = false
		menu.setup(Vector2i(width, 240), true, UserSettings.active())
		var view := menu.touch_view()
		for i in view._options.size():
			if bool(view._options[i]["locked"]):
				continue
			for pad: bool in [false, true]:
				view.show_cursor = pad
				view.set_cursor(i)
				view.advance(1.0)
				var what := "menú %d opción %d %s" % [width, i, "mando" if pad else "dedo"]
				if pad:
					err += _still(what, view, func() -> void: view.handle_pad(_accept()))
				else:
					err += _still(what, view, func() -> void: _tap(menu, view.medal(i).position))
		err += _still("menú %d volver" % width, view,
				func() -> void: _tap(menu, view.back_button().position))
		menu.free()

		var test: SoundTestScreen = SOUND_TEST_SCENE.instantiate()
		test.auto_step = false
		test.auto_change_scene = false
		test.setup(Vector2i(width, 240), true, UserSettings.active(), GameAudio.shared())
		var sound := test.touch_view()
		sound.advance(1.0)
		err += _still("sound test %d volver" % width, sound,
				func() -> void: _tap(test, sound.back_button().position))
		test.free()
	A224._restore(state)
	return true if err == "" else err


func test_data_select_no_se_mueve() -> Variant:
	var state := A224._isolate()
	var err := ""
	for width in WIDTHS:
		var size := Vector2i(width, 240)
		for pad: bool in [false, true]:
			var how := "partidas %d %s" % [width, "mando" if pad else "dedo"]
			# PLAY, medallón, DELETE, NO, YES y volver.
			for piece: String in ["play", "medal", "delete", "no", "yes", "back"]:
				if pad and piece == "back":
					continue
				A214._seed() # YES borra la partida.
				var scr := A214._screen(1, size)
				var view := scr.touch_view()
				view.advance(1.0)
				view.show_cursor = pad
				var target := {
					"play": view.play_plate(), "medal": view.medal(),
					"delete": view.delete_plate(), "back": view.back_button(),
				}
				if piece == "no" or piece == "yes":
					_tap(scr, view.delete_plate().hit_rect().get_center())
					view.advance(1.0)
				if pad:
					# La pantalla apaga el cursor al repintar sin un mando de verdad.
					view.show_cursor = true
					if piece == "no" or piece == "yes":
						view._state["confirm_yes"] = piece == "yes"
						view._apply()
					else:
						view._move_focus({
							"play": DataSelectTouchView.Focus.PLAY,
							"medal": DataSelectTouchView.Focus.MEDAL,
							"delete": DataSelectTouchView.Focus.DELETE,
						}[piece])
					err += _still("%s %s" % [how, piece], view,
							func() -> void: view.handle_pad(_accept()))
				else:
					var at: Vector2
					if piece == "no" or piece == "yes":
						at = view._confirm.hit_rect(piece == "yes").get_center()
					else:
						var hit: TouchPiece = target[piece]
						at = hit.position if piece == "medal" or piece == "back" \
								else hit.hit_rect().get_center()
					err += _still("%s %s" % [how, piece], view, func() -> void: _tap(scr, at))
				scr.free()
	A224._restore(state)
	return true if err == "" else err


## Options recién abierta en la pestaña pedida.
static func _options(width: int, tab: int) -> OptionsScreen:
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(Vector2i(width, 240), true, UserSettings.active(), A224.CONFIG)
	_tap(opt, opt.touch_view().tab_rect(tab).get_center())
	opt.touch_view().advance(1.0)
	return opt


func test_options_no_se_mueve() -> Variant:
	var state := A224._isolate()
	var err := ""
	var buttons := 0
	for width in WIDTHS:
		var probe := _options(width, 0)
		var tabs: int = probe.touch_view()._tab_labels.size()
		probe.free()
		for tab in tabs:
			probe = _options(width, tab)
			var ids: Array = probe.touch_view()._rows.filter(func(r: Dictionary) -> bool:
				return str(r["type"]) == "button").map(func(r: Dictionary) -> String:
				return str(r["id"]))
			probe.free()
			for id: String in ids:
				for pad: bool in [false, true]:
					# La acción puede abrir un editor: pantalla nueva cada vez.
					var opt := _options(width, tab)
					var view := opt.touch_view()
					view.show_cursor = pad
					view.reveal_row(id)
					if pad:
						view.set_cursor(id)
					view.advance(1.0)
					buttons += 1
					var what := "options %d %s %s" % [width, id, "mando" if pad else "dedo"]
					if pad:
						err += _still(what, view, func() -> void: view.handle_pad(_accept()))
					else:
						err += _still(what, view,
								func() -> void: _tap(opt, view.row_rect(id).get_center()))
					opt.free()
		var opt := _options(width, 0)
		var view := opt.touch_view()
		err += _still("options %d volver" % width, view,
				func() -> void: _tap(opt, view.back_button().position))
		opt.free()
	if buttons == 0:
		err += "options: no se probó ningún botón. "
	A224._restore(state)
	return true if err == "" else err


## Píxeles opacos de una pieza en coordenadas de su padre; only filtra por color.
static func _pixels(piece: TouchPiece, only: Array[Color] = []) -> Dictionary:
	var out := {}
	for b: Dictionary in piece.blits():
		var image := (b["tex"] as Texture2D).get_image()
		var src: Rect2 = b["src"]
		var rect: Rect2 = b["rect"]
		for y in int(src.size.y):
			for x in int(src.size.x):
				var color := image.get_pixel(int(src.position.x) + x, int(src.position.y) + y)
				if color.a <= 0.0 or (not only.is_empty() and not only.has(color)):
					continue
				out[Vector2i((piece.position + rect.position).floor()) + Vector2i(x, y)] = true
	return out


func test_la_franja_no_pisa_las_letras() -> Variant:
	var state := A224._isolate()
	var err := ""
	for width in WIDTHS:
		for names: Array in [["START"], ["ACT 1", "ACT 2"]]:
			var scr := _acts(width, names)
			var view := scr.touch_view()
			view.show_cursor = true
			for i in names.size():
				if i == 1:
					view.handle_pad(_dir(JOY_BUTTON_DPAD_RIGHT))
				var plate := view.act_plate(i)
				var title := view.act_title_node(i)
				var at := plate.position
				plate.position = Vector2.ZERO
				var checker := _pixels(plate, CHECKER_COLORS)
				plate.position = at
				if plate.state() != TouchPlate.State.SELECTED or checker.is_empty() \
						or not title.visible:
					err += "%d %s: sin franja o sin letras que medir. " % [width, names[i]]
					continue
				var touched := 0
				for p: Vector2i in _pixels(title):
					for dy in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							if checker.has(p + Vector2i(dx, dy)):
								touched += 1
				if touched > 0:
					err += "%d %s: la franja toca las letras (%d). " % [width, names[i], touched]
			scr.free()
	A224._restore(state)
	return true if err == "" else err
