extends RefCounted
## A580: partículas originales al recoger orbes y objetos en las fases de bonus
## (B1 #30-#38, #75-#95), sección común 'hud' en stages.json y sin crear nodos
## ni cargar imágenes después de abrir la fase.

const SCENE := "res://levels/bonus_stages/bonus_stage.tscn"
const VIEW := Vector2i(427, 240)
const BLUE_PARTICLES := ["6792.png", "6795.png", "6796.png"]
const GREEN_PARTICLES := ["6791.png", "6794.png", "6797.png"]
const RED_PARTICLES := ["6813.png", "6814.png", "6815.png"]
const LABEL_IMAGE := "7570.png"
const LIFE_TICKS := PhysicsConstants.BONUS_FADE_END / PhysicsConstants.BONUS_ORB_PARTICLE_FADE


static func _stage(number: int) -> BonusStage:
	var stage: BonusStage = (load(SCENE) as PackedScene).instantiate()
	stage.setup(number, PhysicsConstants.CHARACTER_SONIC, VIEW, InputSource.new())
	return stage


static func _close(stage: BonusStage) -> void:
	stage.audio.stop()
	stage.free()


static func _place(stage: BonusStage, at: Vector2i) -> void:
	stage.run.flight.x_sub = at.x * PhysicsConstants.SUBPIXELS_PER_PIXEL
	stage.run.flight.y_sub = at.y * PhysicsConstants.SUBPIXELS_PER_PIXEL


static func _stages_doc() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(BonusRun.STAGES_PATH))


static func _find_item(phase: Dictionary, kind: String) -> Vector2i:
	var objects: Array = phase["objects"]
	var best := Vector2i.ZERO
	var best_dist := -1.0
	for entry: Dictionary in objects:
		if entry["kind"] != kind:
			continue
		var at := Vector2i(int(entry["x"]), int(entry["y"]))
		var nearest := INF
		for other: Dictionary in objects:
			if other == entry or other["kind"] == "decor" or other["kind"] == "hoop":
				continue
			nearest = minf(nearest, Vector2(at).distance_to(Vector2(other["x"], other["y"])))
		if nearest > best_dist:
			best_dist = nearest
			best = at
	return best


static func _file(sprite: Sprite2D) -> String:
	return sprite.texture.resource_path.get_file() if sprite.texture != null else ""


static func _matching_effects(stage: BonusStage, files: Array) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for sprite in stage.view.effect_nodes():
		if sprite.visible and _file(sprite) in files:
			out.append(sprite)
	return out


static func _nodes(stage: BonusStage) -> int:
	return stage.find_children("*", "", true, false).size()


func _check_orb_particles(kind: String, files: Array, check_label := false) -> String:
	var phase: Dictionary = _stages_doc()["phases"][0]
	var at := _find_item(phase, kind)
	if at == Vector2i.ZERO:
		return "no se encontró %s" % kind
	var stage := _stage(1)
	var nodes_before := _nodes(stage)
	var loaded_before := stage.images_loaded
	stage.run.flight.speed = 0
	_place(stage, at)
	stage.step()

	var born := _matching_effects(stage, files)
	var born_count := born.size()
	var bad_scale := false
	var start_positions: Array[Vector2] = []
	for sprite in born:
		if sprite.scale != Vector2.ONE:
			bad_scale = true
		start_positions.append(sprite.position)
	var labels_born := _matching_effects(stage, [LABEL_IMAGE]).size() if check_label else 0

	# Tras el primer stage.step(), age ya vale 1; el último tick visible es age = LIFE_TICKS - 1.
	for i in range(2, LIFE_TICKS):
		stage.step()
	var alive_before_end := _matching_effects(stage, files)
	var moved := 0
	var faded_alpha := 0
	for sprite in alive_before_end:
		if sprite.modulate.a < 1.0:
			faded_alpha += 1
		if not start_positions.has(sprite.position):
			moved += 1
	var alive_count := alive_before_end.size()

	# En el tick LIFE_TICKS (age * 4 == 128 >= 128) deben desaparecer.
	stage.step()
	var left_at_end := _matching_effects(stage, files).size()
	var nodes_after := _nodes(stage)
	var loaded_after := stage.images_loaded
	_close(stage)

	if born_count != PhysicsConstants.BONUS_ORB_PARTICLES:
		return "%s: partículas %d, esperadas %d" % [kind, born_count, PhysicsConstants.BONUS_ORB_PARTICLES]
	if bad_scale:
		return "%s: escala distinta de 1" % kind
	if check_label and labels_born != 1:
		return "%s: rótulo Active 13 = %d" % [kind, labels_born]
	if alive_count != PhysicsConstants.BONUS_ORB_PARTICLES:
		return "%s: antes de terminar quedan %d" % [kind, alive_count]
	if moved == 0 or faded_alpha != PhysicsConstants.BONUS_ORB_PARTICLES:
		return "%s: movidas=%d desvanecidas=%d" % [kind, moved, faded_alpha]
	if left_at_end != 0:
		return "%s: tras %d ticks quedan %d" % [kind, LIFE_TICKS, left_at_end]
	if nodes_after != nodes_before or loaded_after != loaded_before:
		return "%s: nodos %d->%d cargas %d->%d" % [kind, nodes_before, nodes_after, loaded_before, loaded_after]
	return ""


func test_orbe_azul_suelta_particulas_originales() -> Variant:
	var err := _check_orb_particles("blue_orb", BLUE_PARTICLES)
	return true if err == "" else err


func test_orbe_verde_suelta_particulas_y_rotulo() -> Variant:
	var err := _check_orb_particles("green_orb", GREEN_PARTICLES, true)
	return true if err == "" else err


func test_orbe_rojo_suelta_cinco_particulas_originales() -> Variant:
	var err := _check_orb_particles("red_orb", RED_PARTICLES)
	return true if err == "" else err


func test_hud_comun_en_stages_json() -> Variant:
	var doc := _stages_doc()
	if not doc.has("hud"):
		return "falta sección 'hud' en stages.json"
	var hud: Dictionary = doc["hud"]
	var required := [
		"Active 10", "Active 68", "Active 76", "Active 80",
		"Active 133", "Active 134", "Active 135", "Active 137",
		"Active 137#5335", "finalmaskseconds 2", "finalmaskmilli 2",
		"blueorbs", "bonusscore", "linkchain", "Ring Flash 2",
	]
	for key: String in required:
		if not hud.has(key):
			return "falta %s en hud" % key
	if hud["finalmaskmilli 2"]["wide_position"]["x"] \
			!= hud["finalmaskmilli 2"]["position"]["x"] + 55:
		return "finalmaskmilli 2 wide_position incorrecta"
	if hud["finalmaskseconds 2"]["wide_position"]["x"] \
			!= hud["finalmaskseconds 2"]["position"]["x"] + 55:
		return "finalmaskseconds 2 wide_position incorrecta"
	if hud["finalmaskseconds 2"]["images"].size() < 10:
		return "finalmaskseconds 2 sin dígitos"
	if hud["Active 76"]["wide_position"] != {"x": 396.0, "y": 23.0}:
		return "Active 76 wide_position=%s" % hud["Active 76"]["wide_position"]
	return true
