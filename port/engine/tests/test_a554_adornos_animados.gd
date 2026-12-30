extends RefCounted
## A554: adornos animados de LevelDecor (como el chorro al inicio de Wood
## Works 1) y comprobación de las piezas de agua de Wood Works 1 y 2.

const WW1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const WW2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const PP2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(427, 240)


static func _open(path: String) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _focus(lv: Level, px: int, py: int) -> void:
	lv.camera.cam_x = px - VIEW.x / 2
	lv.camera.cam_y = py - VIEW.y / 2


static func _find_anim_item(decor: LevelDecor, image_id: int) -> LevelDecor.AnimItem:
	for a: LevelDecor.AnimItem in decor._anim_items:
		if int(a.sprite.get_meta("image", -1)) == image_id:
			return a
	return null


static func test_decor_animado_ww1() -> Variant:
	var scene := _open(WW1)
	if scene == null:
		return "no abrió Wood Works 1"
	var lv: Level = scene.level
	var ov: LevelObjectsView = scene.objects_view
	var decor: LevelDecor = scene.decor
	var bad: Array[String] = []

	if decor.animated_count() != 29:
		bad.append("ww1 animated_count=%d (esperado 29)" % decor.animated_count())

	# Chorro del inicio del Acto 1 (Active object 7, img=1217, 4 cuadros, spd=22)
	var start_jet := _find_anim_item(decor, 1217)
	if start_jet == null:
		bad.append("falta Active object 7 (1217) en _anim_items")
	else:
		# Con la cámara encima debe verse y avanzar de cuadro.
		_focus(lv, start_jet.px, start_jet.py)
		ov.tick()
		var t0 := start_jet.sprite.texture
		if not start_jet.sprite.visible:
			bad.append("chorro inicio oculto con cámara encima")
		var changed := false
		for i in 12:
			ov.tick()
			if start_jet.sprite.texture != t0:
				changed = true
				break
		if not changed:
			bad.append("chorro inicio no cambió de cuadro en 12 ticks")

		# Rectángulo ajustado por hotspot (-offset).
		var rect := LevelDecor.sprite_rect(start_jet.sprite)
		var want_pos := start_jet.sprite.position + start_jet.sprite.offset
		if rect.position != want_pos:
			bad.append("sprite_rect=%s != %s" % [rect.position, want_pos])

		# Lejos de la cámara no se dibuja ni cambia de textura.
		_focus(lv, 12000, 1200)
		ov.tick()
		if start_jet.sprite.visible:
			bad.append("chorro inicio sigue visible lejos de la cámara")
		var t_far := start_jet.sprite.texture
		for i in 20:
			ov.tick()
		if start_jet.sprite.texture != t_far:
			bad.append("chorro inicio cambió de textura lejos de la cámara")

	# Resto de adornos animados de WW1.
	for row in [
		["Active 92", 3362],
		["Active object 8", 1168],
		["Active object 11", 1211],
		["Active object 13", 6514],
	]:
		var item := _find_anim_item(decor, int(row[1]))
		if item == null:
			bad.append("falta %s (%d)" % [row[0], row[1]])
			continue
		_focus(lv, item.px, item.py)
		ov.tick()
		var t0 := item.sprite.texture
		var changed := false
		for i in 15:
			ov.tick()
			if item.sprite.texture != t0:
				changed = true
				break
		if not changed:
			bad.append("%s (%d) no cambió de cuadro" % [row[0], row[1]])

	_close(scene)
	return true if bad.is_empty() else "; ".join(bad)


static func test_decor_animado_ww2() -> Variant:
	var scene := _open(WW2)
	if scene == null:
		return "no abrió Wood Works 2"
	var lv: Level = scene.level
	var ov: LevelObjectsView = scene.objects_view
	var decor: LevelDecor = scene.decor
	var bad: Array[String] = []

	if decor.animated_count() != 20:
		bad.append("ww2 animated_count=%d (esperado 20)" % decor.animated_count())

	for row in [
		["Active 92", 3362],
		["Active 95", 4308],
		["Active object 7", 4330],
		["Active object 8", 1353],
		["Active object 16", 7677],
		["Active object 17", 8178],
	]:
		var item := _find_anim_item(decor, int(row[1]))
		if item == null:
			bad.append("falta %s (%d)" % [row[0], row[1]])
			continue
		_focus(lv, item.px, item.py)
		ov.tick()
		var t0 := item.sprite.texture
		var changed := false
		for i in 15:
			ov.tick()
			if item.sprite.texture != t0:
				changed = true
				break
		if not changed:
			bad.append("%s (%d) no cambió de cuadro" % [row[0], row[1]])

	# Active object 10 (repeat=0, repeat_frame=11) se queda en el último cuadro.
	var a10 := _find_anim_item(decor, 274)
	if a10 == null:
		bad.append("falta Active object 10 (274)")
	else:
		_focus(lv, a10.px, a10.py)
		for i in 20:
			ov.tick()
		if a10.drawn_frame != 11:
			bad.append("Active object 10 quedó en cuadro %d (esperado 11)" % a10.drawn_frame)

	# Active object 11 (repeat=1) corre una vez y termina en cuadro 11.
	var a11 := _find_anim_item(decor, 2831)
	if a11 == null:
		bad.append("falta Active object 11 (2831)")
	else:
		_focus(lv, a11.px, a11.py)
		for i in 20:
			ov.tick()
		if not a11.finished or a11.drawn_frame != 11:
			bad.append("Active object 11 finished=%s frame=%d (esperado true, 11)" % [a11.finished, a11.drawn_frame])

	_close(scene)
	return true if bad.is_empty() else "; ".join(bad)


static func test_decor_animado_pp2() -> Variant:
	var scene := _open(PP2)
	if scene == null:
		return "no abrió Peak Panic 2"
	var lv: Level = scene.level
	var ov: LevelObjectsView = scene.objects_view
	var decor: LevelDecor = scene.decor
	var bad: Array[String] = []

	if decor.animated_count() != 1:
		bad.append("pp2 animated_count=%d (esperado 1)" % decor.animated_count())
	var item := _find_anim_item(decor, 6650)
	if item == null:
		bad.append("falta Active 68 (6650)")
	else:
		_focus(lv, item.px, item.py)
		ov.tick()
		var t0 := item.sprite.texture
		var changed := false
		for i in 12:
			ov.tick()
			if item.sprite.texture != t0:
				changed = true
				break
		if not changed:
			bad.append("Active 68 (6650) no cambió de cuadro")
		_focus(lv, 12000, 3000)
		ov.tick()
		if item.sprite.visible:
			bad.append("Active 68 (6650) visible lejos de la cámara")

	_close(scene)
	return true if bad.is_empty() else "; ".join(bad)


static func test_piezas_agua_ww1_y_ww2() -> Variant:
	var bad: Array[String] = []
	for spec in [
		[WW1, "WW1", ["Waterfall", "Waterfall 3", "Splashback", "Splashback 2"]],
		[WW2, "WW2", ["Waterfall", "Waterfall 3", "Splashback", "Splashback 2"]],
	]:
		var scene := _open(str(spec[0]))
		if scene == null:
			bad.append("no abrió %s" % spec[1])
			continue
		var lv: Level = scene.level
		var ov: LevelObjectsView = scene.objects_view
		var wv: LevelWaterView = scene.water_view
		var found := {}
		for e: Dictionary in lv.inert_objects:
			var nm := str(e["object"])
			if nm in spec[2] and not found.has(nm):
				found[nm] = e
		for nm: String in spec[2]:
			if not found.has(nm):
				bad.append("%s: falta %s en inert_objects" % [spec[1], nm])
				continue
			var e: Dictionary = found[nm]
			var key := "inert%d" % int(e["id"])
			var en: LevelSpriteLayer.Entry = ov._entries.get(key)
			if en == null:
				bad.append("%s: falta Entry para %s" % [spec[1], nm])
				continue
			_focus(lv, int(e["x"]), int(e["y"]))
			ov.tick()
			var t0 := en.sprite.texture
			var changed := false
			for i in 10:
				ov.tick()
				if en.sprite.texture != t0:
					changed = true
					break
			if not changed:
				bad.append("%s: %s no cambió de textura" % [spec[1], nm])
			_focus(lv, 0, 0)
			ov.tick()
			if en.sprite.visible:
				bad.append("%s: %s visible lejos de la cámara" % [spec[1], nm])
		if wv == null or wv.surface == null:
			bad.append("%s: falta LevelWaterView" % spec[1])
		else:
			lv.water_level.level_y = 1500
			_focus(lv, 213, 1520)
			var t0 := wv.surface.texture
			var changed := false
			for i in 12:
				wv.tick()
				if wv.surface.texture != t0:
					changed = true
					break
			if not changed:
				bad.append("%s: General_Water_Horizon no cambió de textura" % spec[1])
		_close(scene)
	return true if bad.is_empty() else "; ".join(bad)
