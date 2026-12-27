extends RefCounted
## A385: la rueda giratoria está dibujada entera desde que entra por el borde de la
## pantalla, en cualquier ancho y esté donde esté el jugador.

const SCENES := [
	preload("res://levels/final_fall/act_1/final_fall_1.tscn"),
	preload("res://levels/final_fall/act_2/final_fall_2.tscn"),
]
const VIEWS: Array[Vector2i] = [Vector2i(320, 240), Vector2i(427, 240), Vector2i(520, 240), Vector2i(576, 240)]
const HANDLE_BAR := 253
const BAR_REACH := PhysicsConstants.ROTATE_HANG_RADIUS + 8


func test_entera_al_entrar_por_los_bordes() -> Variant:
	for scene: PackedScene in SCENES:
		for view in VIEWS:
			var sc: Node2D = scene.instantiate()
			sc.setup(view, true, ReplayInput.new())
			var error := _check_edges(sc, view)
			sc.free()
			if error != "":
				return "%s %s: %s" % [scene.resource_path.get_file(), view, error]
	return true


func _check_edges(sc: Node2D, view: Vector2i) -> String:
	var lv: Level = sc.level
	if lv.wheels.is_empty():
		return "el acto no tiene ruedas"
	var top: int = lv.camera.view_y() - lv.camera.cam_y
	for w: RotateWheel in lv.wheels:
		lv.camera.cam_y = w.center.y - view.y / 2 - top
		for screen_x: int in [-BAR_REACH, 0, view.x, view.x + BAR_REACH]:
			lv.camera.cam_x = w.center.x - screen_x
			sc.objects_view.tick()
			var bars := 0
			for fx: Variant in sc.objects_view.effects.of_handle(HANDLE_BAR):
				if (fx.sprite as Sprite2D).position.distance_to(w.center) < 2.0 * BAR_REACH:
					bars += 1
			if bars != PhysicsConstants.ROTATE_ARMS:
				return "rueda %s en x = %d de la pantalla: %d brazos" % [w.center, screen_x, bars]
	return ""
