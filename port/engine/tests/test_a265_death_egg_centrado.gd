extends RefCounted
## A265: el Death Egg que cae en Final Fall 2 ("ff2. 6") se dibuja entero, una
## sola vez y centrado en la vista real, con la Y de siempre (#1899).

const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const PROFILE := preload("res://levels/final_fall/common/final_fall_parallax.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"
const IMG_FF2_6 := 8693
const VIEW_HEIGHT := 240
const VIEWS := [320, 384, 427, 520, 576]
## Columna del centro de la bola en la textura y columnas añadidas a la izquierda.
const BALL_CENTER_X := 265
const ADDED_COLUMNS := 107
const CAMERA_XS := [0, 947, 1111, 1500]
const CAM_Y := 500
const FALL_TICKS := 40


## Perfil con la textura del Death Egg ausente.
class MissingTextureProfile extends "res://levels/final_fall/common/final_fall_parallax.gd":
	func horizontal_edge(object_name: String) -> Dictionary:
		var edge := super(object_name).duplicate()
		if object_name == "ff2. 6":
			edge["texture"] = "res://assets/final_fall/parallax/no_existe.png"
		return edge


static func _level(view_width: int, cam_x: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(view_width, VIEW_HEIGHT)
	lv._ensure_camera()
	lv.camera.cam_x = cam_x
	lv.camera.cam_y = CAM_Y
	lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
	return lv


static func _parallax(p_profile: RefCounted = null) -> Node2D:
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2, p_profile)
	return px


func test_centrado_y_una_sola_vez() -> Variant:
	for vw: int in VIEWS:
		var px := _parallax()
		var err := ""
		for cam_x: int in CAMERA_XS:
			var lv := _level(vw, cam_x)
			# Grupo del jefe activo (#1899), sin montar la pelea.
			px.ff2_group_209_active = true
			px.step(lv)
			var p = px.piece("ff2. 6")
			var s: Sprite2D = p.sprite
			var size := s.texture.get_size()
			var center_error := s.position.x + BALL_CENTER_X - (cam_x + vw / 2.0)
			if absf(center_error) > 1.0:
				err = "vw=%d cam=%d: centro desviado %f px" % [vw, cam_x, center_error]
			elif not s.visible or s.region_rect != Rect2(Vector2.ZERO, size) or s.offset != Vector2.ZERO:
				err = "vw=%d cam=%d: visible=%s región=%s offset=%s textura=%s" % [vw, cam_x,
					str(s.visible), str(s.region_rect), str(s.offset), str(size)]
			lv.free()
			if err != "":
				break
		px.free()
		if err != "":
			return err
	return true


## La Y es la misma fórmula de siempre: sup * E + C - AltY, con AltY bajando
## un paso de #1899 por tick (dibujada con la del tick anterior).
func test_la_y_no_cambia() -> Variant:
	var px := _parallax()
	var lv := _level(427, 947)
	var err := ""
	for i in FALL_TICKS:
		px.ff2_group_209_active = true
		px.step(lv)
		var p = px.piece("ff2. 6")
		var alt_drawn: float = C.PARALLAX_FF2_FF2__6_STEP * i
		var want := int(lv.camera.view_y() * p.e + p.c + alt_drawn * -1)
		if int(p.sprite.position.y) != want:
			err = "tick %d: y=%f esperado %d" % [i, p.sprite.position.y, want]
			break
	if err == "" and px.piece("ff2. 6").alt_y == 0.0:
		err = "la Y animada no avanzó"
	px.free()
	lv.free()
	return true if err == "" else err


func test_la_textura_conserva_el_original() -> Variant:
	var px := _parallax()
	var full: Image = _rgba8(px.piece("ff2. 6").sprite.texture)
	px.free()
	var orig: Image = _rgba8(LevelDecor.load_shared_texture(IMG_FF2_6, PlayerAnimationData.SHARED_DIR))
	if orig.get_size() != Vector2i(425, 423) or full.get_size() != Vector2i(532, 423):
		return "tamaños: original %s, completa %s" % [str(orig.get_size()), str(full.get_size())]
	for y in orig.get_height():
		for x in orig.get_width():
			var a := orig.get_pixel(x, y)
			var b := full.get_pixel(x + ADDED_COLUMNS, y)
			# El color de un píxel transparente no se ve (fix_alpha_border).
			if a != b and (a.a != 0.0 or b.a != 0.0):
				return "píxel distinto en (%d, %d): %s / %s" % [x, y, str(a), str(b)]
	return true


func test_sin_textura_no_se_dibuja() -> Variant:
	var px := _parallax(MissingTextureProfile.new(C.FRAME_FINAL_FALL_2))
	var lv := _level(427, 947)
	px.step(lv)
	var p = px.piece("ff2. 6")
	var ok: bool = p != null and p.sprite.texture == null and px.pieces.size() == 19
	var n: int = px.pieces.size()
	px.free()
	lv.free()
	return true if ok else "sin textura: piezas=%d o la pieza se dibuja" % n


static func _rgba8(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img
