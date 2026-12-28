extends RefCounted
## A479: el agua se ve (tinte que resta y superficie que suma) y sigue a la
## cámara y al nivel sin tocar la simulación.

const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const PP1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const PP2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const WW1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const VIEW := Vector2i(427, 240)
## Más ancha que la imagen de la superficie (768).
const WIDE := Vector2i(900, 240)
## Color de 'General_Water' en el .mfa.
const COLOR := Color8(136, 52, 32)
const CAMERA_X := 1013


static func _open(path: String) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, true, InputSource.new())
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _place(scene: Node2D, camera_y: int) -> void:
	scene.level.camera.cam_x = CAMERA_X
	scene.level.camera.cam_y = camera_y
	scene.water_view.refresh()


## Errores de la posición del tinte y la superficie con la cámara en camera_y.
static func _check(scene: Node2D, camera_y: int, label: String) -> String:
	_place(scene, camera_y)
	var view: LevelWaterView = scene.water_view
	var level_y: int = scene.level.water_level.level_y
	var size: Vector2i = scene.level.camera.screen_size()
	if level_y >= camera_y + size.y:
		return "" if not view.tint.visible else "%s: tinte visible bajo la vista; " % label
	var errors := ""
	var want := Vector2(CAMERA_X, maxi(camera_y, level_y))
	if not view.visible or not view.tint.visible or view.tint.position != want:
		errors += "%s: tinte en %s (se espera %s); " % [label, view.tint.position, want]
	var bottom: float = view.tint.position.y + view.tint.polygon[2].y
	if view.tint.polygon[2].x < size.x or bottom < camera_y + size.y:
		errors += "%s: el tinte no cubre la vista; " % label
	want = Vector2(CAMERA_X - CAMERA_X % 32, level_y)
	if not view.surface.visible or view.surface.position != want \
			or view.surface.offset != Vector2(0, -6):
		errors += "%s: superficie en %s offset %s (se espera %s); " % [
				label, view.surface.position, view.surface.offset, want]
	var right: float = view.surface.position.x + view.surface.region_rect.size.x
	if right < CAMERA_X + size.x:
		errors += "%s: la superficie acaba en %d; " % [label, right]
	return errors


func test_tinte_y_superficie_siguen_a_la_camara_y_al_nivel() -> Variant:
	var errors := ""
	for path: String in [FF1, PP1, PP2, WW1]:
		var act := path.get_file().get_basename()
		var scene := _open(path)
		var view: LevelWaterView = scene.water_view
		if view == null:
			_close(scene)
			return "%s sin vista del agua" % act
		if view.get_child_count() != 2 or not view.tint.color.is_equal_approx(COLOR) \
				or view.tint.material.blend_mode != CanvasItemMaterial.BLEND_MODE_SUB \
				or view.surface.material.blend_mode != CanvasItemMaterial.BLEND_MODE_ADD:
			errors += "%s: nodos %d, color %s o mezcla; " % [
					act, view.get_child_count(), view.tint.color.to_html()]
		var level_y: int = scene.level.water_level.level_y
		# Nivel por debajo de la vista, cruzándola y por encima.
		for camera_y: int in [level_y - VIEW.y - 50, level_y - 100, level_y + 300]:
			errors += _check(scene, camera_y, "%s cam %d" % [act, camera_y])
		_place(scene, level_y - VIEW.y - 50)
		if view.surface.visible or view.tint.visible:
			errors += "%s: agua visible bajo la vista; " % act
		scene.level.water_level.level_y = level_y - 37
		errors += _check(scene, level_y - 100, "%s al subir" % act)
		scene.resize_view(WIDE)
		scene.level.camera.cam_x = CAMERA_X
		errors += _check(scene, level_y - 100, "%s ancha" % act)
		_close(scene)
	return true if errors == "" else errors


func test_la_superficie_se_anima_y_el_nivel_la_recoloca() -> Variant:
	var scene := _open(PP1)
	var view: LevelWaterView = scene.water_view
	var seen := {}
	# El agua del inicio queda bajo la vista: se sube hasta cruzarla.
	scene.level.water_level.set_target(scene.level.camera.view_y() + 120)
	for i in 30:
		scene.level.tick()
		seen[view.surface.texture] = true
	var camera: PixelCamera = scene.level.camera
	var want := Vector2(camera.cam_x - posmod(camera.cam_x, 32), scene.level.water_level.level_y)
	var got := view.surface.position
	_close(scene)
	if seen.size() != 3 or got != want:
		return "cuadros %d, superficie %s (se espera %s)" % [seen.size(), got, want]
	return true


func test_el_tinte_queda_sobre_el_juego_y_bajo_la_interfaz() -> Variant:
	var scene := _open(WW1)
	var view: LevelWaterView = scene.water_view
	var errors := ""
	var high := 0
	for spec: Dictionary in LevelDecor.LAYER_SPEC.values():
		high = maxi(high, int(spec["z"]))
	if view.tint.z_index <= high or view.get_index() < scene.objects_view.get_index():
		errors += "z %d o antes de los objetos; " % view.tint.z_index
	# Las CanvasLayer positivas se dibujan después: la resta no les llega.
	for ui: CanvasLayer in [scene.hud, scene.touch_controls]:
		if ui.layer <= 0 or ui.is_ancestor_of(view):
			errors += "%s en la capa %d; " % [ui.name, ui.layer]
	if ActCard.CARD_LAYER <= 0 or view.get_parent() != scene:
		errors += "tarjeta o padre del agua; "
	_close(scene)
	return true if errors == "" else errors


func test_un_acto_sin_agua_no_crea_nada() -> Variant:
	var level := Level.new()
	var view := LevelWaterView.new()
	var made := view.setup(level)
	var count := view.get_child_count()
	view.free()
	level.free()
	var scene: Node2D = (load(PP1) as PackedScene).instantiate()
	scene.setup(VIEW, false, InputSource.new())
	scene.level.water_level = null
	var loader := ActLoader.new()
	loader._scene = scene
	loader._build_water()
	var loaded: bool = scene.water_view != null or scene.has_node("Water")
	_close(scene)
	if made or count != 0 or loaded:
		return "vista creada sin agua: %s %d %s" % [made, count, loaded]
	return true
