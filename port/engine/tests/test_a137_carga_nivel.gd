extends RefCounted
## A137: equivalencia del montaje repartido tras ActCard y de la caché de
## reinicio frente al montaje de una vez en Final Fall Acto 1 y Acto 2.
##
## Comprueba:
## 1. Montaje repartido paso a paso produce los mismos límites, objetos,
##    decorado (capas, posiciones, texturas, regiones), parallax y vista de
##    objetos que setup() de una vez, terminando antes de que suba el telón.
## 2. Si ActCard termina sin haber completado los pasos (p. ej. pruebas que
##    avanzan card.step() directo), se completa lo pendiente antes de reanudar.
## 3. El reinicio del acto reutiliza la caché y deja el mismo nivel montado;
##    las rutas temporales user:// nunca se cachean.
## 4. La simulación tras el montaje repartido avanza igual que tras setup().
## 5. A154: la caché de la zona se suelta al entrar en otra zona o en un menú y
##    se conserva entre sus actos y al reiniciar; el nivel a medio montar ni se
##    descubre ni avanza.

const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const COLLISION_1 := "res://assets/final_fall/collision/act1.json"
const COLLISION_2 := "res://assets/final_fall/collision/act2.json"
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"


class RightInput:
	extends InputSource

	func poll() -> InputState:
		var s := InputState.new()
		s.right = true
		return s


func _snapshot(sc: Node2D) -> Dictionary:
	var lv: Level = sc.level
	var p: Player = sc.player
	var cam := lv.camera
	var decor_layers := {}
	for idx in sc.decor.layer_nodes:
		var layer_node: Node2D = sc.decor.layer_nodes[idx]
		var items: Array = []
		for c in layer_node.get_children():
			if not (c is Sprite2D):
				continue
			var s := c as Sprite2D
			items.append([s.position, s.texture, s.region_enabled, s.region_rect])
		decor_layers[idx] = {"z": layer_node.z_index, "items": items}
	var parallax_items: Array = []
	for pc in sc.parallax.pieces:
		parallax_items.append([pc.object, pc.sprite.position, pc.sprite.visible, pc.sprite.texture])
	var obj_sprites: Array = []
	for c in sc.objects_view.get_children():
		if c is Sprite2D:
			var s := c as Sprite2D
			if s.visible:
				obj_sprites.append([s.position, s.offset, s.texture, s.z_index])
	return {
		"map_size": Vector2i(lv.collision_map.width_px, lv.collision_map.height_px),
		"cam_bounds": [cam.min_x, cam.max_x, cam.min_y, cam.max_y],
		"player_bounds": [p.level_left, p.level_right, p.level_bottom],
		"player_start": [p.x_sub, p.y_sub, p.facing_left],
		"object_counts": [
			lv.rings.size(), lv.switchers.size(), lv.springs.size(),
			lv.spikes.size(), lv.monitors.size(), lv.badniks.size(),
			lv.lamp_posts.size(), lv.platforms.size(), lv.spiked_rams.size(),
			lv.knux_rocks.size(), lv.boss_platforms.size(), lv.giant_rings.size(),
			lv.ramps.size(), lv.wheels.size(), lv.inert_objects.size(),
			lv.bosses.map(func(b: BossActor) -> int: return b.id),
		],
		"decor_bg": sc.decor.background_color,
		"decor_count": sc.decor.sprite_count,
		"decor_layers": decor_layers,
		"parallax": parallax_items,
		"obj_view_count": sc.objects_view.sprite_count,
		"obj_view_visible": sc.objects_view.visible_count(),
		"obj_view_sprites": obj_sprites,
		"has_hud": sc.hud != null,
		"has_touch": sc.touch_controls != null,
		"has_audio": sc.get_node_or_null("LevelAudio") != null,
	}


func _diff_snapshots(got: Dictionary, want: Dictionary, ctx: String) -> String:
	for k in ["map_size", "cam_bounds", "player_bounds", "player_start",
			"object_counts", "decor_bg", "decor_count", "parallax",
			"obj_view_count", "obj_view_visible", "obj_view_sprites",
			"has_hud", "has_touch", "has_audio"]:
		if got[k] != want[k]:
			return "%s: '%s' difiere: got=%s want=%s" % [ctx, k, str(got[k]), str(want[k])]
	var gl: Dictionary = got["decor_layers"]
	var wl: Dictionary = want["decor_layers"]
	if gl.keys() != wl.keys():
		return "%s: capas de decorado difieren: %s vs %s" % [ctx, str(gl.keys()), str(wl.keys())]
	for idx in wl:
		if gl[idx]["z"] != wl[idx]["z"]:
			return "%s: capa %s z_index %d != %d" % [ctx, str(idx), gl[idx]["z"], wl[idx]["z"]]
		var gi: Array = gl[idx]["items"]
		var wi: Array = wl[idx]["items"]
		if gi.size() != wi.size():
			return "%s: capa %s sprites %d != %d" % [ctx, str(idx), gi.size(), wi.size()]
		for i in wi.size():
			if gi[i] != wi[i]:
				return "%s: capa %s sprite #%d difiere" % [ctx, str(idx), i]
	return ""


func test_repartido_igual_que_de_una_vez_actos_1_y_2() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	for act in [1, 2]:
		var packed: PackedScene = SCENE_1 if act == 1 else SCENE_2
		LevelDataCache.clear()
		LevelDecor.clear_shared_cache()

		# Referencia: montaje de una vez con el mismo tamaño de pantalla que _ready().
		var ref: Node2D = packed.instantiate()
		if not ref.setup():
			ref.free()
			return "acto %d: setup() de referencia falló" % act
		var want := _snapshot(ref)
		ref.free()

		# Entrada real con tarjeta de acto (montaje repartido).
		LevelDataCache.clear()
		LevelDecor.clear_shared_cache()
		var sc: Node2D = packed.instantiate()
		tree.root.add_child(sc)
		if not sc.is_node_ready():
			sc._ready()
		var has_card: bool = sc.act_card != null
		var paused: bool = sc.level.process_mode == Node.PROCESS_MODE_DISABLED
		var started_staged: bool = not sc.is_staged_setup_complete()
		var steps := 0
		var exposed := ""
		while not sc.is_staged_setup_complete() and steps < ActCard.LEVEL_START_TICK:
			if sc.level.process_mode != Node.PROCESS_MODE_DISABLED or sc.level.tick_count != 0 \
					or sc.act_card == null or not sc.act_card.visible \
					or sc.act_card.tick >= ActCard.LEVEL_START_TICK:
				exposed = "paso %d (%s)" % [steps, sc.staged_stage_name()]
			sc.step_staged_setup()
			steps += 1
		var completed: bool = sc.is_staged_setup_complete()
		var touch_suppressed: bool = sc.touch_controls != null and sc.touch_controls.suppressed
		var got := _snapshot(sc) if completed else {}
		tree.root.remove_child(sc)
		sc.free()

		if not has_card or not paused:
			return "acto %d: tarjeta=%s pausado=%s" % [act, str(has_card), str(paused)]
		if not started_staged:
			return "acto %d: _ready() no repartió el montaje" % act
		if exposed != "":
			return "acto %d: nivel a medio montar visible o avanzando en el %s" % [act, exposed]
		if not completed:
			return "acto %d: el montaje repartido no terminó antes de LEVEL_START_TICK (%d pasos)" % [act, steps]
		if not touch_suppressed:
			return "acto %d: controles táctiles no quedaron ocultos mientras dura ActCard" % act
		var err := _diff_snapshots(got, want, "acto %d repartido" % act)
		if err != "":
			return err
	return true


func test_tarjeta_termina_antes_vacia_pendiente_y_habilita_nivel() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	var ref: Node2D = SCENE_1.instantiate()
	ref.setup()
	var want_decor: int = ref.decor.sprite_count
	ref.free()

	var sc: Node2D = SCENE_1.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var card: ActCard = sc.act_card
	# Avanzar la tarjeta directo sin llamar step_staged_setup().
	for _i in ActCard.END_TICK:
		card.step()
	var complete: bool = sc.is_staged_setup_complete()
	var decor_count: int = sc.decor.sprite_count
	var has_ov: bool = sc.objects_view != null
	var touch_suppressed: bool = sc.touch_controls != null and sc.touch_controls.suppressed
	var resumed: bool = sc.level.process_mode != Node.PROCESS_MODE_DISABLED
	sc.level.tick()
	var ticks: int = sc.level.tick_count
	tree.root.remove_child(sc)
	sc.free()

	if not complete or decor_count != want_decor or not has_ov:
		return "al terminar ActCard no se completó lo pendiente: complete=%s decor=%d/%d ov=%s" % [
			str(complete), decor_count, want_decor, str(has_ov)]
	if touch_suppressed or not resumed or ticks != 1:
		return "estado tras ActCard incorrecto: suppressed=%s resumed=%s ticks=%d" % [
			str(touch_suppressed), str(resumed), ticks]
	return true


func test_reinicio_igual_que_primera_entrada_y_usa_cache() -> Variant:
	LevelDataCache.clear()
	LevelDecor.clear_shared_cache()

	for pair in [[1, SCENE_1, COLLISION_1, LAYOUT_1], [2, SCENE_2, COLLISION_2, LAYOUT_2]]:
		var act: int = pair[0]
		var packed: PackedScene = pair[1]
		var col_path: String = pair[2]
		var lay_path: String = pair[3]

		var sc1: Node2D = packed.instantiate()
		if not sc1.setup():
			sc1.free()
			return "acto %d: primera entrada falló" % act
		var snap1 := _snapshot(sc1)
		sc1.free()

		if not LevelDataCache.has_collision_map(col_path) or not LevelDataCache.has_json(lay_path):
			return "acto %d: la caché no guardó colisión/layout tras la primera entrada" % act

		var sc2: Node2D = packed.instantiate()
		if not sc2.setup():
			sc2.free()
			return "acto %d: reinicio falló" % act
		var snap2 := _snapshot(sc2)
		sc2.free()

		var err := _diff_snapshots(snap2, snap1, "acto %d reinicio" % act)
		if err != "":
			return err

	# Rutas user:// no se cachean: si el archivo cambia, se lee el nuevo contenido.
	var tmp := "user://a137_cache_tmp.json"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("{\"v\": 1}")
	f.close()
	var d1: Variant = LevelDataCache.get_json(tmp)
	f = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("{\"v\": 2}")
	f.close()
	var d2: Variant = LevelDataCache.get_json(tmp)
	DirAccess.remove_absolute(tmp)
	if typeof(d1) != TYPE_DICTIONARY or typeof(d2) != TYPE_DICTIONARY \
			or int(d1["v"]) != 1 or int(d2["v"]) != 2:
		return "user:// se cacheó indebidamente: d1=%s d2=%s" % [str(d1), str(d2)]
	return true


## Qué queda en caché de un acto: colisión, layout y texturas compartidas.
func _cached(collision: String, layout: String) -> Array:
	return [LevelDataCache.has_collision_map(collision), LevelDataCache.has_json(layout),
			not LevelDecor._shared_textures.is_empty()]


func _enter(packed: PackedScene) -> bool:
	var sc: Node2D = packed.instantiate()
	var ok: bool = sc.setup()
	sc.free()
	return ok


func test_cache_se_suelta_al_cambiar_de_zona_y_se_conserva_en_la_misma() -> Variant:
	var all := [true, true, true]
	var none := [false, false, false]
	var other := "res://assets/otra_zona/x.json"
	LevelZoneCache.enter("res://levels/otra_zona")
	LevelDataCache.put_json(other, {})

	if not _enter(SCENE_1):
		return "acto 1: setup() falló"
	if LevelDataCache.has_json(other):
		return "entrar en otra zona no soltó la caché anterior"
	if not _enter(SCENE_1):
		return "reinicio: setup() falló"
	if _cached(COLLISION_1, LAYOUT_1) != all:
		return "el reinicio no conservó la caché: %s" % str(_cached(COLLISION_1, LAYOUT_1))
	if not _enter(SCENE_2):
		return "acto 2: setup() falló"
	if _cached(COLLISION_1, LAYOUT_1) != all:
		return "el acto 2 soltó lo del acto 1 de su zona"

	LevelZoneCache.enter("res://levels/otra_zona")
	if _cached(COLLISION_1, LAYOUT_1) != none:
		return "otra zona no soltó la caché: %s" % str(_cached(COLLISION_1, LAYOUT_1))
	return true


func test_volver_a_un_menu_suelta_la_cache() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	# La escena jugada sola es la que deja vigilado el cambio de escena.
	var sc: Node2D = SCENE_1.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	sc.flush_staged_setup()
	var previous := tree.current_scene
	var next := Node.new()
	tree.root.add_child(next)
	tree.current_scene = next

	next.scene_file_path = SCENE_2.resource_path
	tree.scene_changed.emit()
	var same_zone := _cached(COLLISION_1, LAYOUT_1)
	next.scene_file_path = "res://menus/title/title_screen.tscn"
	tree.scene_changed.emit()
	var menu := _cached(COLLISION_1, LAYOUT_1)

	tree.current_scene = previous
	tree.root.remove_child(next)
	next.free()
	tree.root.remove_child(sc)
	sc.free()
	if same_zone != [true, true, true]:
		return "cambiar a otro acto de la zona soltó la caché: %s" % str(same_zone)
	if menu != [false, false, false]:
		return "volver al menú no soltó la caché: %s" % str(menu)
	return true


func test_simulacion_identica_tras_montaje_repartido() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"
	var ref: Node2D = SCENE_1.instantiate()
	ref.setup(Vector2i.ZERO, true, RightInput.new())
	for _i in 30:
		ref.level.tick()
	var want := [ref.level.tick_count, ref.player.x_sub, ref.player.y_sub, ref.player.xsp, ref.player.ysp, ref.player.rings]
	ref.free()

	var sc: Node2D = SCENE_1.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	while not sc.is_staged_setup_complete():
		sc.step_staged_setup()
	for _i in ActCard.END_TICK:
		sc.act_card.step()
	sc.player.input_source = RightInput.new()
	for _i in 30:
		sc.level.tick()
	var got := [sc.level.tick_count, sc.player.x_sub, sc.player.y_sub, sc.player.xsp, sc.player.ysp, sc.player.rings]
	tree.root.remove_child(sc)
	sc.free()

	if got != want:
		return "simulación difiere tras montaje repartido: got=%s want=%s" % [str(got), str(want)]
	return true
