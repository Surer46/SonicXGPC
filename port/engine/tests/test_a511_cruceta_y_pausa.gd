extends RefCounted
## A511: cruceta de Sonic CD compuesta sin superponer piezas, pausa de tamaño
## fijo en Sonic CD y Sonic 1 y 2, pausa redonda y botones nuevos de Sonic CD.

const CONFIG := "user://test_a511_settings.cfg"
const WIDE := Vector2i(426, 240)
const CD_DIR := "res://assets/ui/tactil/estilos/sonic_cd/"
const DIRS := {
	"up": Vector2(0.0, -25.0),
	"down": Vector2(0.0, 25.0),
	"left": Vector2(-25.0, 0.0),
	"right": Vector2(25.0, 0.0),
}
const DIAGS := [
	["up", "left", Vector2(-20.0, -20.0)],
	["up", "right", Vector2(20.0, -20.0)],
	["down", "left", Vector2(-20.0, 20.0)],
	["down", "right", Vector2(20.0, 20.0)],
]
const BUTTON_PAIRS := [
	["salto.png", "salto_pulsado.png"],
	["super.png", "super_pulsado.png"],
	["cambio.png", "cambio_pulsado.png"],
	["cambio_bola_tails.png", "cambio_bola_tails_pulsado.png"],
	["vacio.png", "vacio_pulsado.png"],
]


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


static func _controls(style: String, preview := false) -> TouchControls:
	UserSettings.active().touch_style = style
	var tc := TouchControls.new()
	tc.setup(WIDE, UserSettings.active(), preview)
	return tc


static func _stick_sprite(tc: TouchControls, node: String) -> Sprite2D:
	return tc.get_node("TouchRoot/Stick/" + node) as Sprite2D


static func _overlays_visible(tc: TouchControls) -> Array[String]:
	var out: Array[String] = []
	for node: Node in tc.get_node("TouchRoot/Stick").get_children():
		var sprite := node as Sprite2D
		if sprite.visible and str(sprite.name) != "Base" and str(sprite.name) != "Knob":
			out.append(str(sprite.name))
	return out


static func _rgba(tex: Texture2D) -> Image:
	var img := tex.get_image().duplicate()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _arrow_img(dir_name: String) -> Image:
	var path := TouchStyle.path("sonic_cd", TouchLayout.STICK_TEXTURES[dir_name])
	return _rgba(load(path) as Texture2D)


func test_cruceta_cd_sin_superposicion_y_fuera_del_brazo_identica() -> Variant:
	var state := _isolate()
	var err := ""
	UserSettings.active().touch_opacity = 50
	var tc := _controls("sonic_cd")
	var base := _stick_sprite(tc, "Base")
	var base_img := _rgba(base.texture)
	if base_img.get_size() != Vector2i(64, 64):
		err += "base mide %s, no 64x64; " % str(base_img.get_size())
	for pt: Vector2i in [Vector2i(8, 52), Vector2i(55, 52)]:
		var c := base_img.get_pixelv(pt)
		if c.r != 0.0 or c.g != 0.0 or c.b != 0.0 or c.a <= 0.0:
			err += "píxel %s en base es %s, no negro; " % [str(pt), str(c)]
	var center := Vector2(tc.piece_rect("stick").get_center())
	for dir_name: String in DIRS.keys():
		var arrow := _arrow_img(dir_name)
		tc.handle_input(_touch(center + (DIRS[dir_name] as Vector2)))
		var overlays := _overlays_visible(tc)
		if not overlays.is_empty():
			err += "%s muestra piezas superpuestas: %s; " % [dir_name, str(overlays)]
		var lit_img := _rgba(base.texture)
		var changed := 0
		for y in 64:
			for x in 64:
				var a := arrow.get_pixel(x, y)
				var b := base_img.get_pixel(x, y)
				var l := lit_img.get_pixel(x, y)
				if a.a == 0.0:
					if l != b:
						err += "%s cambió píxel (%d,%d) fuera del brazo; " % [dir_name, x, y]
						break
				elif l != b:
					changed += 1
			if err.contains("fuera del brazo"):
				break
		if changed == 0:
			err += "%s no encendió ningún píxel; " % dir_name
		tc.handle_input(_touch(center, false))
	tc.free()
	_restore(state)
	return _result(err)


func test_cruceta_cd_diagonales_encienden_dos_brazos() -> Variant:
	var state := _isolate()
	var err := ""
	UserSettings.active().touch_opacity = 50
	var tc := _controls("sonic_cd")
	var base := _stick_sprite(tc, "Base")
	var base_img := _rgba(base.texture)
	var center := Vector2(tc.piece_rect("stick").get_center())
	for entry: Array in DIAGS:
		var v_name := str(entry[0])
		var h_name := str(entry[1])
		var delta := entry[2] as Vector2
		var v_img := _arrow_img(v_name)
		var h_img := _arrow_img(h_name)
		tc.handle_input(_touch(center + delta))
		if not _overlays_visible(tc).is_empty():
			err += "%s_%s superpone piezas; " % [v_name, h_name]
		var lit_img := _rgba(base.texture)
		var v_lit := 0
		var h_lit := 0
		var outside_diff := false
		for y in 64:
			for x in 64:
				var va := v_img.get_pixel(x, y).a > 0.0
				var ha := h_img.get_pixel(x, y).a > 0.0
				var same := lit_img.get_pixel(x, y) == base_img.get_pixel(x, y)
				if not va and not ha and not same:
					outside_diff = true
				if va and not same:
					v_lit += 1
				if ha and not same:
					h_lit += 1
		if outside_diff:
			err += "%s_%s cambió píxeles fuera de ambos brazos; " % [v_name, h_name]
		if v_lit == 0 or h_lit == 0:
			err += "%s_%s no encendió dos brazos (%d,%d); " % [v_name, h_name, v_lit, h_lit]
		tc.handle_input(_touch(center, false))
	tc.free()
	_restore(state)
	return _result(err)


func test_pausa_fija_en_cd_y_12_y_crece_en_xg() -> Variant:
	var state := _isolate()
	var err := ""
	for id: String in ["sonic_cd", "sonic_12", "xg"]:
		UserSettings.active().touch_button_size = 100
		var tc := _controls(id, true)
		var rect_100 := tc.piece_rect("pause")
		var scale_100 := tc.button_sprite("pause").scale
		UserSettings.active().touch_button_size = 150
		UserSettings.notify_subscribers()
		var rect_150 := tc.piece_rect("pause")
		var scale_150 := tc.button_sprite("pause").scale
		if id == "xg":
			if rect_150.size.x <= rect_100.size.x or scale_150.x <= scale_100.x:
				err += "xg no creció con BUTTON SIZE 150: %s -> %s; " % [str(rect_100), str(rect_150)]
		else:
			if rect_150 != rect_100 or not scale_150.is_equal_approx(scale_100):
				err += "%s cambió la pausa con BUTTON SIZE 150: %s/%s -> %s/%s; " % [
					id, str(rect_100), str(scale_100), str(rect_150), str(scale_150)
				]
		tc.free()
	_restore(state)
	return _result(err)


func test_pausa_cd_redonda_16x16_esquinas_transparentes() -> Variant:
	var state := _isolate()
	var err := ""
	var tc := _controls("sonic_cd", true)
	var pause := tc.button_sprite("pause")
	if pause.texture == null or pause.texture.resource_path != CD_DIR + "pausa.png":
		err += "pausa de sonic_cd no carga su imagen; "
	else:
		var img := _rgba(pause.texture)
		if img.get_size() != Vector2i(16, 16):
			err += "pausa de sonic_cd mide %s, no 16x16; " % str(img.get_size())
		else:
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(15, 0), Vector2i(0, 15), Vector2i(15, 15)
			]:
				if img.get_pixelv(corner).a != 0.0:
					err += "esquina %s no es transparente; " % str(corner)
	tc.free()
	_restore(state)
	return _result(err)


func test_botones_cd_propios_y_misma_silueta() -> Variant:
	var state := _isolate()
	var err := ""
	var tc := _controls("sonic_cd", true)
	for def in TouchLayout.all_button_defs():
		var id := str(def["id"])
		if id == "pause":
			continue
		var sprite := tc.button_sprite(id)
		if sprite.texture == null or not sprite.texture.resource_path.begins_with(CD_DIR):
			err += "botón %s no usa carpeta sonic_cd: %s; " % [
				id, "" if sprite.texture == null else sprite.texture.resource_path
			]
	for pair: Array in BUTTON_PAIRS:
		var normal_path := CD_DIR + str(pair[0])
		var pressed_path := CD_DIR + str(pair[1])
		if not ResourceLoader.exists(normal_path) or not ResourceLoader.exists(pressed_path):
			err += "falta %s o %s; " % [normal_path, pressed_path]
			continue
		var normal_img := _rgba(load(normal_path) as Texture2D)
		var pressed_img := _rgba(load(pressed_path) as Texture2D)
		if normal_img.get_size() != pressed_img.get_size():
			err += "%s y %s tienen distinto tamaño; " % [str(pair[0]), str(pair[1])]
			continue
		for y in normal_img.get_height():
			for x in normal_img.get_width():
				if normal_img.get_pixel(x, y).a != pressed_img.get_pixel(x, y).a:
					err += "%s y %s difieren en alfa en (%d,%d); " % [str(pair[0]), str(pair[1]), x, y]
					break
			if err.contains(str(pair[0]) + " y " + str(pair[1]) + " difieren"):
				break
	tc.free()
	_restore(state)
	return _result(err)
