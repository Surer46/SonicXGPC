extends RefCounted
## A162: Final Fall 2, fondo exterior (background == 1).
## Verifica:
## - Alto de caja desde el layout ("height") con mosaico vertical y horizontal.
## - Cobertura completa de la vista durante todo el bucle (960 ticks) en 16:9 y 4:3.
## - Capa azul (hp1.3, imagen 1678): sin píxeles transparentes sueltos, opacidad 0.5
##   y altura igual al periodo del bucle (480) para evitar el salto al reiniciar.
## - Islas y chispas opacas (modulate.a == 1.0).
## - Detección genérica de trama de ajedrez (no por nombre de zona/pieza).
## - Acto 1 y fondo interior (background == 2) conservan posiciones y opacidad.

const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"
const VIEW_WIDE := Vector2i(427, 240)
const VIEW_NARROW := Vector2i(320, 224)
const FULL_LOOP_TICKS := 960


static func _level(screen: Vector2i, cam_x := 0, cam_y := 500) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = screen
	lv._ensure_camera()
	lv.camera.cam_x = cam_x
	lv.camera.cam_y = cam_y
	return lv


static func _drawn_rect(p) -> Rect2:
	return Rect2(p.sprite.position + p.sprite.offset, p.sprite.region_rect.size)


# a) Todas las piezas visibles en background == 1 (salvo ff2. 6, que solo baja
# con el grupo 209 activo) cubren toda la vista durante 960 ticks en 4:3 y 16:9.
func test_cobertura_bucle_completo_dos_anchos() -> Variant:
	var layout: Array = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_2))["parallax"]
	var box_by_name := {}
	for e: Dictionary in layout:
		box_by_name[str(e["object"])] = int(e["height"])

	for screen: Vector2i in [VIEW_WIDE, VIEW_NARROW]:
		var lv := _level(screen, 0, 500)
		lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
		var px: Node2D = PARALLAX_SCRIPT.new()
		px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
		var view := Rect2(lv.camera.cam_x, lv.camera.view_y(), screen.x, screen.y)
		var islands_name := "hp1. 7" if screen == VIEW_WIDE else "hp1.2"
		var error := ""

		for tick in FULL_LOOP_TICKS:
			px.step(lv)
			if error != "":
				break
			for object_name: String in ["hp1.4", "hp1.3", islands_name, "hp1.1", "hp1. 2"]:
				var p = px.piece(object_name)
				if p == null or not p.sprite.visible:
					error = "%s tick %d: %s no visible" % [str(screen), tick, object_name]
					break
				var r := _drawn_rect(p)
				if r.position.x > view.position.x or r.end.x < view.end.x \
						or r.position.y > view.position.y or r.end.y < view.end.y:
					error = "%s tick %d: %s rect %s no cubre vista %s" % [
						str(screen), tick, object_name, str(r), str(view)
					]
					break
				if object_name == islands_name and int(r.size.y) != int(box_by_name[object_name]):
					error = "%s: %s alto %d != caja layout %d" % [
						str(screen), object_name, int(r.size.y), int(box_by_name[object_name])
					]
					break

		px.free()
		lv.free()
		if error != "":
			return error
	return true


# b) hp1.3 (imagen 1678) queda sin píxeles transparentes, opacidad 0.5 y alto
# 480 (periodo del bucle); islas y chispas quedan opacas (modulate.a == 1.0).
func test_capa_azul_sin_trama_y_resto_opaco() -> Variant:
	var lv := _level(VIEW_WIDE, 0, 500)
	lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	px.step(lv)

	var blue = px.piece("hp1.3")
	var blue_alpha: float = blue.sprite.modulate.a
	var blue_tex: Texture2D = blue.sprite.texture
	var blue_img: Image = blue_tex.get_image()
	var blue_h := blue_img.get_height()
	var data := blue_img.get_data()
	var transparent := 0
	var i := 3
	while i < data.size():
		if data[i] < 255:
			transparent += 1
		i += 4

	var opaque_err := ""
	for object_name: String in ["hp1.4", "hp1. 7", "hp1.2", "hp1.1", "hp1. 2"]:
		var p = px.piece(object_name)
		if p.sprite.modulate.a != 1.0:
			opaque_err = "%s modulate.a = %f (esperado 1.0)" % [object_name, p.sprite.modulate.a]
			break

	# Segunda carga reutiliza la misma textura en caché.
	var px2: Node2D = PARALLAX_SCRIPT.new()
	px2.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	var same_tex: bool = px2.piece("hp1.3").sprite.texture == blue_tex
	px2.free()
	px.free()
	lv.free()

	if blue_alpha != 0.5:
		return "hp1.3 modulate.a = %f (esperado 0.5)" % blue_alpha
	if transparent != 0:
		return "hp1.3 conserva %d píxeles con alfa < 255" % transparent
	if blue_h != int(C.PARALLAX_FF2_HP1_3_LIMIT):
		return "hp1.3 altura textura %d != bucle %d" % [blue_h, int(C.PARALLAX_FF2_HP1_3_LIMIT)]
	if opaque_err != "":
		return opaque_err
	if not same_tex:
		return "segunda carga no reutilizó la textura sin trama"
	return true


# c) El detector de trama es genérico (por patrón de píxeles, no por nombre).
func test_deteccion_generica_de_trama() -> Variant:
	var checker := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var solid := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var half := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	solid.fill(Color(0.2, 0.4, 0.9, 1.0))
	half.fill(Color(0.2, 0.4, 0.9, 0.5))
	for y in 64:
		for x in 64:
			if (x + y) % 2 == 0:
				checker.set_pixel(x, y, Color(0.2, 0.4, 0.9, 1.0))
	var got := [
		PARALLAX_SCRIPT._is_checkerboard_dither(checker),
		PARALLAX_SCRIPT._is_checkerboard_dither(solid),
		PARALLAX_SCRIPT._is_checkerboard_dither(half),
	]
	if got != [true, false, false]:
		return "detección de trama: %s esperado [true, false, false]" % str(got)
	return true


# d) Acto 1 y fondo interior (background == 2) conservan opacidad y posiciones.
func test_acto1_y_fondo_interior_sin_cambios() -> Variant:
	var lv1 := _level(VIEW_WIDE, 947, 500)
	var px1: Node2D = PARALLAX_SCRIPT.new()
	px1.build(LAYOUT_1, C.FRAME_FINAL_FALL_1)
	px1.step(lv1)
	var hp14_pos: Vector2 = px1.piece("hp1.4").sprite.position
	var act1_err := ""
	for p in px1.pieces:
		if p.sprite.modulate.a != 1.0 or p.sprite.offset != Vector2.ZERO:
			act1_err = "acto 1 %s: modulate.a=%f offset=%s" % [p.object, p.sprite.modulate.a, str(p.sprite.offset)]
			break
	px1.free()
	lv1.free()
	if act1_err != "":
		return act1_err
	if hp14_pos != Vector2(899, 500):
		return "acto 1 hp1.4 posición %s != (899, 500)" % str(hp14_pos)

	var lv2 := _level(VIEW_WIDE, 947, 500)
	lv2.triggers.background_state = H.FF_RULES.BG_STATE_FF2_INSIDE
	var px2: Node2D = PARALLAX_SCRIPT.new()
	px2.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	px2.step(lv2)
	var inside_err := ""
	for object_name: String in ["hp1. 3", "hp1. 4", "hp1. 5", "hp1. 6"]:
		var p = px2.piece(object_name)
		if not p.sprite.visible or p.sprite.modulate.a != 1.0 or p.sprite.offset != Vector2.ZERO:
			inside_err = "acto 2 interior %s: visible=%s modulate.a=%f offset=%s" % [
				object_name, str(p.sprite.visible), p.sprite.modulate.a, str(p.sprite.offset)
			]
			break
	px2.free()
	lv2.free()
	return true if inside_err == "" else inside_err
