extends RefCounted
## A188: en la escena de Eggman de Final Fall 2 la nave entra desde fuera de la
## vista y la cámara no se mueve aunque Sonic mire arriba.

const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const WIDTHS: Array[int] = [320, 427, 520, 576]
const SHIP_KEY := "zscene_eggman chase big#0"
## [velocidad en x, velocidad en y (0 = por el suelo), bias de cámara al llegar]:
## el último llega recién levantado de agacharse, con la vista aún baja.
const ARRIVALS := [
	[2 * 256, 0, 0], [6 * 256, -1664, 0], [14 * 256, 0, 0], [2 * 256, 0, -88],
]
const START := Vector2i(1150, 850)

## Cajas de píxeles opacos de la nave, indexadas por ruta de PNG. Cada PNG se
## lee una sola vez.
static var _ship_box_cache: Dictionary = {}
## Errores al leer la caja (ruta vacía o PNG ilegible); el test los añade a su
## lista para fallar con la ruta en el mensaje.
static var _ship_box_errors: Array[String] = []


## Arriba sostenido, como un jugador que quiere mirar.
class _Up:
	extends InputSource

	func poll() -> InputState:
		var s := InputState.new()
		s.up = true
		return s


static func _scene(width: int, arrival: Array) -> Node:
	var s: Node = SCENE_2.instantiate()
	s.setup(Vector2i(width, 240), true, ReplayInput.new())
	var lv: Level = s.level
	var p: Player = s.player
	var y := START.y
	while y < lv.collision_map.height_px - 1 and not lv.collision_map.is_solid_at(START.x, y):
		y += 1
	p.set_pixel_position(START.x, y - p.height_radius - 1)
	p.xsp = arrival[0]
	p.gsp = arrival[0]
	p.ysp = arrival[1]
	p.grounded = arrival[1] == 0
	lv.camera.reset_to_target()
	p.camera_bias_offset = arrival[2]
	return s


static func _tick(s: Node) -> void:
	s.player.invulnerable_time = 100
	s.level.tick()


## Caja en el mundo de los píxeles opacos de la nave dibujada (vacía si no se ve).
## La caja se lee del archivo PNG, no de la textura: en modo --headless el
## dibujante falso de Godot a veces no crea la textura y la imagen sale vacía.
static func _ship_box(s: Node) -> Rect2:
	var sprite: Sprite2D = s.objects_view.sprite_of(SHIP_KEY)
	if sprite == null or not sprite.visible or sprite.texture == null:
		return Rect2()
	var ruta: String = sprite.texture.resource_path
	if ruta == "":
		var msg := "test_a188: _ship_box: textura de %s sin ruta de recurso" % [SHIP_KEY]
		push_error(msg)
		if not _ship_box_errors.has(msg):
			_ship_box_errors.append(msg)
		return Rect2()
	var cached: Variant = _ship_box_cache.get(ruta, null)
	var used: Rect2
	if cached == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(ruta))
		if img == null:
			var msg := "test_a188: _ship_box: no se pudo cargar el PNG %s" % [ruta]
			push_error(msg)
			if not _ship_box_errors.has(msg):
				_ship_box_errors.append(msg)
			return Rect2()
		used = img.get_used_rect()
		_ship_box_cache[ruta] = used
	else:
		used = cached
	var box := Rect2(used)
	box.position += sprite.get_rect().position
	return sprite.transform * box


static func _view(s: Node) -> Rect2:
	var camera: PixelCamera = s.level.camera
	return Rect2(Vector2(camera.cam_x, camera.view_y()), Vector2(camera.screen_size()))


func test_la_nave_entra_desde_fuera() -> Variant:
	var errors: Array = []
	for width: int in WIDTHS:
		for arrival: Array in ARRIVALS:
			var s := _scene(width, arrival)
			var sc: FinalFallAct2Scenes = s.level.zone_scenes
			var where := "ancho %d llegada %s" % [width, arrival]
			var first_y := 0
			var last_y := 0
			var moved := false
			var entered := false
			for i in 200:
				_tick(s)
				if not sc.egg_flag0:
					continue
				var box := _ship_box(s)
				if box.has_area():
					@warning_ignore("integer_division")
					var y := sc.egg_y40 / sc.SCALE
					if first_y == 0:
						first_y = y
						last_y = y
					elif sc.egg_a <= 61:
						if y >= last_y:
							errors.append("%s: la subida se detiene en %d" % [where, sc.egg_a])
						last_y = y
					moved = moved or y < first_y
					if box.intersects(_view(s)):
						entered = true
						if not moved:
							errors.append("%s: parada dentro de la vista en %d" % [where, sc.egg_a])
							break
				elif first_y != 0:
					errors.append("%s: deja de verse en %d" % [where, sc.egg_a])
					break
				if sc.egg_a >= 100:
					break
			if not entered:
				errors.append("%s: la nave no llega a entrar" % where)
			s.free()
	if not _ship_box_errors.is_empty():
		errors.append_array(_ship_box_errors)
		_ship_box_errors.clear()
	return true if errors.is_empty() else "; ".join(errors)


## Desde el tick 61 la nave va como antes de A188 (#2140, #2141, #2146).
func test_desde_el_tick_61_como_el_original() -> Variant:
	var p := Player.new()
	p.set_pixel_position(1170, 900)
	p.grounded = true
	var sc := FinalFallAct2Scenes.new()
	var y40 := 1271 * 40
	var vy40 := 0
	var error := ""
	for a in range(1, 681):
		sc.step(null, [p], Rect2i(1000, 700, 320, 240))
		y40 += vy40
		if a > 60 and a <= 95:
			vy40 = -160
		if a < 360 and vy40 < 0:
			vy40 += 8
		if a > 360 and vy40 > -160:
			vy40 -= 4
		if a >= 61 and (sc.egg_y40 != y40 or not sc.egg_visible):
			error = "tick %d: y40=%d, esperado %d" % [a, sc.egg_y40, y40]
			break
	p.free()
	return true if error.is_empty() else error


func test_la_camara_no_se_mueve_en_la_escena() -> Variant:
	var s := _scene(520, [6 * 256, 0, 40])
	var p: Player = s.player
	var camera: PixelCamera = s.level.camera
	var sc: FinalFallAct2Scenes = s.level.zone_scenes
	var errors: Array = []
	var height := 0
	var looked := false
	for i in 400:
		_tick(s)
		if not sc.egg_flag0:
			continue
		if sc.egg_a == 100:
			height = camera.view_y()
		if sc.egg_a > 100 and sc.egg_a <= 340:
			if camera.view_y() != height or p.camera_bias_offset != 0:
				errors.append("tick %d: cámara %d (era %d), bias %d" % [
					sc.egg_a, camera.view_y(), height, p.camera_bias_offset])
				break
			looked = looked or p.last_input.up
		if sc.egg_a == 345:
			break
	if not looked or height == 0:
		errors.append("Sonic no llega a mirar arriba en la escena")
	if not p.look_moves_camera:
		errors.append("la mirada no se restaura al terminar")
	p.input_source = _Up.new()
	for i in 200:
		_tick(s)
	if p.camera_bias_offset <= 0 or camera.view_y() >= height:
		errors.append("tras la escena no mueve la cámara: bias=%d y=%d" % [p.camera_bias_offset, camera.view_y()])
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


## Morir, reiniciar desde el punto de control o salir del nivel a mitad de la
## mirada la deja como siempre.
func test_la_mirada_se_restaura_al_cortar_la_escena() -> Variant:
	var errors: Array = []
	for cut: String in ["morir", "reiniciar", "salir"]:
		var s := _scene(520, ARRIVALS[0])
		var lv: Level = s.level
		var p: Player = s.player
		for i in 200:
			_tick(s)
		if p.look_moves_camera:
			errors.append("%s: la escena no apaga la mirada" % cut)
		match cut:
			"morir":
				PlayerHealth.kill(p)
				_tick(s)
			"reiniciar":
				var cp := LampPost.Checkpoint.new()
				cp.x = 2000
				cp.y = 800
				lv.checkpoints[p.get_instance_id()] = cp
				lv.restart_from_checkpoint(p)
			"salir":
				lv.remove_player(p)
		if not p.look_moves_camera:
			errors.append("%s: la mirada sigue apagada" % cut)
		if cut == "salir":
			p.free()
		s.free()
	return true if errors.is_empty() else "; ".join(errors)
