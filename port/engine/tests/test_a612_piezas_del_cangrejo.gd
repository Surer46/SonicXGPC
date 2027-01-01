extends RefCounted
## A612: el casco, las tenazas y las bolas del cangrejo de Fang van detrás del
## puente y de la nieve de los lados; las bolas cuelgan de las tenazas y los restos
## salen de ellas.

const C := preload("res://engine/physics_constants.gd")
const T := preload("res://engine/tests/test_a610_fang_obligatorio.gd")
const VIEW := Vector2i(427, 240)
const START := Vector2i(20915, 4761)
const BRIDGE: Array[int] = [2187, 2188]
const SIDE_SNOW: Array[int] = [2384, 2385]
## De atrás hacia delante; los dos de cada grupo no se ordenan entre sí.
const ORDER := [["pp_fang2_ball_l", "pp_fang2_ball_r"], ["pp_fang2_body"],
	["pp_fang2_lclaw_l", "pp_fang2_rclaw_r"], ["pp_fang2_rclaw_l", "pp_fang2_lclaw_r"]]


static func _open() -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "knuckles"
	var scene: Node2D = (load(T.ACT_2) as PackedScene).instantiate()
	scene.setup(VIEW, true, T.Pad.new())
	MenuRoutes.launched_character_id = previous
	scene.flush_staged_setup()
	return scene


static func _enter(level: Level) -> void:
	var p := T._place(level, START)
	p.grounded = true
	p.gsp = 0x300


static func _step(scene: Node2D) -> void:
	T._run(scene.level, 1)
	scene.objects_view.tick()


## Clave de orden en pantalla: z efectiva y, a igual z, el camino en el árbol.
static func _screen_key(node: CanvasItem, scene: Node) -> Array:
	var z := 0
	var at: CanvasItem = node
	while at != null:
		z += at.z_index
		at = at.get_parent() as CanvasItem if at.z_as_relative else null
	var path: Array = []
	var n: Node = node
	while n != scene:
		path.push_front(n.get_index())
		n = n.get_parent()
	return [z] + path


static func _below(a: CanvasItem, b: CanvasItem, scene: Node) -> bool:
	var ka := _screen_key(a, scene)
	var kb := _screen_key(b, scene)
	for i in mini(ka.size(), kb.size()):
		if ka[i] != kb[i]:
			return ka[i] < kb[i]
	return ka.size() < kb.size()


static func _decor_pieces(scene: Node2D, orders: Array[int]) -> Array:
	var out: Array = []
	for node: Node in scene.decor.layer_nodes.values():
		for s: Node in node.get_children():
			if s is Sprite2D and int(s.get_meta("draw_order", -1)) in orders:
				out.append(s)
	return out


static func _order_error(scene: Node2D) -> String:
	var view: LevelObjectsView = scene.objects_view
	var groups: Array = []
	for keys: Array in ORDER:
		var group: Array = []
		for key: String in keys:
			var s := view.sprite_of(key)
			if s == null:
				return "falta %s" % key
			group.append(s)
		groups.append(group)
	var front := _decor_pieces(scene, BRIDGE) + _decor_pieces(scene, SIDE_SNOW)
	if front.size() != 4:
		return "puente y nieve: %d piezas" % front.size()
	groups.append(front)
	for i in groups.size() - 1:
		for a: CanvasItem in groups[i]:
			for b: CanvasItem in groups[i + 1]:
				if not _below(a, b, scene):
					return "grupo %d (%s) no queda detrás del %d" % [i, _screen_key(a, scene), i + 1]
	# La navecilla, delante del puente (la nieve de la capa 2 la tapa, como allí).
	var pilot := view.sprite_of("pp_fang2_pilot")
	for bridge: CanvasItem in _decor_pieces(scene, BRIDGE):
		if not _below(bridge, pilot, scene):
			return "la navecilla queda detrás del puente"
	return ""


## Las bolas, en el tick actual, en su sitio respecto a la tenaza que las lleva.
static func _ball_error(scene: Node2D, boss: BossActor) -> String:
	var parts := {}
	var balls := 0
	for d: Dictionary in boss.visible_parts():
		parts[d["key"]] = Vector2i(d["x"], d["y"])
		if d.get("handle", -1) in [1585, 1640]:
			balls += 1
		if str(d["key"]).begins_with("pp_fang2_jet"):
			return "tobera en el casco"
	if balls != 2:
		return "%d bolas" % balls
	var want := {"pp_fang2_ball_l": parts["pp_fang2_lclaw_r"] + Vector2i(9, 39),
		"pp_fang2_ball_r": parts["pp_fang2_rclaw_l"] + Vector2i(-9, 39)}
	for key: String in want:
		var s: Sprite2D = scene.objects_view.sprite_of(key)
		if parts[key] != want[key]:
			return "%s en %s, no en %s" % [key, parts[key], want[key]]
		if s.visible and Vector2i(s.position) != want[key]:
			return "%s dibujada en %s, no en %s" % [key, s.position, want[key]]
	return ""


static func _fight(scene: Node2D, boss: BossActor, ticks: int) -> String:
	for i in ticks:
		_step(scene)
		if not boss.arena.entry_started:
			continue
		var error := _ball_error(scene, boss)
		if error != "":
			return "tick %d: %s" % [i, error]
	return ""


func test_orden_y_bolas_en_entrada_pelea_y_recarga() -> Variant:
	var scene := _open()
	var level: Level = scene.level
	var boss := T._boss(level)
	var got := ""
	for pass_name: String in ["entrada", "recarga"]:
		_enter(level)
		for i in 300:
			_step(scene)
			if boss.arena.entry_started:
				break
		var error := _fight(scene, boss, 2)
		if error == "" and boss.arena.fight_on:
			error = "no hay entrada que mirar"
		if error == "":
			error = _order_error(scene)
		if error == "":
			error = _fight(scene, boss, 400)
		if error == "" and not boss.emerged:
			error = "no llega a la pelea"
		if error == "":
			error = _order_error(scene)
		if error != "":
			got += "%s: %s; " % [pass_name, error]
			break
		if pass_name == "entrada":
			boss.on_player_respawn(level.players[0], level)
			if boss.arena.entry_started or boss.emerged:
				got += "no recarga; "
				break
	T._close(scene)
	return true if got == "" else got


func test_los_restos_salen_de_las_tenazas() -> Variant:
	var scene := T._open("knuckles")
	var level: Level = scene.level
	var boss := T._boss(level)
	_enter(level)
	T._run(level, 300)
	var l := Vector2i(boss.claws[0].x, boss.claws[0].y)
	var r := Vector2i(boss.claws[1].x, boss.claws[1].y)
	var lclaw_l := l + Vector2i(-3, -6)
	var rclaw_r := r + Vector2i(3, -6)
	var want := [[1681, l + Vector2i(22, -40)], [1681, r + Vector2i(-21, -32)],
		[1685, lclaw_l + Vector2i(-17, -39)], [1685, rclaw_r + Vector2i(19, -44)],
		[1688, l + Vector2i(4, -6)], [1688, r + Vector2i(-8, -7)]]
	boss._wreck(level)
	var got: Array = boss.chunks.map(
		func(d: Dictionary) -> Array: return [d["handle"], Vector2i(d["x"], d["y"])])
	T._close(scene)
	return true if got == want else "restos %s, no %s" % [got, want]
