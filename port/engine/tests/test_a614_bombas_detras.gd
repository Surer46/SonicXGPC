extends RefCounted
## A614: en Peak Panic 1 las bombas de Fang se dibujan detrás de Fang (y de su
## nave) desde que aparecen hasta que estallan, delante del decorado de la capa 1
## para no quedar tapadas por Backdrop object 18 ni por el suelo, y sin duplicar.

const C := preload("res://engine/physics_constants.gd")
const FANG_ARENA := preload("res://levels/peak_panic/act_1/boss/fang_arena.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const VIEW := Vector2i(427, 240)
const HANDLE_BOMB := 1346
const DECOR_ORDERS: Array[int] = [374, 610, 611, 616]


static func _open() -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "knuckles"
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if not ok:
		scene.free()
		AudioCatalog.set_zone("")
		return null
	scene.flush_staged_setup()
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss_of(lv: Level) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == FANG_ARENA:
			return b
	return null


static func _start_fight(scene: Node2D, fang: BossActor) -> String:
	var lv: Level = scene.level
	var p: Player = scene.player
	var start: Rect2i = lv.triggers.rect_of(C.FANG_TRIGGER_START)
	p.set_pixel_position(start.position.x + 2, start.end.y - 24)
	p.grounded = true
	p.gsp = 0x200
	for _i in 300:
		p.invulnerable_time = 2
		lv.tick()
		scene.objects_view.tick()
		if fang.get("fight_on"):
			return ""
	return "no entró en fight_on"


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


static func _decor_sprites(scene: Node2D, orders: Array[int]) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for node: Node in scene.decor.layer_nodes.values():
		for ch: Node in node.get_children():
			if ch is Sprite2D and int(ch.get_meta("draw_order", -1)) in orders:
				out.append(ch as Sprite2D)
	return out


func test_bombas_detras_de_fang_y_sobre_decorado() -> Variant:
	var scene := _open()
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var fang := _boss_of(lv)
	if fang == null:
		_close(scene)
		return "no se encontró fang_arena"
	var err := _start_fight(scene, fang)
	if err != "":
		_close(scene)
		return err
	var view: LevelObjectsView = scene.objects_view
	var fang_sprite := view.sprite_of(fang.get_instance_id())
	if fang_sprite == null:
		_close(scene)
		return "falta sprite de Fang"
	var decor_behind := _decor_sprites(scene, DECOR_ORDERS)
	if decor_behind.is_empty():
		_close(scene)
		return "no se encontró decorado de referencia en la arena"

	# Fija espera corta para observar una bomba completa desde que nace hasta que estalla.
	fang.set("bomb_delay", 1)
	fang.set("bomb_timer", 1)
	var saw_spawn := false
	var saw_ground := false
	var saw_blast := false
	var life_ticks := 0
	var ground_tick := -1
	var blast_tick := -1
	var spawn_key := ""
	var failure := ""
	for t in 320:
		p.invulnerable_time = 2
		lv.tick()
		view.tick()
		var bombs: Array = fang.get("bombs")
		var fx_bombs: Array = view.effects.of_handle(HANDLE_BOMB)
		if not fx_bombs.is_empty():
			failure = "tick %d: bomba duplicada en LevelEffects (%d)" % [t, fx_bombs.size()]
			break
		if not bombs.is_empty():
			var b: Dictionary = bombs[0]
			var key := "fang_bomb_%d" % int(b.get("seq", 0))
			if not saw_spawn:
				saw_spawn = true
				spawn_key = key
			var bomb_sprite := view.sprite_of(key)
			if bomb_sprite == null or not bomb_sprite.visible:
				failure = "tick %d: sprite de bomba %s ausente u oculto" % [t, key]
				break
			if not _below(bomb_sprite, fang_sprite, scene):
				failure = "tick %d: bomba (%s) no queda detrás de Fang (%s)" % [
					t, _screen_key(bomb_sprite, scene), _screen_key(fang_sprite, scene)]
				break
			for d: Sprite2D in decor_behind:
				if not _below(d, bomb_sprite, scene):
					failure = "tick %d: decorado order=%d tapa la bomba" % [
						t, int(d.get_meta("draw_order", -1))]
					break
			if failure != "":
				break
			if b["grounded"] and not saw_ground:
				saw_ground = true
				ground_tick = t
			life_ticks += 1
		elif saw_spawn:
			saw_blast = true
			blast_tick = t
			if view.sprite_of(spawn_key) != null:
				failure = "tick %d: la bomba %s sigue viva tras estallar" % [t, spawn_key]
			break

	var summary := "spawn=%s ground=%s(t=%d) blast=%s(t=%d) life=%d" % [
		saw_spawn, saw_ground, ground_tick, saw_blast, blast_tick, life_ticks]
	_close(scene)
	if failure != "":
		return failure
	if not saw_spawn or not saw_ground or not saw_blast:
		return "ciclo incompleto: " + summary
	return true
