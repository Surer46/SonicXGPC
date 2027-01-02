extends RefCounted
## A623: revisión de Wood Works (Actos 1 y 2) con Tails, Knuckles y Super Formas.
## Comprueba las reapariciones en los 5 Lamp Posts jugables, las 3 bajadas con
## corriente del Acto 2, el giro del Acto 1 llegando de un salto y los
## mecanismos propios de la zona.

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const SCREEN := Vector2i(427, 240)

## Lamp Posts jugables dentro del mapa (se excluye id=372 en 14540,1157 por ser
## un resto fuera de ruta, 870 px pasada la cápsula del Acto 2).
const PLAYABLE_POSTS_A1: Array[int] = [322, 337, 746]
const PLAYABLE_POSTS_A2: Array[int] = [222, 586]

const ALL_CHARS := [
	["Sonic", "sonic", false],
	["Tails", "tails", false],
	["Knuckles", "knuckles", false],
	["SuperSonic", "sonic", true],
	["SuperTails", "tails", true],
	["SuperKnuckles", "knuckles", true],
]


class Pad extends InputSource:
	var left := false
	var right := false
	var up := false
	var down := false
	var jump_press := false
	var jump_held := false

	func poll() -> InputState:
		var out := InputState.make(left, right, up, down, jump_press, jump_held)
		jump_press = false
		return out


static func _open(path: String, char_name: String, pad: InputSource) -> Node2D:
	MenuRoutes.launched_character_id = char_name
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(SCREEN, false, pad)
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")
	MenuRoutes.launched_character_id = ""


static func _tp(lv: Level, p: Player, x: int, y: int) -> void:
	for obj in lv.platforms:
		if obj is LevelObject:
			(obj as LevelObject).set_standing(p, false)
	for obj in lv.zone_objects:
		if obj is LevelObject:
			(obj as LevelObject).set_standing(p, false)
	p.on_object = false
	p.standing_on = null
	p.hang_bar = null
	p.hang_wheel = null
	p.x_sub = x << C.SUBPIXEL_SHIFT
	p.y_sub = y << C.SUBPIXEL_SHIFT
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.grounded = false
	p.rolling = false
	p.jumping = false
	p.rolljumping = false
	p.sliding = false
	p.control_locked = false
	p.dead = false
	p.hurt = false
	p.drowning = false
	p.character.cancel()
	lv.camera.reset_to_target()


static func _make_super(p: Player) -> void:
	p.rings = 100
	p.super_form.active = true
	p.super_form.transform_ticks = 0


func test_reaparicion_lamp_posts_jugables() -> Variant:
	var errors := ""
	for config: Array in [[ACT_1, 1, PLAYABLE_POSTS_A1], [ACT_2, 2, PLAYABLE_POSTS_A2]]:
		var path: String = config[0]
		var act: int = config[1]
		var ids: Array = config[2]
		for post_id: int in ids:
			for entry: Array in ALL_CHARS.slice(0, 3):
				var cname: String = entry[0]
				var cid: String = entry[1]
				var pad := Pad.new()
				var scene := _open(path, cid, pad)
				var lv: Level = scene.level
				var p: Player = scene.player
				var target_lp: LampPost = null
				for lp: LampPost in lv.lamp_posts:
					if lp.id == post_id:
						target_lp = lp
						break
				if target_lp == null:
					errors += "A%d id=%d %s: no encontrado; " % [act, post_id, cname]
					_close(scene)
					continue
				_tp(lv, p, target_lp.x, target_lp.y - 16)
				for i in 15:
					lv.tick()
				if not lv.checkpoints.has(p.get_instance_id()) and not lv.checkpoints.has(p):
					errors += "A%d id=%d %s: checkpoint no activado; " % [act, post_id, cname]
					_close(scene)
					continue
				for zo: ZoneObject in lv.zone_objects:
					if zo.object_name == "door":
						zo.set("closing", true)
				p.lives = 3
				PlayerHealth.kill(p)
				var respawned := false
				for i in 300:
					lv.tick()
					if not p.dead and i > 5:
						respawned = true
						break
				var rx := p.pixel_x()
				var ry := p.pixel_y()
				var buried := PlayerTerrain.solid_at(p, rx, ry - p.height_radius) \
					or PlayerTerrain.solid_at(p, rx, ry)
				var doors_closing := 0
				for zo: ZoneObject in lv.zone_objects:
					if zo.object_name == "door" and zo.get("closing") == true:
						doors_closing += 1
				var died60 := false
				for i in 60:
					lv.tick()
					if p.dead:
						died60 = true
						break
				if not respawned or not p.grounded or buried or died60 or doors_closing > 0:
					errors += "A%d id=%d %s: resp=%s g=%s buried=%s died60=%s dcl=%d; " % [
						act, post_id, cname, str(respawned), str(p.grounded),
						str(buried), str(died60), doors_closing
					]
				_close(scene)
	return true if errors.is_empty() else errors


func test_corrientes_acto_2_todos_los_personajes() -> Variant:
	var errors := ""
	var slides := [
		["slide1_5654", 5180, 1280],
		["slide2_9688", 9380, 1630],
		["slide3_10998", 10530, 1790],
	]
	for s: Array in slides:
		for entry: Array in ALL_CHARS:
			var cname: String = entry[0]
			var cid: String = entry[1]
			var is_sup: bool = entry[2]
			var pad := Pad.new()
			var scene := _open(ACT_2, cid, pad)
			var lv: Level = scene.level
			var p: Player = scene.player
			if is_sup:
				_make_super(p)
			_tp(lv, p, int(s[1]), int(s[2]))
			for i in 30:
				lv.tick()
			pad.right = true
			var slide_ticks := 0
			for i in 120:
				lv.tick()
				if p.sliding:
					slide_ticks += 1
			if slide_ticks == 0:
				errors += "%s %s: no entró en la corriente; " % [s[0], cname]
			_close(scene)
	return true if errors.is_empty() else errors


func test_giro_acto_1_de_salto_todos_los_personajes() -> Variant:
	var errors := ""
	for entry: Array in ALL_CHARS:
		var cname: String = entry[0]
		var cid: String = entry[1]
		var is_sup: bool = entry[2]
		var pad := Pad.new()
		var scene := _open(ACT_1, cid, pad)
		var lv: Level = scene.level
		var p: Player = scene.player
		p.rings = 100
		if is_sup:
			_make_super(p)
		_tp(lv, p, 4910, 880)
		for i in 20:
			lv.tick()
		pad.right = true
		pad.jump_press = true
		pad.jump_held = true
		var inv_seen := false
		var max_x := p.pixel_x()
		for i in 180:
			if i == 15:
				pad.jump_held = false
			lv.tick()
			max_x = maxi(max_x, p.pixel_x())
			if p.ground_angle >= 64 and p.ground_angle <= 192:
				inv_seen = true
		if not inv_seen or max_x <= 5350 or p.collision_layer_index != 1 or p.hurt:
			errors += "%s: inv=%s maxX=%d layer=%d hurt=%s; " % [
				cname, str(inv_seen), max_x, p.collision_layer_index, str(p.hurt)
			]
		_close(scene)
	return true if errors.is_empty() else errors


func test_mecanismos_agarre_sierra_puerta_puente() -> Variant:
	var errors := ""
	# Agarres móviles: los 6 se cuelgan, acompañan y se sueltan.
	for entry: Array in ALL_CHARS:
		var cname: String = entry[0]
		var cid: String = entry[1]
		var is_sup: bool = entry[2]
		var pad := Pad.new()
		var scene := _open(ACT_1, cid, pad)
		var lv: Level = scene.level
		var p: Player = scene.player
		if is_sup:
			_make_super(p)
		var grip: ZoneObject = null
		for o: ZoneObject in lv.zone_objects:
			if o.object_name.begins_with("Start Hang Down"):
				grip = o
				break
		_tp(lv, p, grip.x, grip.y + 8)
		p.ysp = 256
		var grabbed := false
		var moved_dy := 0
		var grab_y := 0
		var released := false
		for i in 80:
			if i == 50:
				pad.jump_press = true
				pad.jump_held = true
			elif i > 52:
				pad.jump_held = false
			lv.tick()
			if p.hang_bar == grip:
				if not grabbed:
					grabbed = true
					grab_y = p.pixel_y()
				moved_dy = maxi(moved_dy, absi(p.pixel_y() - grab_y))
			elif grabbed and i >= 50:
				released = true
		if not grabbed or moved_dy == 0 or not released:
			errors += "agarre %s: grab=%s dy=%d rel=%s; " % [
				cname, str(grabbed), moved_dy, str(released)
			]
		_close(scene)

	# Sierras: hieren a normales, no a Super.
	for entry: Array in ALL_CHARS:
		var cname: String = entry[0]
		var cid: String = entry[1]
		var is_sup: bool = entry[2]
		var pad := Pad.new()
		var scene := _open(ACT_2, cid, pad)
		var lv: Level = scene.level
		var p: Player = scene.player
		p.rings = 100
		if is_sup:
			_make_super(p)
		var blade: ZoneObject = null
		for zo: ZoneObject in lv.zone_objects:
			if zo.object_name == "razorleft":
				blade = zo
				break
		_tp(lv, p, blade.x, blade.y)
		lv.tick()
		var ctr: Vector2i = (blade.call("blade_box") as Rect2i).get_center()
		_tp(lv, p, ctr.x, ctr.y)
		p.invulnerable_time = 0
		var hurt := false
		for i in 3:
			lv.tick()
			if p.hurt:
				hurt = true
				break
		if is_sup and hurt:
			errors += "sierra %s: super recibió daño; " % cname
		elif not is_sup and not hurt:
			errors += "sierra %s: normal no recibió daño; " % cname
		_close(scene)

	# Puerta cerrada bloquea a los tres personajes.
	for entry: Array in ALL_CHARS.slice(0, 3):
		var cname: String = entry[0]
		var cid: String = entry[1]
		var pad := Pad.new()
		var scene := _open(ACT_2, cid, pad)
		var lv: Level = scene.level
		var p: Player = scene.player
		var door: ZoneObject = null
		for zo: ZoneObject in lv.zone_objects:
			if zo.object_name == "door" and zo.x > 9000:
				door = zo
				break
		door.set("closing", true)
		door.set("elapsed", 20)
		door.y = door.spawn_y
		_tp(lv, p, door.x - 45, door.y)
		pad.right = true
		var crossed := false
		for i in 40:
			lv.tick()
			if p.pixel_x() > door.x + 10:
				crossed = true
		if crossed:
			errors += "puerta %s: atravesó puerta cerrada; " % cname
		_close(scene)

	# Escena del puente de Eggman: los 6 la activan, terminan y recuperan control.
	for entry: Array in ALL_CHARS:
		var cname: String = entry[0]
		var cid: String = entry[1]
		var is_sup: bool = entry[2]
		var pad := Pad.new()
		var scene := _open(ACT_2, cid, pad)
		var lv: Level = scene.level
		var p: Player = scene.player
		if is_sup:
			_make_super(p)
		var ev: ZoneObject = null
		for o: ZoneObject in lv.zone_objects:
			if o.object_name == "cutscebe":
				ev = o
				break
		_tp(lv, p, ev.x - 40, ev.y + 60)
		for i in 10:
			lv.tick()
		pad.right = true
		var started := false
		var done := false
		for i in 320:
			lv.tick()
			if ev.get("active_scene") == true:
				started = true
			if started and ev.get("done") == true:
				done = true
				break
		if not started or not done or p.control_locked:
			errors += "puente %s: started=%s done=%s lock=%s; " % [
				cname, str(started), str(done), str(p.control_locked)
			]
		_close(scene)
	return true if errors.is_empty() else errors
