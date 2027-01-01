extends RefCounted
## A609: BlendTable lee port/assets/common/blends.json (exportado del .mfa).
## Proyectiles crabice/crabfire, chispas de los brazos y explosión del jefe
## cangrejo usan el material aditivo compartido; crab bullet permanece normal;
## al reutilizar un sprite del pool de ZonePiecesView no conserva la mezcla previa.

const VIEW_SIZE := Vector2i(428, 240)
const PP1_SCENE := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const PP2_SCENE := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const ZONE_PIECES := preload("res://engine/presentation/level/zone_pieces_view.gd")

const HANDLE_CRAB_ICE := 1539
const HANDLE_CRAB_FIRE := 1562
const HANDLE_CRAB_BULLET := 1638
const HANDLE_CRAB_BULLET_2 := 1642
const HANDLE_SPARK_LEFT := 1274
const HANDLE_SPARK_RIGHT := 1646
const HANDLE_SPARK_WAVE := 1655
const HANDLE_SNOW_TRAIL := 1697
const HANDLE_SHIELD_NORMAL := 242


static func _open(path: String) -> Node2D:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW_SIZE, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _is_shared_add(sp: Sprite2D) -> bool:
	return sp != null \
		and is_same(sp.material, BlendTable.shared_add_material()) \
		and is_equal_approx(sp.modulate.a, 1.0)


static func _is_normal(sp: Sprite2D) -> bool:
	return sp != null \
		and sp.material == null \
		and is_equal_approx(sp.modulate.a, 1.0)


static func _sprite_of_key(view: LevelObjectsView, key: Variant) -> Sprite2D:
	var e: LevelSpriteLayer.Entry = view._entries.get(key)
	return null if e == null else e.sprite


static func test_blends_json_cargado_y_excepcion_242() -> Variant:
	var required_add := [
		HANDLE_CRAB_ICE,
		HANDLE_CRAB_FIRE,
		HANDLE_SPARK_LEFT,
		HANDLE_SPARK_RIGHT,
		HANDLE_SPARK_WAVE,
	]
	for h: int in required_add:
		if BlendTable.HANDLE_BLENDS.get(h, 0) != BlendTable.BLEND_ADD:
			return "handle %d debe ser BLEND_ADD en BlendTable" % h
	for h: int in [HANDLE_CRAB_BULLET, HANDLE_CRAB_BULLET_2]:
		if BlendTable.HANDLE_BLENDS.has(h):
			return "handle %d (crab bullet) no debe estar en BlendTable" % h
	var expected_242 := (128.0 - 75.0) / 128.0
	if not is_equal_approx(BlendTable.alpha_for(HANDLE_SHIELD_NORMAL), expected_242):
		return "excepción 242 debe conservar alfa %.5f, dio %.5f" % [
			expected_242, BlendTable.alpha_for(HANDLE_SHIELD_NORMAL)]
	return true


static func test_crabice_y_crabfire_en_escena_real() -> Variant:
	var scene := _open(PP1_SCENE)
	if scene == null:
		return "no cargó Peak Panic 1"
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var cam_x := lv.camera.cam_x
	var cam_y := lv.camera.view_y()
	var px := cam_x + 120
	var py := cam_y + 100

	var ice := FireIceCrab.Shot.new()
	ice.setup_crab_shot("crabice", px, py, 0, 0, PlayerHealth.SHIELD_LIGHTNING, 0)
	var fire := FireIceCrab.Shot.new()
	fire.setup_crab_shot("crabfire", px + 24, py, 0, 0, PlayerHealth.SHIELD_FIRE, 0)
	lv.projectiles.append(ice)
	lv.projectiles.append(fire)

	view.tick()
	var sp_ice := _sprite_of_key(view, ice.get_instance_id())
	var sp_fire := _sprite_of_key(view, fire.get_instance_id())
	var err := ""
	if sp_ice == null:
		err = "no se dibujó crabice (1539)"
	elif not _is_shared_add(sp_ice):
		err = "crabice (1539) sin material aditivo compartido (mat=%s, a=%.3f)" % [
			str(sp_ice.material), sp_ice.modulate.a]
	elif sp_fire == null:
		err = "no se dibujó crabfire (1562)"
	elif not _is_shared_add(sp_fire):
		err = "crabfire (1562) sin material aditivo compartido (mat=%s, a=%.3f)" % [
			str(sp_fire.material), sp_fire.modulate.a]
	_close(scene)
	return true if err == "" else err


static func test_jefe_cangrejo_chispas_y_bala_en_escena_real() -> Variant:
	var scene := _open(PP2_SCENE)
	if scene == null:
		return "no cargó Peak Panic 2"
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var cam_x := lv.camera.cam_x
	var cam_y := lv.camera.view_y()
	var px := cam_x + 160
	var py := cam_y + 120

	var handles := [
		[HANDLE_SPARK_LEFT, true, "Active 73 (chispa izquierda)"],
		[HANDLE_SPARK_RIGHT, true, "Active 75 (chispa derecha)"],
		[HANDLE_SPARK_WAVE, true, "Active 80 (explosión)"],
		[HANDLE_CRAB_BULLET, false, "crab bullet"],
		[HANDLE_CRAB_BULLET_2, false, "crab bullet 2"],
	]
	var err := ""
	for spec: Array in handles:
		var h: int = spec[0]
		var want_add: bool = spec[1]
		var label: String = spec[2]
		var key := "a609_boss_%d" % h
		var e := view._draw_entry(key, -1, h, -1, px, py, true, 0, 0)
		var sp := e.sprite
		if want_add and not _is_shared_add(sp):
			err = "%s (%d) sin material aditivo compartido (mat=%s, a=%.3f)" % [
				label, h, str(sp.material), sp.modulate.a]
			break
		if not want_add and not _is_normal(sp):
			err = "%s (%d) no debe tener mezcla aditiva (mat=%s, a=%.3f)" % [
				label, h, str(sp.material), sp.modulate.a]
			break
	_close(scene)
	return true if err == "" else err


static func test_pool_reutilizado_no_conserva_mezcla() -> Variant:
	var scene := _open(PP2_SCENE)
	if scene == null:
		return "no cargó Peak Panic 2"
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var zpv = ZONE_PIECES.new()
	var px := lv.camera.cam_x + 160
	var py := lv.camera.view_y() + 120
	var near := Rect2i(lv.camera.cam_x, lv.camera.view_y(), VIEW_SIZE.x, VIEW_SIZE.y)
	var err := ""

	# 1. Crear pieza dinámica ADD (1539 crabice)
	var e1: LevelSpriteLayer.Entry = zpv._put_one(
		view, {"key": "p1", "handle": HANDLE_CRAB_ICE, "layer": 2, "x": px, "y": py},
		"p1", near.position.x, near.end.x, near.position.y, near.end.y,
		true, view._pass, view._entries, view._layout, view._layer_z, view._reach)
	if e1 == null or not _is_shared_add(e1.sprite):
		err = "paso 1: crabice (1539) no aplicó ADD"

	# 2. Retirar al pool y reutilizar para normal (1638 crab bullet)
	if err == "":
		var sp1 := e1.sprite
		zpv._retire_entry(view, "p1", e1)
		if zpv._pool.size() != 1:
			err = "paso 2: esperaba 1 sprite en el pool, hay %d" % zpv._pool.size()
		else:
			var e2: LevelSpriteLayer.Entry = zpv._put_one(
				view, {"key": "p2", "handle": HANDLE_CRAB_BULLET, "layer": 2, "x": px, "y": py},
				"p2", near.position.x, near.end.x, near.position.y, near.end.y,
				true, view._pass, view._entries, view._layout, view._layer_z, view._reach)
			if e2 == null or e2.sprite != sp1:
				err = "paso 2: no reutilizó el sprite del pool"
			elif not _is_normal(e2.sprite):
				err = "paso 2: crab bullet (1638) conservó mezcla previa (mat=%s, a=%.3f)" % [
					str(e2.sprite.material), e2.sprite.modulate.a]

			# 3. Retirar y reutilizar para snowtrail (1697) con alpha=0.25 (ensucia _dirty_visual)
			if err == "":
				zpv._retire_entry(view, "p2", e2)
				var e3: LevelSpriteLayer.Entry = zpv._put_one(
					view, {"key": "p3", "handle": HANDLE_SNOW_TRAIL, "layer": 2, "x": px, "y": py, "alpha": 0.25},
					"p3", near.position.x, near.end.x, near.position.y, near.end.y,
					true, view._pass, view._entries, view._layout, view._layer_z, view._reach)
				if e3 == null or e3.sprite != sp1 or not is_equal_approx(e3.sprite.modulate.a, 0.25):
					err = "paso 3: snowtrail (1697) no aplicó alpha 0.25"
				else:
					# 4. Retirar y reutilizar para crabfire (1562, ADD): debe limpiar alpha 0.25 y poner ADD
					zpv._retire_entry(view, "p3", e3)
					var e4: LevelSpriteLayer.Entry = zpv._put_one(
						view, {"key": "p4", "handle": HANDLE_CRAB_FIRE, "layer": 2, "x": px, "y": py},
						"p4", near.position.x, near.end.x, near.position.y, near.end.y,
						true, view._pass, view._entries, view._layout, view._layer_z, view._reach)
					if e4 == null or e4.sprite != sp1 or not _is_shared_add(e4.sprite):
						err = "paso 4: crabfire (1562) conservó alpha o sin ADD (mat=%s, a=%.3f)" % [
							str(e4.sprite.material), e4.sprite.modulate.a]
					else:
						# 5. Retirar y reutilizar para normal (1638)
						zpv._retire_entry(view, "p4", e4)
						var e5: LevelSpriteLayer.Entry = zpv._put_one(
							view, {"key": "p5", "handle": HANDLE_CRAB_BULLET, "layer": 2, "x": px, "y": py},
							"p5", near.position.x, near.end.x, near.position.y, near.end.y,
							true, view._pass, view._entries, view._layout, view._layer_z, view._reach)
						if e5 == null or e5.sprite != sp1 or not _is_normal(e5.sprite):
							err = "paso 5: crab bullet (1638) no quedó normal"
	zpv.clear()
	_close(scene)
	return true if err == "" else err
