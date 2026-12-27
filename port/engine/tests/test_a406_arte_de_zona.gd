extends RefCounted
## A406: los efectos de un acto encuentran el arte de su zona y las piezas de
## los jefes giran.

const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const PEAK_PANIC_DIR := "res://assets/peak_panic"
## Bomba, olas, nieve y trozos de hielo: solo están en Peak Panic.
const ZONE_HANDLES := [1346, 1394, 1407, 1437, 1495, 1412, 1433, 1513]
## Explosión y polvo: comunes.
const SHARED_HANDLES := [424, 462]


func test_busca_primero_lo_comun_y_luego_la_zona() -> Variant:
	for handle: int in ZONE_HANDLES:
		var data := PlayerAnimationData.for_zone_object(handle, PEAK_PANIC_DIR)
		if data == null or data.object_handle != handle:
			return "sin arte de zona: %d" % handle
	for handle: int in SHARED_HANDLES:
		if PlayerAnimationData.for_zone_object(handle, PEAK_PANIC_DIR) != PlayerAnimationData.for_object(handle):
			return "%d ya no es el común" % handle
	return true


func test_los_efectos_y_las_piezas_de_un_jefe_se_dibujan() -> Variant:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = load("res://levels/peak_panic/act_2/peak_panic_2.tscn").instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), true, InputSource.new())
	MenuRoutes.launched_character_id = previous
	var err := "no cargó el acto" if not ok else _check_drawing(scene)
	scene.free()
	return true if err == "" else err


static func _find(root: Node, script: Script) -> Node:
	for n: Node in root.find_children("*", "", true, false):
		if n.get_script() == script:
			return n
	return null


func _check_drawing(scene: Node2D) -> String:
	var effects = _find(scene, EFFECTS)
	var view: LevelObjectsView = _find(scene, VIEW)
	if effects == null or view == null:
		return "faltan las vistas"
	if effects._direction(1433, 0, 0) == null:
		return "la nieve no tiene dibujo"
	view.culling = false
	view._put_part({"key": "a406", "handle": 1397, "layer": 1, "x": 0, "y": 0, "angle": 90.0, "alpha": 0.5}, true)
	var sprite: Sprite2D = view._entries["a406"].sprite
	if not is_equal_approx(sprite.rotation, -PI / 2.0) or not is_equal_approx(sprite.modulate.a, 0.5):
		return "giro %f, opacidad %f" % [sprite.rotation, sprite.modulate.a]
	return ""
