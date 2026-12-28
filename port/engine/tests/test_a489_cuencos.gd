extends RefCounted
## A489: Peak Panic, cuencos de hielo (pistones y columpio), tapas, pose quieta
## dentro del columpio y postes.

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PISTON := preload("res://levels/peak_panic/common/objects/ice_piston.gd")
const SWING := preload("res://levels/peak_panic/act_2/objects/swing.gd")
const WATER := "res://assets/water/water.json"
const CHARACTERS: Array[int] = [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]
## Las tres clases de cuenco: nombre -> acto.
const BOWLS := {"Wrecking Ball base1": 1, "Wrecking Ball base2": 1, "Wrecking Ball 3": 2}


class Pad:
	extends InputSource
	var left := false
	var right := false
	var down := false
	var jump := false
	var _was_jump := false

	func poll() -> InputState:
		var out := InputState.make(left, right, false, down, jump and not _was_jump, jump)
		_was_jump = jump
		return out


func _level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _bowl(level: Level, object_name: String) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.object_name == object_name:
			return o
	return null


## Pies de quien está en el piso del cuenco: la fila del piso de la imagen.
func _floor_feet(o: ZoneObject) -> int:
	var d3 := C.ICE_PISTON_HALF_H + (C.PLATFORM_SOLID_EXTRA_D3 if o is PISTON.Piston else 0)
	return o.y - d3 + C.BOWL_DEPTH


func _feet(p: Player) -> int:
	return p.pixel_y() + p.height_radius


## Un tick del jugador y del objeto, en el orden del nivel.
func _tick(level: Level, p: Player, o: ZoneObject) -> void:
	p.step()
	o.step(level)


func _drop(level: Level, p: Player, o: ZoneObject, dx: int, rolling := false) -> void:
	p.reset_abilities()
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = rolling
	p.jumping = rolling
	if rolling:
		p.set_roll_radii()
	else:
		p.set_stand_radii()
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	o.reset_spawn()
	p.set_pixel_position(o.x + dx, o.y - C.ICE_PISTON_HALF_H - p.height_radius - 24)
	for i in 60:
		_tick(level, p, o)


func test_cae_dentro_camina_y_sale_saltando() -> Variant:
	var bad: Array = []
	for object_name: String in BOWLS:
		var level := _level(BOWLS[object_name])
		var pad := Pad.new()
		var p := level.add_start_player(pad)
		var o := _bowl(level, object_name)
		# El columpio parado, para mirar solo el cuenco.
		for cid: int in CHARACTERS:
			for rolling: bool in [false, true]:
				var what := "%s cid=%d rueda=%s" % [object_name, cid, rolling]
				p.character = CharacterFactory.create(cid)
				pad.left = false
				pad.right = false
				pad.jump = false
				o.reset_spawn()
				if o is SWING:
					_drop_parked(level, p, o, rolling)
				else:
					_drop(level, p, o, 8, rolling)
				if not o.is_standing(p) or _feet(p) != _floor_feet(o) or p.balance != 0:
					bad.append("%s: pies %d piso %d de pie %s balance %d" % [what, _feet(p),
						_floor_feet(o), o.is_standing(p), p.balance])
					continue
				# El columpio sujeta: solo se camina en los pistones y parado.
				for side: int in [-1, 1]:
					pad.left = side < 0
					pad.right = side > 0
					for i in 90:
						_tick(level, p, o)
						if absi(p.pixel_x() - o.x) > C.ICE_PISTON_HALF_W - C.BOWL_WALL - C.PLATFORM_SOLID_EXTRA_W:
							bad.append("%s: atraviesa la pared %d" % [what, p.pixel_x() - o.x])
							break
						if p.balance != 0:
							bad.append("%s: equilibrio dentro" % what)
							break
					if not o.is_standing(p):
						bad.append("%s: se cae al caminar" % what)
				pad.left = false
				pad.right = true
				pad.jump = true
				var out := false
				for i in 90:
					_tick(level, p, o)
					out = out or (absi(p.pixel_x() - o.x) > C.ICE_PISTON_HALF_W and not o.bowl.is_inside(p))
				if not out:
					bad.append("%s: no sale saltando" % what)
		level.free()
	return true if bad.is_empty() else str(bad.slice(0, 6))


## Deja al jugador dentro del columpio ya terminado: cuenco quieto, sin sujetar.
func _drop_parked(level: Level, p: Player, o: ZoneObject, rolling: bool) -> void:
	p.reset_abilities()
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = rolling
	p.jumping = rolling
	if rolling:
		p.set_roll_radii()
	else:
		p.set_stand_radii()
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	o.reset_spawn()
	o.finished = true
	o.step(level)
	p.set_pixel_position(o.x + 8, o.y - C.PP_SWING_HALF_H - p.height_radius - 24)
	for i in 60:
		_tick(level, p, o)


func test_borde_apoya_y_piston_lo_lleva() -> Variant:
	var bad: Array = []
	var level := _level(1)
	var p := level.add_start_player(ReplayInput.new())
	var o: PISTON.Piston = _bowl(level, "Wrecking Ball base1")
	_drop(level, p, o, 28)
	if not o.is_standing(p) or o.bowl.is_inside(p) or _feet(p) > o.y - C.ICE_PISTON_HALF_H:
		bad.append("borde: de pie %s dentro %s pies %d" % [o.is_standing(p), o.bowl.is_inside(p), _feet(p) - o.y])
	_drop(level, p, o, 0)
	o.raised = true
	o.c_sub = -C.ICE_PISTON_PUSH * 3
	var top := o.y
	for i in 120:
		_tick(level, p, o)
		top = mini(top, o.y)
		if not o.is_standing(p) or _feet(p) != _floor_feet(o) or not o.carries(p):
			bad.append("tick %d: de pie %s pies %d" % [i, o.is_standing(p), _feet(p) - _floor_feet(o)])
			break
	if top >= o.spawn_y - 32:
		bad.append("el pistón no sube: %d" % (top - o.spawn_y))
	level.free()
	return true if bad.is_empty() else str(bad)


func test_columpio_vuelta_entera_pose_fija_tapa_y_postes() -> Variant:
	var bad: Array = []
	var level := _level(2)
	var pad := Pad.new()
	var p := level.add_start_player(pad)
	var anim := PlayerAnimator.new()
	anim.target = p
	p.add_child(anim)
	var o: SWING = _bowl(level, "Wrecking Ball 3")
	for cid: int in CHARACTERS:
		for is_super: bool in [false, true]:
			var what := "cid=%d super=%s" % [cid, is_super]
			p.character = CharacterFactory.create(cid)
			pad.left = false
			pad.down = false
			pad.jump = false
			_drop(level, p, o, 0)
			p.super_allowed = true
			p.super_form.active = is_super
			p.super_form.transform_ticks = 0
			if not o.is_held(p) or not p.held_still:
				bad.append("%s: no sujeto" % what)
				continue
			# Ni caminar ni agacharse cambian la pose.
			pad.left = true
			pad.down = true
			var ticks := 0
			var poses := {}
			var sides := {}
			while not o.finished and ticks < 600:
				p.rings = 999
				_tick(level, p, o)
				anim.tick()
				ticks += 1
				poses[[anim.anim, anim.frame, anim.drawn_direction()]] = true
				sides[o.angle > C.PP_SWING_TURN / 2] = true
				if not o.is_held(p) or p.pixel_x() != o.x or _feet(p) != _floor_feet(o) \
						or p.balance != 0 or p.spindash or p.ducking:
					bad.append("%s tick %d: dx %d pies %d balance %d" % [what, ticks, p.pixel_x() - o.x,
						_feet(p) - _floor_feet(o), p.balance])
					break
				var error := _front_error(o)
				if error != "":
					bad.append("%s tick %d: %s" % [what, ticks, error])
					break
			if not o.finished or sides.size() != 2:
				bad.append("%s: recorrido %d ticks, mitades %d" % [what, ticks, sides.size()])
			if poses.size() != 1 or poses.keys()[0][0] != PlayerAnimator.ANIM_IDLE or poses.keys()[0][1] != 0:
				bad.append("%s: poses %s" % [what, poses.keys()])
			pad.down = false
			pad.jump = true
			for i in 20:
				_tick(level, p, o)
			if o.is_held(p) or p.held_still or p.grounded:
				bad.append("%s: no sale saltando" % what)
	level.free()
	return true if bad.is_empty() else str(bad.slice(0, 6))


## La tapa va sobre la bola; los postes, delante solo pasados los 180 grados.
func _front_error(o: SWING) -> String:
	var front: Array = o.visible_parts().filter(func(d: Dictionary) -> bool: return d.has("handle"))
	if front.size() != 3:
		return "piezas delante %d" % front.size()
	if not front[0]["shown"] or front[0]["x"] != o.x or front[0]["y"] != o.y:
		return "tapa fuera de su sitio"
	for i in [1, 2]:
		if front[i]["shown"] != (o.angle > C.PP_SWING_TURN / 2):
			return "poste %s con ángulo %d" % [front[i]["shown"], o.angle]
	return ""


func test_tapa_del_piston_siempre_y_dibujo_delante() -> Variant:
	var bad: Array = []
	for act: int in [1, 2]:
		var level := _level(act)
		var view := LevelObjectsView.new()
		view.culling = false
		view.setup(level)
		for o: ZoneObject in level.zone_objects:
			if not (o is PISTON.Piston or o is SWING):
				continue
			if o is SWING:
				o.angle = C.PP_SWING_TURN * 3 / 4
			view.tick()
			for part: Dictionary in o.visible_parts():
				var entry: Variant = view._entries.get(part["key"])
				if not part["shown"] or entry == null or not entry.sprite.visible or entry.sprite.texture == null:
					bad.append("acto %d %s: no se ve %s" % [act, o.object_name, part["key"]])
				elif (part.has("handle") or str(part["key"]).begins_with("icecover")) and entry.sprite.z_index <= 0:
					bad.append("acto %d %s: %s detrás del jugador" % [act, o.object_name, part["key"]])
		view.free()
		level.free()
	return true if bad.is_empty() else str(bad.slice(0, 6))
