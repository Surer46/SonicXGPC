extends RefCounted
## A506: estilos de controles táctiles (XG+, Sonic CD y Sonic 1 y 2).

const CONFIG := "user://test_a506_settings.cfg"
const WIDE := Vector2i(426, 240)
const IDS: Array[String] = ["xg", "sonic_cd", "sonic_12"]
const PIECES: Array[String] = ["stick", "jump", "super", "cambio", "pause"]


static func _isolate() -> Dictionary:
	var state := {"config": ScreenMode.config_path}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	TouchAvailability.reset_runtime_state()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _result(err: String) -> Variant:
	return true if err == "" else err


static func _touch(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


## Controles del nivel en preview (todas las piezas) con el estilo dado.
static func _controls(style: String, preview := false) -> TouchControls:
	UserSettings.active().touch_style = style
	var tc := TouchControls.new()
	tc.setup(WIDE, UserSettings.active(), preview)
	return tc


static func _apply(style: String) -> void:
	UserSettings.active().touch_style = style
	UserSettings.notify_subscribers()


static func _stick_sprite(tc: TouchControls, node: String) -> Sprite2D:
	return tc.get_node("TouchRoot/Stick/" + node) as Sprite2D


static func _path(sprite: Sprite2D) -> String:
	return "" if sprite.texture == null else sprite.texture.resource_path


static func _lit(tc: TouchControls) -> Array[String]:
	var out: Array[String] = []
	for node: Node in tc.get_node("TouchRoot/Stick").get_children():
		var sprite := node as Sprite2D
		if sprite.visible and str(sprite.name) != "Base" and str(sprite.name) != "Knob":
			out.append(str(sprite.name))
	return out


func test_cada_estilo_tiene_todas_sus_imagenes() -> Variant:
	var state := _isolate()
	var err := ""
	var bases: Array = TouchLayout.STICK_TEXTURES.values()
	for def in TouchLayout.all_button_defs():
		bases.append_array([def["texture"], def["texture_pressed"]])
		for paths: Array in (def.get("uses", {}) as Dictionary).values():
			bases.append_array(paths)
	for def in TouchLayout.MENU_BUTTON_DEFS:
		bases.append_array([def["texture"], def["texture_pressed"]])
	for id in IDS:
		for base: String in bases:
			var path := TouchStyle.path(id, base)
			if not ResourceLoader.exists(path):
				err += "%s: falta %s; " % [id, path]
		if bool(TouchStyle.data(id)["diagonals"]):
			for vertical: String in ["up", "down"]:
				for horizontal: String in ["left", "right"]:
					var path := TouchStyle.diagonal_path(id, vertical, horizontal)
					if not ResourceLoader.exists(path):
						err += "%s: falta %s; " % [id, path]
		var tc := _controls(id, true)
		var menu := MenuTouchControls.new()
		menu.setup(WIDE, UserSettings.active())
		if not tc.missing_assets.is_empty() or not menu.missing_assets.is_empty():
			err += "%s: faltan %s %s; " % [id, str(tc.missing_assets), str(menu.missing_assets)]
		# En alta definición: Sonic 1 y 2 entero con lo suyo; Sonic CD, nada.
		for node: Node in tc.find_children("*", "Sprite2D", true, false):
			var sprite := node as Sprite2D
			if str(sprite.name) == "Button_pause" or sprite.texture == null:
				continue
			var hd := TouchStyle.hd_piece(id, sprite)
			if id == "sonic_cd" and not hd.is_empty():
				err += "Sonic CD usa alta definición en %s; " % sprite.name
			elif id == "sonic_12":
				var file := "" if hd.is_empty() else (hd["texture"] as Texture2D).resource_path
				if not file.begins_with(TouchLayout.HD_DIR + "estilos/sonic_12/"):
					err += "Sonic 1 y 2 sin su HD en %s: '%s'; " % [sprite.name, file]
		menu.free()
		tc.free()
	_restore(state)
	return _result(err)


func test_xg_usa_las_imagenes_de_antes() -> Variant:
	var state := _isolate()
	var err := ""
	# Ida y vuelta: al volver de otro estilo quedan las de fábrica.
	var tc := _controls("sonic_12", true)
	_apply("xg")
	var want := {"Base": "base", "Knob": "knob", "Arrow_up": "up", "Arrow_down": "down",
			"Arrow_left": "left", "Arrow_right": "right"}
	for node: String in want:
		if _path(_stick_sprite(tc, node)) != TouchLayout.STICK_TEXTURES[want[node]]:
			err += "%s: %s; " % [node, _path(_stick_sprite(tc, node))]
	for def in TouchLayout.all_button_defs():
		var sprite := tc.button_sprite(str(def["id"]))
		if _path(sprite) != str(def["texture"]):
			err += "%s: %s; " % [def["id"], _path(sprite)]
	var pause := tc.button_sprite("pause")
	if pause.offset != Vector2.ZERO or pause.scale != Vector2.ONE:
		err += "pausa movida: %s %s; " % [str(pause.offset), str(pause.scale)]
	tc.free()
	_restore(state)
	return _result(err)


func test_mismos_rectangulos_y_pausa_centrada() -> Variant:
	var state := _isolate()
	var err := ""
	var tc := _controls("xg", true)
	var rects: Array = []
	for piece in PIECES:
		rects.append(tc.piece_rect(piece))
	for id in IDS:
		_apply(id)
		for i in PIECES.size():
			if tc.piece_rect(PIECES[i]) != rects[i]:
				err += "%s: %s en %s, no %s; " % [id, PIECES[i], str(tc.piece_rect(PIECES[i])), str(rects[i])]
		var pause := tc.button_sprite("pause")
		var drawn := Rect2(pause.position + pause.offset * pause.scale, pause.texture.get_size() * pause.scale)
		var want := Rect2(tc.piece_rect("pause"))
		var max_dist := 0.51 if id == "sonic_cd" else 0.25
		if drawn.get_center().distance_to(want.get_center()) > max_dist or drawn.size.x > 16.5:
			err += "%s: pausa dibujada en %s, pieza %s; " % [id, str(drawn), str(want)]
	tc.free()
	_restore(state)
	return _result(err)


func test_diagonales() -> Variant:
	var state := _isolate()
	var err := ""
	for id in IDS:
		var tc := _controls(id)
		var center := Vector2(tc.piece_rect("stick").get_center())
		tc.handle_input(_touch(center + Vector2(20.0, -20.0)))
		var lit := _lit(tc)
		var want: Array[String] = ["Arrow_up", "Arrow_right"]
		if id == "sonic_12":
			want = ["Diagonal_up_right"]
		elif id == "sonic_cd":
			want = []
		if lit != want:
			err += "%s en diagonal: %s; " % [id, str(lit)]
		elif id == "sonic_12" and not _path(_stick_sprite(tc, "Diagonal_up_right")) \
				.ends_with("palanca_diagonal_arriba_derecha.png"):
			err += "diagonal con otra imagen; "
		tc.handle_input(_touch(center, false))
		tc.handle_input(_touch(center + Vector2(25.0, 0.0)))
		var want_right: Array[String] = ["Arrow_right"]
		if id == "sonic_cd":
			want_right = []
		if _lit(tc) != want_right:
			err += "%s a la derecha: %s; " % [id, str(_lit(tc))]
		tc.free()
	_restore(state)
	return _result(err)


func test_pausa_opaca_segun_el_estilo() -> Variant:
	var state := _isolate()
	var err := ""
	UserSettings.active().touch_opacity = 30
	var tc := _controls("xg", true)
	var root := tc.get_node("TouchRoot") as Node2D
	for id in IDS:
		_apply(id)
		var pause := tc.button_sprite("pause")
		var alpha := pause.modulate.a
		var parent := pause.get_parent()
		while parent is CanvasItem:
			alpha *= (parent as CanvasItem).modulate.a
			parent = parent.get_parent()
		var want := 0.3 if id == "xg" else 1.0
		if not is_equal_approx(alpha, want):
			err += "%s: pausa %s, no %s; " % [id, alpha, want]
		if not is_equal_approx(root.modulate.a, 0.3) or tc.button_sprite("jump").get_parent() != root:
			err += "%s: el resto no sigue OPACITY; " % id
	tc.free()
	_restore(state)
	return _result(err)


func test_guardar_cargar_y_reset() -> Variant:
	var state := _isolate()
	var err := ""
	var s := UserSettings.new()
	if s.touch_style != "xg":
		err += "de fábrica %s; " % s.touch_style
	for id in IDS:
		s.touch_style = id
		s.save_to(CONFIG)
		var loaded := UserSettings.new()
		loaded.load_from(CONFIG)
		if loaded.touch_style != id:
			err += "cargó %s, no %s; " % [loaded.touch_style, id]
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	if cfg.get_value("touch", "style", "") != "sonic_12":
		err += "no se guarda como texto en la sección táctil; "
	cfg.set_value("touch", "style", "modern")
	cfg.save(CONFIG)
	var bad := UserSettings.new()
	bad.load_from(CONFIG)
	if bad.touch_style != "xg":
		err += "desconocido -> %s; " % bad.touch_style
	s.reset_touch_and_hud()
	if s.touch_style != "xg":
		err += "RESET TOUCH deja %s; " % s.touch_style
	var seen: Array[String] = []
	for i in 4:
		seen.append(OptionValues.label(s, "control_style"))
		OptionValues.change(s, "control_style", 1, false)
	if seen != (["XG PLUS", "SONIC CD", "SONIC 1 AND 2", "XG PLUS"] as Array[String]):
		err += "ciclo %s; " % str(seen)
	for label: String in seen:
		for ch in label:
			if ch != " " and not UiStyle.has_glyph(ch):
				err += "sin glifo '%s'; " % ch
	_restore(state)
	return _result(err)


func test_cambiar_de_estilo_suelta_la_accion() -> Variant:
	var state := _isolate()
	var err := ""
	var tc := _controls("xg")
	var jump := Vector2(tc.piece_rect("jump").get_center())
	var stick := Vector2(tc.piece_rect("stick").get_center())
	var first := _touch(jump)
	var second := _touch(stick + Vector2(25.0, 0.0))
	second.index = 1
	tc.handle_input(first)
	tc.handle_input(second)
	if not Input.is_action_pressed(&"jump") or not Input.is_action_pressed(&"move_right"):
		err = "los dedos no pulsan"
	_apply("sonic_cd")
	if err == "" and (Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"move_right")
			or tc.is_button_pressed("jump") or not _lit(tc).is_empty()):
		err = "quedó algo pulsado al cambiar de estilo"
	if err == "" and _path(_stick_sprite(tc, "Base")) != TouchLayout.TEXTURE_DIR + "estilos/sonic_cd/palanca_base.png":
		err = "no cambió al instante: " + _path(_stick_sprite(tc, "Base"))
	tc.release_all()
	tc.free()
	_restore(state)
	return _result(err)
