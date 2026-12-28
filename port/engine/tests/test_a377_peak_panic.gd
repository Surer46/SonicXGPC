extends RefCounted
## A377: los dos actos de Peak Panic cargan con los tres personajes, empiezan de
## pie en su inicio, cambian de agua en x = 14600 y de fondo con inside/outside.

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const VIEW := Vector2i(427, 240)

## Inicios en el port (altura de Sonic): acto -> personaje -> posición. Tails
## empieza donde Sonic también en el Acto 2 (defecto #524).
const STARTS := {
	ACT_1: {"sonic": Vector2i(410, 801), "tails": Vector2i(410, 801),
			"knuckles": Vector2i(778, 273)},
	ACT_2: {"sonic": Vector2i(29, 204), "tails": Vector2i(29, 204),
			"knuckles": Vector2i(14894, 5096)},
}


static func _open(path: String, character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


func test_cada_acto_empieza_de_pie_con_los_tres() -> Variant:
	var errors := ""
	for path: String in STARTS:
		for character: String in STARTS[path]:
			var scene := _open(path, character)
			if scene == null:
				errors += "%s no carga con %s; " % [path, character]
				continue
			var p: Player = scene.player
			# Los más bajos que Sonic pisan el mismo suelo.
			var want: Vector2i = STARTS[path][character] \
					+ Vector2i(0, C.SONIC_HEIGHT_RADIUS - p.height_radius)
			# En el Acto 2 Sonic ya empieza en la tabla (A502) y arranca solo: se mira
			# tras un solo tick.
			var ticks := 1 if path == ACT_2 and character == "sonic" else 120
			for i in ticks:
				scene.level.tick()
			var got := Vector2i(p.pixel_x(), p.pixel_y())
			if got != want or not p.grounded or p.dead:
				errors += "%s %s: %s (se espera %s) suelo=%s; " % [path.get_file(),
						character, got, want, p.grounded]
			_close(scene)
	return true if errors == "" else errors


func test_el_agua_del_acto_2_cambia_en_14600_en_los_dos_sentidos() -> Variant:
	var scene := _open(ACT_2, "sonic")
	if scene == null:
		return "no carga"
	var got: Array[int] = []
	for x: int in [29, 14700, 14600, 14500, 14600]:
		scene.player.set_pixel_position(x, 204)
		scene.level.tick()
		got.append(scene.level.water_level.level_y)
	_close(scene)
	var want: Array[int] = [7000, 5285, 5285, 7000, 7000]
	return true if got == want else "agua del acto 2: %s" % str(got)


func test_el_agua_del_acto_1_es_fija() -> Variant:
	var scene := _open(ACT_1, "sonic")
	if scene == null:
		return "no carga"
	scene.level.tick()
	var got: int = scene.level.water_level.level_y
	_close(scene)
	return true if got == 1648 else "agua del acto 1: %d" % got


## Pone al jugador en el primer disparador de ese tipo.
static func _touch(scene: Node2D, trigger_type: String) -> bool:
	for t in scene.level.triggers.triggers:
		if t.trigger_type != trigger_type:
			continue
		var center: Vector2i = t.rect.get_center()
		scene.player.set_pixel_position(center.x, center.y)
		scene.level.tick()
		return true
	return false


## Errores si las piezas dibujadas no son las del fondo pedido.
static func _wrong_pieces(px: LevelParallax, inside: bool) -> String:
	var errors := ""
	for object: String in ["hp1.1", "hp1.3", "Level_Parallax_Piece 1"]:
		var shown: bool = px.piece(object).sprite.visible
		if shown != (inside == object.begins_with("hp")):
			errors += "%s visible=%s con inside=%s; " % [object, shown, inside]
	return errors


func test_el_fondo_del_acto_2_cambia_al_tocar_inside_y_outside() -> Variant:
	var scene := _open(ACT_2, "sonic")
	if scene == null:
		return "no carga"
	var px := LevelParallax.new()
	var errors := ""
	if not px.build(scene.level.layout_path, scene.level.frame_index):
		errors = "sin parallax; "
	for type: String in ["bg_inside", "bg_outside", "bg_outside_2", "bg_outside"]:
		if not _touch(scene, type):
			errors += "sin %s; " % type
			continue
		# "outside 2" pone el interior (#2578).
		var inside := type != "bg_outside"
		var state: int = scene.level.triggers.background_state
		if state != (BG.INSIDE if inside else BG.OUTSIDE):
			errors += "%s: estado %d; " % [type, state]
		px.step(scene.level)
		errors += _wrong_pieces(px, inside)
	px.free()
	_close(scene)
	return true if errors == "" else errors


## En el Acto 1 los disparadores están fuera del mapa (como en el original): se
## fija el estado a mano para comprobar el perfil.
func test_el_perfil_del_acto_1_muestra_cada_fondo() -> Variant:
	var scene := _open(ACT_1, "sonic")
	if scene == null:
		return "no carga"
	var px := LevelParallax.new()
	var errors := ""
	if not px.build(scene.level.layout_path, scene.level.frame_index):
		errors = "sin parallax; "
	for state: int in [BG.INSIDE, BG.OUTSIDE]:
		scene.level.triggers.resume_background(state)
		px.step(scene.level)
		errors += _wrong_pieces(px, state == BG.INSIDE)
		# #2403/#2404 no nombran la pieza 4: se ve siempre.
		if not px.piece("Level_Parallax_Piece 4").sprite.visible:
			errors += "pieza 4 oculta en el estado %d; " % state
	px.free()
	_close(scene)
	return true if errors == "" else errors


## Los tres Backdrops de "Object Composition Layer" del Acto 2 se dibujan en su
## sitio (esquina = x, y) y por encima de la capa High.
func test_el_decorado_de_la_capa_de_composicion_se_dibuja() -> Variant:
	var decor := LevelDecor.new()
	if not decor.build("res://assets/peak_panic/layout/act2.json"):
		decor.free()
		return "no arma el decorado"
	var got: Array[Vector2] = []
	var above := false
	if decor.layer_nodes.has(4):
		var layer: Node2D = decor.layer_nodes[4]
		above = layer.z_index > decor.layer_nodes[3].z_index
		for s: Sprite2D in layer.get_children():
			got.append(s.position)
	decor.free()
	var want: Array[Vector2] = [Vector2(28406, 4757), Vector2(27878, 4442),
			Vector2(27979, 4757)]
	if got != want or not above:
		return "capa de composición: %s encima=%s" % [got, above]
	return true


func test_sigue_a_final_fall_y_encadena_sus_actos() -> Variant:
	if not ActCatalog.scene_exists(ACT_1) or not ActCatalog.scene_exists(ACT_2):
		return "faltan las escenas"
	var next := ActCatalog.next_act_scene(FF2)
	if next != ACT_1:
		return "tras Final Fall 2 sigue %s" % next
	if ActCatalog.next_act_scene(ACT_1) != ACT_2:
		return "tras el Acto 1 sigue %s" % ActCatalog.next_act_scene(ACT_1)
	for zone in ActCatalog.ZONES:
		if zone["id"] == "peak_panic":
			var scenes: Array = zone["actos"].map(func(a: Dictionary) -> String: return a["escena"])
			if bool(zone.get("en_desarrollo", false)) or scenes != [ACT_1, ACT_2]:
				return "catálogo de Peak Panic: %s" % str(zone)
	return true
