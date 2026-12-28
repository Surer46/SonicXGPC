extends RefCounted
## A413: Peak Panic Acto 1 de punta a punta, sobre el acto cargado de verdad: lo
## que queda sin dueño, el fin de acto, los Lamp Post y los anillos gigantes.

const C := preload("res://engine/physics_constants.gd")
const BOSS := preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(427, 240)
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]

## Lo que puede quedar en inert_objects, con su tope. Reclamar uno no rompe la
## prueba; un objeto nuevo sin dueño sí.
const INERT_ALLOWED := {
	# Decorado.
	"Tails / Sonic Tornado check": 1,
	# Marcadores que ya leyó otro (inicios y topes de los conejos).
	"Player_StartingPointSonic": 1,
	"Player_StartingPointKnuckles": 1,
	"rabbitleft": 5,
	"rabbitright": 5,
	# Sin regla en el original o código muerto.
	"Active 81": 1,
	"Boss Cannon L": 1,
	"Boss Cannon R": 1,
	"Gimmick_HangingIdle_Sensor": 18,
	"ZoneSkipDebug": 1,
	# Falta: tabla que cae tras el jefe (#35-#38).
	"Create snowboard": 1,
	"Embedded Snowboard": 1,
}
## Dentro de la arena de Eggman, a la derecha del disparador de su cámara.
const ARENA := Vector2i(14040, 1340)
const GIANT_RINGS := {33: Vector2i(1762, 59), 377: Vector2i(11809, 930), 645: Vector2i(2987, 1800)}
## Sin el 576, que el original pone sobre el vacío (A437).
const LAMP_IDS: Array[int] = [129, 198, 408, 564, 622]


static func _open(character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


## Errores si en inert_objects hay algo fuera de INERT_ALLOWED.
static func _unclaimed(level: Level, character: String) -> String:
	var found := {}
	for e: Dictionary in level.inert_objects:
		var object := str(e["object"])
		if not found.has(object):
			found[object] = []
		found[object].append("%d(%d,%d)" % [e["id"], e["x"], e["y"]])
	var errors := ""
	for object: String in found:
		if found[object].size() > int(INERT_ALLOWED.get(object, 0)):
			errors += "%s: sin dueño %s %s; " % [character, object, found[object]]
	return errors


## Vence al jefe final por su golpe contado y deja correr el nivel.
static func _finish(character: String) -> String:
	var scene := _open(character)
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var p: Player = level.players[0]
	var boss: BossActor = null
	for b: BossActor in level.bosses:
		if b.get_script() == BOSS:
			boss = b
	p.invincible = true
	p.set_pixel_position(ARENA.x, ARENA.y)
	level.camera.reset_to_target()
	var finished: Array = []
	level.act_end.act_finished.connect(func(f: int) -> void: finished.append(f))
	for i in 600:
		level.tick()
		if boss.started:
			break
	var error := ""
	if not boss.started:
		error = "el jefe no empieza"
	else:
		p.rings = 12
		boss.hits_left = 0
		for i in 2400:
			level.tick()
			if not finished.is_empty():
				break
		var end := level.act_end
		if finished.is_empty():
			error = "sin fin de acto: jefe vencido=%s letrero=%s D=%d F=%d jugador %d,%d suelo=%s" % [
					boss.is_defeated(), end.signpost != null, end.finished, end.tally_frames,
					p.pixel_x(), p.pixel_y(), p.grounded]
		elif end.signpost == null or end.total_bonus < 12 * C.BONUS_RING_VALUE or p.score < end.total_bonus:
			error = "cuenta: letrero=%s total %d puntos %d" % [end.signpost != null, end.total_bonus,
					p.score]
	_close(scene)
	return error


func test_vencido_el_jefe_final_sale_el_letrero_y_se_cuenta() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var error := _finish(character)
		if error != "":
			errors += "%s: %s; " % [character, error]
	# Con la zona en desarrollo la partida no encadena; el orden previsto sí.
	var next := ActCatalog.next_act_scene(ACT_1, ActCatalog.ZONES, false)
	if next != ACT_2:
		errors += "tras el Acto 1 está previsto %s; " % next
	return true if errors == "" else errors


## Una sola carga por personaje para las dos comprobaciones: cargar el acto es lo
## caro.
func test_nada_nuevo_sin_dueno_y_cada_lamp_post_tiene_suelo() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(character)
		if scene == null:
			return "no carga con %s" % character
		var level: Level = scene.level
		var p: Player = level.players[0]
		if level.inert_objects.any(func(e: Dictionary) -> bool: return int(e["id"]) == 1) \
				or level.triggers.triggers.any(func(t: LevelTriggers.Trigger) -> bool: return t.trigger_type == "zone_secret"):
			errors += "%s: sensor 1 sigue en nivel; " % character
		var map := Rect2i(0, 0, level.collision_map.width_px, level.collision_map.height_px)
		errors += _unclaimed(level, character)
		var lamps: Array = level.lamp_posts
		var ids: Array = lamps.map(func(l: LampPost) -> int: return l.id)
		ids.sort()
		if ids != LAMP_IDS:
			errors += "postes %s; " % [ids]
		for lamp: LampPost in lamps:
			level.checkpoints = {}
			p.invincible = true
			p.set_pixel_position(lamp.x, lamp.y)
			level.camera.reset_to_target()
			level.tick()
			if not level.restart_from_checkpoint(p):
				errors += "%s: el poste %d no guarda; " % [character, lamp.id]
				continue
			for i in 90:
				level.tick()
			var at := Vector2i(p.pixel_x(), p.pixel_y())
			if not p.grounded or p.dead or not map.has_point(at) or absi(at.x - lamp.x) > 8 \
					or absi(at.y - lamp.y) > 40:
				errors += "%s: poste %d (%d,%d) deja en %s suelo=%s muerto=%s; " % [character, lamp.id,
						lamp.x, lamp.y, at, p.grounded, p.dead]
		_close(scene)
	return true if errors == "" else errors


func test_los_tres_anillos_gigantes_piden_su_fase() -> Variant:
	var scene := _open("sonic")
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var p: Player = level.players[0]
	var asked: Array = []
	level.special_stage_requested.connect(func(_act: int, id: int) -> void: asked.append(id))
	var errors := ""
	if level.giant_rings.size() != GIANT_RINGS.size():
		errors += "hay %d anillos gigantes; " % level.giant_rings.size()
	var saved_ids := {}
	for ring: GiantRing in level.giant_rings:
		var at := Vector2i(ring.x, ring.y)
		if GIANT_RINGS.get(ring.id) != at:
			errors += "anillo %d en %s; " % [ring.id, at]
		saved_ids[ring.ring_id] = true
		asked.clear()
		p.invincible = true
		p.set_pixel_position(at.x, at.y)
		level.camera.reset_to_target()
		# El anillo no se puede tocar en el primer segundo del acto.
		level.tick_count = C.GIANT_RING_TOUCH_AFTER_TICKS + 1
		level.tick()
		if asked != [ring.ring_id]:
			errors += "anillo %d en %s pide %s; " % [ring.id, at, asked]
		level.release_captured_players()
	if saved_ids.size() != GIANT_RINGS.size() or saved_ids.has(-1):
		errors += "identificadores de guardado %s; " % [saved_ids.keys()]
	_close(scene)
	return true if errors == "" else errors
