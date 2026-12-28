extends RefCounted
## A414: revisión de punta a punta del Acto 2 de Peak Panic: objetos sin dueño,
## Lamp Posts, anillos gigantes, secretos y fin de acto, sobre el acto real.

const C := preload("res://engine/physics_constants.gd")
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const LAYOUT := "res://assets/peak_panic/layout/act2.json"
const VIEW := Vector2i(427, 240)

## Máximo de instancias sin dueño por nombre. Que alguien reclame un objeto no
## rompe la prueba; uno nuevo sin dueño, sí.
## Decorado, marcadores y plantillas que el original oculta o destruye.
const INERT_DECOR := {
	"Active 31": 1, "Active 32": 1, "Active 73": 1, "Active 75": 1, "Active 80": 1,
	"Player_StartingPointKnuckles": 1, "Player_StartingPointSonic": 1,
	"rabbitleft": 7, "rabbitright": 7,
}
## Sin eventos que los usen en el original, o de depuración.
const INERT_DEAD := {
	"Active 65": 1, "Boss Cannon L": 1, "Boss Cannon R": 1, "Boss_MechaSonic": 1,
	"Gimmick_HangingIdle_Sensor": 6, "ZoneSkipDebug": 1,
}
## Falta portarlos (A414: ver la entrega).
const INERT_MISSING := {
	"Active 20": 5,
	"snowboard trick": 6,
}
## Metal Sonic solo persigue a Sonic: con los demás sus piezas no se reclaman.
const INERT_WITHOUT_SONIC := {
	"Destroy Metal Sonic": 2, "create metal sonic": 4, "metal attack!": 1,
	"metalbomb": 1, "metalsonicattackbegin": 1, "metalsonicthro": 1,
}


static func _open(character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _inside(lv: Level, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < lv.collision_map.width_px and y < lv.collision_map.height_px


## Avanza n ticks sin que los badniks muevan al jugador.
static func _ticks(lv: Level, p: Player, n: int) -> void:
	for i in n:
		p.invulnerable_time = 2
		lv.tick()


func test_objetos_sin_dueno() -> Variant:
	var errors := ""
	for character: String in ["sonic", "tails", "knuckles"]:
		var scene := _open(character)
		if scene == null:
			return "el acto no carga con " + character
		var allowed := {}
		allowed.merge(INERT_DECOR)
		allowed.merge(INERT_DEAD)
		allowed.merge(INERT_MISSING)
		if character != "sonic":
			allowed.merge(INERT_WITHOUT_SONIC)
		var found := {}
		for e: Dictionary in scene.level.inert_objects:
			var object := str(e["object"])
			found[object] = found.get(object, 0) + 1
			if not _inside(scene.level, int(e["x"]), int(e["y"])):
				errors += "%s: %s id %d fuera del mapa; " % [character, object, e["id"]]
		for object: String in found:
			if found[object] > allowed.get(object, 0):
				errors += "%s: %s sin dueño x%d (permitido %d); " % [character, object,
						found[object], allowed.get(object, 0)]
		_close(scene)
	return true if errors.is_empty() else errors


func test_lamp_posts_guardan_y_devuelven_a_suelo() -> Variant:
	var scene := _open()
	if scene == null:
		return "el acto no carga"
	var lv: Level = scene.level
	var p: Player = lv.players[0]
	var errors := ""
	var ids: Array = lv.lamp_posts.map(func(l: LampPost) -> int: return l.id)
	ids.sort()
	# Sin el 148, que el original pone sobre el vacío (A437).
	if ids != [286, 377, 516, 518]:
		errors += "postes %s; " % [ids]
	for lamp: LampPost in lv.lamp_posts:
		p.set_pixel_position(lamp.x, lamp.y)
		_ticks(lv, p, 1)
		var saved: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
		if saved == null or saved.lamp_id != lamp.id:
			errors += "poste %d no guarda; " % lamp.id
			continue
		p.set_pixel_position(100, 100)
		lv.restart_from_checkpoint(p)
		_ticks(lv, p, 60)
		var at := Vector2i(p.pixel_x(), p.pixel_y())
		if p.dead or not p.grounded or not _inside(lv, at.x, at.y) or absi(at.x - lamp.x) > 16 \
				or absi(at.y - lamp.y) > 48:
			errors += "poste %d (%d,%d) devuelve a %s, suelo %s; " % [lamp.id, lamp.x, lamp.y,
					at, p.grounded]
	_close(scene)
	return true if errors.is_empty() else errors


func test_anillos_gigantes_de_dentro_funcionan() -> Variant:
	var scene := _open()
	if scene == null:
		return "el acto no carga"
	var lv: Level = scene.level
	var p: Player = lv.players[0]
	var errors := ""
	var rings: Array = lv.giant_rings.map(func(r: GiantRing) -> Array:
		return [r.id, r.x, r.y, r.ring_id])
	rings.sort()
	# El 23 viene de fuera del mapa (A437).
	if rings != [[23, 13346, 5450, 2], [228, 23600, 3969, 1], [415, 16206, 4535, 0]]:
		errors += "anillos %s; " % [rings]
	for i in C.GIANT_RING_TOUCH_AFTER_TICKS + 1:
		_ticks(lv, p, 1)
	for ring: GiantRing in lv.giant_rings:
		var before := p.rings
		p.set_pixel_position(ring.x, ring.y)
		p.xsp = 0
		p.ysp = 0
		_ticks(lv, p, 1)
		if ring.active or p.rings < before + C.GIANT_RING_BONUS_RINGS:
			errors += "anillo %d no se coge; " % ring.id
	_close(scene)
	return true if errors.is_empty() else errors


## Los que el original deja por encima del frame: anillo 23 y sensores 3 y 10.
func test_secretos_fuera_del_mapa() -> Variant:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var outside: Array = []
	for e: Dictionary in layout["objects"]:
		var type := str((e.get("params", {}) as Dictionary).get("trigger_type", ""))
		if type in ["giant_ring", "zone_secret"] and int(e["y"]) < 0:
			outside.append([int(e["id"]), int(e["x"]), int(e["y"])])
	outside.sort()
	var want := [[3, 7063, -458], [10, 14204, -284], [23, 13346, -138]]
	return true if outside == want else "fuera del mapa: %s" % [outside]


func test_vencer_a_eggman_termina_el_acto() -> Variant:
	var scene := _open()
	if scene == null:
		return "el acto no carga"
	var lv: Level = scene.level
	var p: Player = lv.players[0]
	var boss: BossActor = null
	for b: BossActor in lv.bosses:
		if b.ends_act():
			boss = b
	if boss == null:
		_close(scene)
		return "sin jefe final"
	var next_frames: Array = []
	lv.act_end.act_finished.connect(func(f: int) -> void: next_frames.append(f))
	# Al pie de la arena, pasado el disparador de la cámara.
	p.set_pixel_position(lv.act_end.boss_min_x + 300, lv.act_end.arena_stand_y(lv))
	lv.camera.reset_to_target()
	for i in 400:
		if boss.started:
			break
		_ticks(lv, p, 1)
	var errors := ""
	if not boss.started:
		errors += "el jefe no llega; "
	boss.hits_left = 0
	for i in 1500:
		if lv.act_end.boss_is_defeated == 1:
			break
		_ticks(lv, p, 1)
	# Cae sobre el botón de la cápsula (test_a421 llega andando); la cámara, que
	# va detrás del jugador, se pone ya en ella para que no lo frene su borde.
	lv.act_end.camera_m = lv.act_end.capsule.x
	_ticks(lv, p, 2)
	p.set_pixel_position(lv.act_end.capsule.x, lv.act_end.capsule.button_y - p.height_radius - 8)
	p.xsp = 0
	p.ysp = 0x100
	p.gsp = 0
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	lv.camera.reset_to_target()
	for i in 1500:
		if not next_frames.is_empty():
			break
		_ticks(lv, p, 1)
	if not boss.is_defeated() or lv.act_end.boss_is_defeated != 1:
		errors += "el jefe no queda vencido; "
	if lv.act_end.signpost != null:
		errors += "sale el letrero; "
	if lv.act_end.finished != 1 or next_frames.size() != 1:
		errors += "fin %d, peticiones %d; " % [lv.act_end.finished, next_frames.size()]
	if lv.act_end.time_bonus != 0 or lv.act_end.ring_bonus != 0 or lv.act_end.total_bonus <= 0:
		errors += "cuenta %d / %d / %d; " % [lv.act_end.time_bonus, lv.act_end.ring_bonus,
				lv.act_end.total_bonus]
	# act_finished es la petición; LevelSession va al acto siguiente del catálogo
	# o, mientras la zona que sigue no tenga escenas, al menú.
	_close(scene)
	return true if errors.is_empty() else errors
