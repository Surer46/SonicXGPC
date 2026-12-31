extends RefCounted
## A578: la fase de bonus se ve: escena, personaje, objetos, aros, fondo, cámara
## y sonido. Guía: docs/eventos/bonus-stages.md, §2.5, §3.1, §4.1 y §5.

const SCENE := "res://levels/bonus_stages/bonus_stage.tscn"
const VIEW := Vector2i(427, 240)
const WIDE := Vector2i(533, 240)
const PLAYER_IMAGES := {
	PhysicsConstants.CHARACTER_SONIC: ["8872.png", "1220.png"],
	PhysicsConstants.CHARACTER_TAILS: ["7696.png", "7697.png"],
	PhysicsConstants.CHARACTER_KNUCKLES: ["758.png", "605.png"],
}
const BLUE_ORB_IMAGE := "907.png"


class Script_ extends InputSource:
	var tick := 0

	func poll() -> InputState:
		tick += 1
		var turn := (tick / 40) % 4
		return InputState.make(turn == 1, turn == 3, false, turn == 2,
				tick % 50 == 0, tick % 50 == 0)


static func _stage(number: int, character: int, source: InputSource = null,
		view := VIEW) -> BonusStage:
	var stage: BonusStage = (load(SCENE) as PackedScene).instantiate()
	stage.setup(number, character, view,
			source if source != null else InputSource.new())
	return stage


static func _close(stage: BonusStage) -> void:
	stage.audio.stop()
	stage.free()


static func _place(stage: BonusStage, at: Vector2i) -> void:
	stage.run.flight.x_sub = at.x * PhysicsConstants.SUBPIXELS_PER_PIXEL
	stage.run.flight.y_sub = at.y * PhysicsConstants.SUBPIXELS_PER_PIXEL


static func _phase(number: int) -> Dictionary:
	var stages: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(BonusRun.STAGES_PATH))
	return stages["phases"][number - 1]


static func _file(sprite: Sprite2D) -> String:
	return sprite.texture.resource_path.get_file() if sprite.texture != null else ""


static func _nodes(stage: BonusStage) -> int:
	return stage.find_children("*", "", true, false).size()


## Visible a escala normal, con esa imagen y anclado en 'at'.
static func _drawn(sprites: Array[Sprite2D], file: String, at: Vector2i) -> bool:
	for sprite in sprites:
		if sprite.visible and sprite.scale == Vector2.ONE and _file(sprite) == file \
				and sprite.position == Vector2(at):
			return true
	return false


func test_las_siete_fases_abren_con_los_tres_personajes() -> Variant:
	for number in range(1, 8):
		for character: int in PLAYER_IMAGES:
			var stage := _stage(number, character, Script_.new())
			var nodes := _nodes(stage)
			for i in 300:
				stage.step()
			var player := stage.view.player
			var problem := ""
			if not player.visible or not _file(player) in PLAYER_IMAGES[character] \
					and stage.run.flight.anim == BonusFlight.ANIM_FLY:
				problem = "personaje %s" % _file(player)
			elif player.position != Vector2(stage.run.flight.position_px()):
				problem = "personaje en %s" % player.position
			elif _nodes(stage) != nodes:
				problem = "nodos %d -> %d" % [nodes, _nodes(stage)]
			_close(stage)
			if problem != "":
				return "fase %d, personaje %d: %s" % [number, character, problem]
	return true


func test_recorrer_la_fase_no_crea_nodos_ni_carga_imagenes() -> Variant:
	var cap := 0
	for number in [4, 6]:
		var stage := _stage(number, PhysicsConstants.CHARACTER_SONIC, null, WIDE)
		var nodes := _nodes(stage)
		var loaded := stage.images_loaded
		var area := stage.run.flight.area
		var most := 0
		for y in range(area.position.y - 200, area.end.y + 200, 90):
			for x in range(area.position.x - 300, area.end.x + 300, 130):
				_place(stage, Vector2i(x, y))
				stage.sync()
				var shown := 0
				for sprite in stage.view.item_nodes():
					shown += int(sprite.visible)
				most = maxi(most, shown)
		var problem := ""
		if _nodes(stage) != nodes:
			problem = "nodos %d -> %d" % [nodes, _nodes(stage)]
		elif stage.images_loaded != loaded:
			problem = "cargas %d -> %d" % [loaded, stage.images_loaded]
		elif stage.view.dropped != 0 or most == 0 or most > BonusView.ITEM_POOL:
			problem = "visibles %d, sin nodo %d" % [most, stage.view.dropped]
		elif cap != 0 and nodes != cap:
			problem = "cada fase tiene un tope distinto: %d y %d" % [cap, nodes]
		cap = nodes
		_close(stage)
		if problem != "":
			return "fase %d: %s" % [number, problem]
	return true


## Un orbe azul sin rojos cerca, para recogerlo sin acabar la partida.
static func _lonely_blue_orb(number: int) -> Vector2i:
	var objects: Array = _phase(number)["objects"]
	for entry: Dictionary in objects:
		if entry["kind"] != "blue_orb":
			continue
		var at := Vector2i(int(entry["x"]), int(entry["y"]))
		var clear := true
		for other: Dictionary in objects:
			if other["kind"] == "red_orb" and Vector2(at).distance_to(
					Vector2(other["x"], other["y"])) < 48:
				clear = false
		if clear:
			return at
	return Vector2i.ZERO


func test_un_orbe_recogido_deja_de_verse_y_suelta_particulas() -> Variant:
	var stage := _stage(1, PhysicsConstants.CHARACTER_SONIC)
	var at := _lonely_blue_orb(1)
	stage.run.flight.speed = 0
	_place(stage, at + Vector2i(60, 0))
	stage.sync()
	var before := _drawn(stage.view.item_nodes(), BLUE_ORB_IMAGE, at)
	_place(stage, at)
	stage.step()
	var after := _drawn(stage.view.item_nodes(), BLUE_ORB_IMAGE, at)
	var particles := 0
	for sprite in stage.view.effect_nodes():
		if sprite.visible and sprite.scale == Vector2.ONE \
				and _file(sprite) in ["6792.png", "6795.png", "6796.png"]:
			particles += 1
	for i in 40:
		stage.step()
	var left := 0
	for sprite in stage.view.effect_nodes():
		if sprite.visible and _file(sprite) in ["6792.png", "6795.png", "6796.png"]:
			left += 1
	var sounds := stage.audio.played.duplicate()
	_close(stage)
	if not before or after:
		return "orbe antes=%s después=%s" % [before, after]
	if particles < PhysicsConstants.BONUS_ORB_PARTICLES or left != 0:
		return "partículas %d, quedan %d" % [particles, left]
	if sounds.find("S3K_6B") < 0 or sounds[0] != BonusAudio.MUSIC:
		return "sonidos %s" % [sounds]
	return true


func test_el_fondo_cubre_la_vista_ancha_con_las_capas_hp() -> Variant:
	for number in range(1, 8):
		var stage := _stage(number, PhysicsConstants.CHARACTER_SONIC, null, WIDE)
		_place(stage, Vector2i(3000, 1000))
		stage.sync()
		var layers := stage.background.layer_nodes()
		var expected: Array = []
		for layer: Dictionary in _phase(number)["background"]["layers"]:
			if str(layer["object"]).begins_with("hp"):
				expected.append("%d.png" % int(layer["image"]))
		var files: Array = []
		var problem := ""
		for sprite in layers:
			files.append(_file(sprite))
			if sprite.scale != Vector2.ONE or sprite.flip_h \
					or sprite.region_rect.size != Vector2(WIDE) \
					or sprite.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED:
				problem = "no cubre repitiendo: %s" % sprite.region_rect
		if files != expected:
			problem = "capas %s, esperadas %s" % [files, expected]
		var x0 := layers[0].region_rect.position.x
		var x1 := layers[2].region_rect.position.x
		_place(stage, Vector2i(3100, 1000))
		stage.sync()
		var far := layers[0].region_rect.position.x - x0
		var near := layers[2].region_rect.position.x - x1
		if problem == "" and (absf(far - 10) > 1 or absf(near - 30) > 1):
			problem = "paralaje %s y %s" % [far, near]
		_close(stage)
		if problem != "":
			return "fase %d: %s" % [number, problem]
	return true


func test_la_camara_adelanta_desplaza_y_se_queda_dentro() -> Variant:
	var stage := _stage(1, PhysicsConstants.CHARACTER_SONIC)
	var flight := stage.run.flight
	var camera := stage.camera
	_place(stage, Vector2i(3000, 900))
	flight.speed = 600
	for i in 80:
		camera.step()
	var right := camera.top_left()
	flight.angle_units = flight.angle_units_for(90)
	for i in 80:
		camera.step()
	var down := camera.top_left()
	_place(stage, Vector2i(10, 900))
	var edge := camera.top_left()
	var node := Node2D.new()
	node.position = Vector2(2000, 700)
	camera.target = node
	var followed := camera.top_left()
	node.free()
	_close(stage)
	var lead := PhysicsConstants.BONUS_CAMERA_LEAD_MAX_PX
	if right != Vector2i(3000 + lead, 900) - VIEW / 2:
		return "adelanto %s" % right
	if down != Vector2i(3000, 900 + PhysicsConstants.BONUS_CAMERA_VERTICAL_PX) - VIEW / 2:
		return "vertical %s" % down
	if edge.x != 0:
		return "se sale del frame: %s" % edge
	if followed != Vector2i(2000, 700) - VIEW / 2:
		return "target libre %s" % followed
	return true


func test_aros_con_diez_cuentas_delante_y_detras() -> Variant:
	var stage := _stage(1, PhysicsConstants.CHARACTER_SONIC)
	var hoop := stage.run.hoops[0]
	_place(stage, hoop.center + Vector2i(120, 0))
	stage.sync()
	var front := 0
	var back := 0
	for sprite in stage.view.bead_nodes():
		if sprite.visible and Vector2(hoop.center).distance_to(sprite.position) <= 52:
			front += int(sprite.z_index > stage.view.player.z_index)
			back += int(sprite.z_index < stage.view.player.z_index)
	hoop.collected = true
	hoop.fade = 64
	stage.sync()
	var marked := 0
	for sprite in stage.view.bead_nodes():
		if sprite.visible and sprite.z_index > stage.view.player.z_index \
				and is_equal_approx(sprite.modulate.a, 0.5):
			marked += 1
	hoop.gone = true
	stage.sync()
	var left := 0
	for sprite in stage.view.bead_nodes():
		if sprite.visible and Vector2(hoop.center).distance_to(sprite.position) <= 52:
			left += 1
	_close(stage)
	if front + back != 10 or front < 3 or back < 3:
		return "cuentas delante %d, detrás %d" % [front, back]
	if marked != 10 or left != 0:
		return "recogido %d, tras desvanecerse %d" % [marked, left]
	return true


func test_el_lanzamiento_escala_y_pasa_delante_y_detras() -> Variant:
	var stage := _stage(1, PhysicsConstants.CHARACTER_SONIC)
	var launch := stage.run.launch
	launch.active = true
	launch.scale = 1.5
	stage.sync()
	var player := stage.view.player
	var above := [player.scale.x, player.z_index]
	launch.scale = 0.5
	stage.sync()
	var below := [player.scale.x, player.z_index]
	_close(stage)
	if above != [1.5, BonusView.Z_PLAYER_ABOVE] or below != [0.5, BonusView.Z_BEHIND]:
		return "delante %s, detrás %s" % [above, below]
	return true


func test_aviso_de_fuera_y_chispas() -> Variant:
	var stage := _stage(1, PhysicsConstants.CHARACTER_SONIC)
	var area := stage.run.flight.area
	stage.run.flight.speed = 0
	_place(stage, Vector2i(area.position.x + 500, area.position.y - 100))
	stage.run.flight.ticks = PhysicsConstants.BONUS_AREA_WARNING_TICKS - 20
	for i in 10:
		stage.step()
	var early := stage.view.arrow.visible
	for i in 40:
		stage.step()
	var arrow := stage.view.arrow
	var shown := arrow.visible and stage.view.notice.visible and arrow.modulate.a == 1.0
	# Fuera por arriba: la flecha apunta abajo (dirección 24 de Fusion).
	var arrow_file := _file(arrow)
	var on_top: bool = (arrow.get_parent() as Node2D).z_index > BonusView.Z_PLAYER_ABOVE
	_place(stage, Vector2i(area.position.x + 500, area.position.y + 100))
	for i in 20:
		stage.step()
	var hidden := not arrow.visible and not stage.view.notice.visible
	var still := _sparkles(stage)
	stage.run.flight.speed = 500
	for i in 60:
		stage.step()
	var moving := _sparkles(stage)
	_close(stage)
	if early or not shown or not hidden:
		return "aviso antes=%s fuera=%s dentro=%s" % [early, shown, hidden]
	if not on_top:
		return "el aviso queda debajo de la fase"
	if arrow_file != "7003.png":
		return "flecha %s" % arrow_file
	if still != 0 or moving < 5:
		return "chispas quieto %d, en marcha %d" % [still, moving]
	return true


static func _sparkles(stage: BonusStage) -> int:
	var count := 0
	for sprite in stage.view.effect_nodes():
		if sprite.visible and _file(sprite) in ["1685.png", "1686.png", "1688.png"] \
				and sprite.material != null:
			count += 1
	return count


func test_tintas_y_parpadeo_del_peligro() -> Variant:
	var stage := _stage(1, PhysicsConstants.CHARACTER_SONIC)
	# Un 'Active 71' (tinta OR) y un orbe rojo (normal).
	var decor := Vector2i.ZERO
	for entry: Dictionary in _phase(1)["objects"]:
		if entry["object"] == "Active 71":
			decor = Vector2i(int(entry["x"]), int(entry["y"]))
	_place(stage, decor)
	stage.sync()
	var additive := 0
	var normal := 0
	for sprite in stage.view.item_nodes():
		if not sprite.visible:
			continue
		if sprite.position == Vector2(decor):
			additive += int(sprite.material != null)
		elif _file(sprite) in ["907.png", "6812.png", "2718.png"]:
			normal += int(sprite.material != null)
	stage.run.items.blink_ticks = 7
	stage.sync()
	var off := stage.view.player.visible
	stage.run.items.blink_ticks = 13
	stage.sync()
	var on := stage.view.player.visible
	_close(stage)
	if additive != 1 or normal != 0:
		return "tintas: decorado %d, orbes aditivos %d" % [additive, normal]
	if off or not on:
		return "parpadeo %s %s" % [off, on]
	return true


func test_la_escena_reemite_el_final() -> Variant:
	var stage := _stage(2, PhysicsConstants.CHARACTER_TAILS)
	var results: Array = []
	stage.finished.connect(func(result: Dictionary) -> void: results.append(result))
	var red := Vector2i.ZERO
	for entry: Dictionary in _phase(2)["objects"]:
		if entry["kind"] == "red_orb":
			red = Vector2i(int(entry["x"]), int(entry["y"]))
			break
	stage.run.flight.speed = 0
	_place(stage, red)
	for i in 400:
		stage.step()
	var sounds := stage.audio.played.duplicate()
	_close(stage)
	if results.size() != 1 or results[0]["won"] or results[0]["reason"] != BonusRun.END_RED_ORB:
		return "finales %s" % [results]
	if not sounds.has("S3K_6A"):
		return "sonidos %s" % [sounds]
	return true
