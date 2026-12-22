extends RefCounted
## A179 / A186: el fondo de Final Fall 2 no se corta en modo AUTO.
## Verifica, para vistas de 320, 427, 520, 576 y >600 px:
## - "hp1. 7" (imagen 8890, 428x240) usa su textura ancha propia (600x240,
##   una sola isla derecha sin reflejo) cuando la vista es más ancha que 428.
##   En 320 y 427 px es idéntica píxel a píxel al original. Si el tramo a
##   cubrir supera los 600 px, se rellena con transparente a la derecha.
## - "ff2. 6" (imagen 8693, 425x423) se dibuja una sola vez sin repetirse en
##   horizontal en cualquier ancho; a su derecha queda transparente (cielo).
## - Las reglas se declaran como dato por pieza (HORIZONTAL_EDGE).
## - Las demás piezas, el mosaico vertical, la Y animada, la opacidad y la
##   visibilidad no cambian.

const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"
const WIDE_ISLAND_PATH := "res://assets/final_fall/parallax/ff2_islands_wide.png"
const IMG_HP1_7 := 8890
const IMG_FF2_6 := 8693
const VIEW_HEIGHT := 240
const VIEWS := [320, 427, 520, 576]
const WIDE_VIEW_OVER_600 := 640


static func _level(screen: Vector2i, cam_x := 0, cam_y := 500) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = screen
	lv._ensure_camera()
	lv.camera.cam_x = cam_x
	lv.camera.cam_y = cam_y
	return lv


static func _rgba8(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _sample_piece_view(p, cam_x: int, view_w: int) -> Image:
	var img := _rgba8(p.sprite.texture)
	var tw := img.get_width()
	var th := img.get_height()
	var start_x := int(p.sprite.position.x)
	var out := Image.create_empty(view_w, th, false, Image.FORMAT_RGBA8)
	for vx in view_w:
		var world_x := cam_x + vx
		var local_x := posmod(world_x - start_x, tw)
		out.blit_rect(img, Rect2i(local_x, 0, 1, th), Vector2i(vx, 0))
	return out


# a) HORIZONTAL_EDGE declara el comportamiento como dato por pieza y el resto
# conserva mosaico horizontal normal.
func test_dato_por_pieza() -> Variant:
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	var err := ""
	for p in px.pieces:
		var want := PARALLAX_SCRIPT.HEdge.TILE
		var want_path := ""
		if p.object == "hp1. 7":
			want = PARALLAX_SCRIPT.HEdge.WIDE
			want_path = WIDE_ISLAND_PATH
		elif p.object == "ff2. 6":
			want = PARALLAX_SCRIPT.HEdge.ONCE
		if p.h_edge != want or p.wide_texture_path != want_path:
			err = "%s h_edge=%d path='%s' esperado (%d, '%s')" % [
				p.object, p.h_edge, p.wide_texture_path, want, want_path
			]
			break
	px.free()
	return true if err == "" else err


# b) "hp1. 7": en 320 y 427 es idéntica píxel a píxel al original (428x240); en
# 520 y 576 usa la textura ancha (600x240) con una sola isla derecha y sin
# repetir ni reflejar. En >600 px rellena con transparente a la derecha.
func test_hp1_7_textura_ancha() -> Variant:
	var orig := _rgba8(LevelDecor.load_shared_texture(IMG_HP1_7))
	var ow := orig.get_width()
	var oh := orig.get_height()
	if ow != 428 or oh != 240:
		return "imagen %d inesperada: %dx%d" % [IMG_HP1_7, ow, oh]
	var wide_tex := ResourceLoader.load(WIDE_ISLAND_PATH) as Texture2D
	if wide_tex == null:
		return "no se pudo cargar %s" % WIDE_ISLAND_PATH
	var wide := _rgba8(wide_tex)
	var ww := wide.get_width()
	var wh := wide.get_height()
	if ww != 600 or wh != 240:
		return "textura ancha inesperada: %dx%d" % [ww, wh]

	var err := ""
	var all_views := [320, 427, 520, 576, WIDE_VIEW_OVER_600]
	for vw: int in all_views:
		var lv := _level(Vector2i(vw, VIEW_HEIGHT), 947, 500)
		lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
		var px: Node2D = PARALLAX_SCRIPT.new()
		px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
		px.step(lv)
		var p = px.piece("hp1. 7")
		var composed := _sample_piece_view(p, lv.camera.cam_x, vw)
		if vw <= ow:
			if p.sprite.texture.get_width() != ow or p.sprite.region_rect.size.y != 480.0:
				err = "vw=%d: textura o alto de caja cambiado (%d, %s)" % [
					vw, p.sprite.texture.get_width(), str(p.sprite.region_rect.size)
				]
			else:
				for x in vw:
					if err != "":
						break
					for y in oh:
						if composed.get_pixel(x, y) != orig.get_pixel(x, y):
							err = "vw=%d: píxel original distinto en (%d, %d)" % [vw, x, y]
							break
		else:
			var expected_tex_w := maxi(ww, vw + C.PARALLAX_VIEW_MARGIN)
			if p.sprite.texture.get_width() != expected_tex_w:
				err = "vw=%d: ancho de textura %d esperado %d" % [vw, p.sprite.texture.get_width(), expected_tex_w]
			var wide_keep := mini(vw, ww)
			for x in wide_keep:
				if err != "":
					break
				for y in wh:
					if composed.get_pixel(x, y) != wide.get_pixel(x, y):
						err = "vw=%d: píxel ancho distinto en (%d, %d)" % [vw, x, y]
						break
			if err == "":
				var has_mirror := true
				for x in range(ow, mini(wide_keep, ow + 40)):
					var mirror_x := ow - 1 - (x - ow)
					for y in oh:
						if composed.get_pixel(x, y) != orig.get_pixel(mirror_x, y):
							has_mirror = false
							break
					if not has_mirror:
						break
				if has_mirror:
					err = "vw=%d: el borde derecho sigue siendo un espejo del original" % vw
			if err == "" and vw > ww:
				for x in range(ww, vw):
					if err != "":
						break
					for y in wh:
						if composed.get_pixel(x, y).a != 0.0:
							err = "vw=%d: repetición no transparente en (%d, %d)" % [vw, x, y]
							break
		if err == "" and p.sprite.region_rect.size.y != 480.0:
			err = "vw=%d: alto de mosaico vertical cambió a %f" % [vw, p.sprite.region_rect.size.y]
		px.free()
		lv.free()
		if err != "":
			return err
	return true


# c) "ff2. 6": un solo Death Egg en 320, 427, 520 y 576; en 427 los 2 px extra
# (425..426) y en 520/576 todo lo que queda a la derecha de x = 425 es transparente.
func test_ff2_6_una_sola_vez() -> Variant:
	var orig := _rgba8(LevelDecor.load_shared_texture(IMG_FF2_6))
	var ow := orig.get_width()
	var oh := orig.get_height()
	if ow != 425 or oh != 423:
		return "imagen %d inesperada: %dx%d" % [IMG_FF2_6, ow, oh]

	var err := ""
	for vw: int in VIEWS:
		var lv := _level(Vector2i(vw, VIEW_HEIGHT), 947, 500)
		lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
		var px: Node2D = PARALLAX_SCRIPT.new()
		px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
		px.step(lv)
		var p = px.piece("ff2. 6")
		var composed := _sample_piece_view(p, lv.camera.cam_x, vw)
		var keep := mini(vw, ow)
		for x in keep:
			if err != "":
				break
			for y in oh:
				if composed.get_pixel(x, y) != orig.get_pixel(x, y):
					err = "vw=%d: Death Egg distinto en (%d, %d)" % [vw, x, y]
					break
		if err == "" and vw > ow:
			for x in range(ow, vw):
				if err != "":
					break
				for y in oh:
					if composed.get_pixel(x, y).a != 0.0:
						err = "vw=%d: repetición no transparente en (%d, %d)" % [vw, x, y]
						break
		if err == "" and p.sprite.region_rect.size.y != float(oh):
			err = "vw=%d: alto de ff2. 6 cambió a %f" % [vw, p.sprite.region_rect.size.y]
		px.free()
		lv.free()
		if err != "":
			return err
	return true


# d) Cambiar de vista (520 -> 427 -> 320 -> 576) actualiza correctamente las
# texturas derivadas y mantiene opacidad, visibilidad y Y animada intactas.
func test_cambio_de_vista_y_propiedades() -> Variant:
	var lv := _level(Vector2i(520, VIEW_HEIGHT), 0, 500)
	lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	px.step(lv)
	var hp = px.piece("hp1. 7")
	var ff = px.piece("ff2. 6")
	var w520 := [hp.sprite.texture.get_width(), ff.sprite.texture.get_width()]

	lv.screen_size_override = Vector2i(320, VIEW_HEIGHT)
	px.step(lv)
	var w320 := [hp.sprite.texture.get_width(), ff.sprite.texture.get_width()]

	lv.screen_size_override = Vector2i(576, VIEW_HEIGHT)
	px.step(lv)
	var w576 := [hp.sprite.texture.get_width(), ff.sprite.texture.get_width()]
	var hp_vis: bool = hp.sprite.visible
	var ff_vis: bool = ff.sprite.visible
	var hp_alpha: float = hp.sprite.modulate.a
	var ff_alpha: float = ff.sprite.modulate.a
	var hp_alt_y: float = hp.alt_y

	px.free()
	lv.free()

	if w520 != [600, 521]:
		return "anchos en 520: %s esperado [600, 521]" % str(w520)
	if w320 != [428, 425]:
		return "anchos en 320: %s esperado [428, 425]" % str(w320)
	if w576 != [600, 577]:
		return "anchos en 576: %s esperado [600, 577]" % str(w576)
	if not hp_vis or not ff_vis or hp_alpha != 1.0 or ff_alpha != 1.0 or hp_alt_y == 0.0:
		return "propiedades alteradas: hp_vis=%s ff_vis=%s a=(%f,%f) alt_y=%f" % [
			str(hp_vis), str(ff_vis), hp_alpha, ff_alpha, hp_alt_y
		]
	return true
