extends RefCounted
## A392: Peak Panic, Icer con la congelación y pistón de hielo.

const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const PISTON := preload("res://levels/peak_panic/common/objects/ice_piston.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const C := preload("res://engine/physics_constants.gd")
const WATER := "res://assets/water/water.json"
## Acto -> [emisores, pistones].
const COUNTS := {1: [17, 6], 2: [6, 5]}


func _level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _emitters(level: Level) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool: return o is ICER.Emitter)


func _block(level: Level) -> ICER.Block:
	for o: ZoneObject in level.zone_objects:
		if o is ICER.Block:
			return o
	return null


func _pistons(level: Level) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool: return o is PISTON.Piston)


func _emitter(level: Level, object_name: String) -> ICER.Emitter:
	for o: ICER.Emitter in _emitters(level):
		if o.object_name == object_name:
			return o
	return null


## Soplo quieto puesto a mano en el primer hueco de e.
func _place_puff(e: ICER.Emitter, px: int, py: int, age := 0) -> ICER.Puff:
	var puff := ICER.Puff.new()
	puff.x_sub = px << C.SUBPIXEL_SHIFT
	puff.y_sub = py << C.SUBPIXEL_SHIFT
	puff.age = age
	e.slots[0] = puff
	return puff


func test_claim_toma_los_objetos_de_cada_acto() -> Variant:
	for act: int in [1, 2]:
		var level := _level(act)
		var got := [_emitters(level).size(), _pistons(level).size()]
		var block := _block(level)
		var ok: bool = got == COUNTS[act] and block != null
		var left: Array = level.inert_objects.filter(func(e: Dictionary) -> bool:
			var n := str(e["object"])
			return n.begins_with("ice") or n.begins_with("freeze") or n.begins_with("Wrecking Ball base") \
				or n.begins_with("Wrecking Ball cover"))
		var covers_ok := _pistons(level).all(func(o: PISTON.Piston) -> bool: return o.cover_id >= 0)
		level.free()
		if not ok or not left.is_empty() or not covers_ok:
			return "acto %d: %s, quedan %d, tapas %s" % [act, got, left.size(), covers_ok]
	return true


func test_soplo_reloj_velocidad_y_edad() -> Variant:
	var level := _level(1)
	var e := _emitter(level, "icer1")
	var eu := _emitter(level, "icerup2")
	var born: Array = []
	for t in 260:
		var before := e._serial
		level.next_random(1)
		e.step(level)
		level._tick_count += 1
		if e._serial != before:
			born.append(t)
	var want: Array = []
	for t in 260:
		var c := t % 241
		if t % 4 == 0 and c > 140 and c < 220:
			want.append(t)
	e.reset_spawn()
	eu.reset_spawn()
	level._tick_count = 24
	eu.step(level)
	level._tick_count = 144
	e.step(level)
	var up: ICER.Puff = eu.slots[0]
	var down: ICER.Puff = e.slots[0]
	var bad: Array = []
	if born != want:
		bad.append("soplos en %s" % [born.slice(0, 6)])
	if up == null or down == null:
		level.free()
		return "no sopla"
	if up.y() != eu.y - 5 or down.y() != e.y + 5 or up.x() != eu.x:
		bad.append("nace en %d / %d" % [up.y() - eu.y, down.y() - e.y])
	if not up.direction in [7, 8, 9] or not down.direction in [23, 24, 25] or up.speed < 12 or up.speed > 23:
		bad.append("dirección %d/%d speed %d" % [up.direction, down.direction, up.speed])
	up.direction = 8
	up.speed = 16
	var y0 := up.y_sub
	level._tick_count = 0
	for t in 33:
		eu.step(level)
	if y0 - up.y_sub != 33 * 16 * 32 or up.age != 0:
		bad.append("33 ticks: %d sub, A %d" % [y0 - up.y_sub, up.age])
	eu.step(level)
	if up.age != 8:
		bad.append("fotograma 4: A %d" % up.age)
	for t in 15:
		eu.step(level)
	if up.age != 128 or eu.slots[0] == null:
		bad.append("A %d antes de borrarse" % up.age)
	eu.step(level)
	if eu.slots[0] != null:
		bad.append("no se borra con A > 128")
	level.free()
	return true if bad.is_empty() else str(bad)


## Soplos y bloque se ven en los dos actos, con las plantillas dentro o fuera
## del mapa.
func test_soplos_y_bloque_se_dibujan() -> Variant:
	for act: int in [1, 2]:
		var level := _level(act)
		var view := LevelObjectsView.new()
		view.culling = false
		view.setup(level)
		var p := level.add_start_player(ReplayInput.new())
		var e := _emitter(level, "icerup1")
		_place_puff(e, p.pixel_x(), p.pixel_y())
		var block := _block(level)
		block.step(level)
		view.tick()
		var keys := ["ice_blast_up_%d_0" % e.get_instance_id(), "iceblock_%d" % p.get_instance_id()]
		var bad := keys.filter(func(k: String) -> bool:
			return not (view._entries.has(k) and view._entries[k].sprite.visible \
				and view._entries[k].sprite.texture != null))
		view.free()
		level.free()
		if not bad.is_empty():
			return "acto %d, no se ven: %s" % [act, bad]
	return true


## Congela, empuja sin quitar anillos y suelta a los 121 ticks.
func test_congela_retrocede_y_suelta() -> Variant:
	var level := _level(1)
	var p := level.add_start_player(ReplayInput.new())
	var e := _emitter(level, "icer1")
	var block := _block(level)
	var log: Array = []
	level.sound_requested.connect(func(s: String) -> void: log.append(s))
	p.sound_requested.connect(func(s: String) -> void: log.append(s))
	block.effect_requested.connect(func(n: String, at: Vector2i) -> void:
		log.append([n, at - Vector2i(p.pixel_x(), p.pixel_y())]))
	p.rings = 7
	p.facing_left = false
	_place_puff(e, p.pixel_x(), p.pixel_y(), 32)
	block.step(level)
	var bad: Array = []
	if p.frozen:
		bad.append("congela un soplo con A 32")
	_place_puff(e, p.pixel_x(), p.pixel_y(), 31)
	block.step(level)
	if not p.frozen or not p.visible or not p.hurt:
		bad.append("congelado %s visible %s herido %s" % [p.frozen, p.visible, p.hurt])
	if p.xsp != -563 or p.ysp != -1075 or p.rings != 7:
		bad.append("retroceso %d %d anillos %d" % [p.xsp, p.ysp, p.rings])
	if log != ["IcerFreeze"]:
		bad.append("sonidos %s" % [log])
	e.slots[0] = null
	# Otro golpe congelado tampoco quita anillos.
	p.hurt = false
	p.ice_knocked = false
	PlayerHealth.hurt(p, 0, level)
	if p.rings != 7 or not p.hurt:
		bad.append("golpe congelado: anillos %d" % p.rings)
	log.clear()
	for i in 119:
		block.step(level)
	if not p.frozen or not block.visible_parts()[0]["shown"]:
		bad.append("se rompe antes")
	block.step(level)
	if p.frozen or not p.visible or block.visible_parts()[0]["shown"]:
		bad.append("no se rompe a los 121 ticks")
	var want := ["2c", ["freezeblockbreak1", Vector2i(-11, -4)], ["freezeblockbreak2", Vector2i(14, -6)],
		["freezeblockbreak3", Vector2i(-11, 7)], ["freezeblockbreak4", Vector2i(14, 6)]]
	if log != want:
		bad.append("al romper %s" % [log])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_aterriza_sin_invulnerabilidad_y_reaparecer_descongela() -> Variant:
	var level := _level(1)
	var p := level.add_start_player(ReplayInput.new())
	for i in 30:
		level.tick()
	PlayerFreeze.freeze(p)
	var bad: Array = []
	for i in 120:
		p.step()
		if not p.hurt:
			break
	if p.hurt or p.invulnerable_time != 0:
		bad.append("al aterrizar: herido %s invulnerable %d" % [p.hurt, p.invulnerable_time])
	var e := _emitter(level, "icer1")
	_place_puff(e, 0, 0)
	level._respawn(p)
	if p.frozen or not p.visible:
		bad.append("sigue congelado al reaparecer")
	if not e.puffs().is_empty():
		bad.append("quedan soplos")
	level.free()
	return true if bad.is_empty() else str(bad)


func test_piston_sube_cae_y_golpea() -> Variant:
	var level := _level(1)
	var p := level.add_start_player(ReplayInput.new())
	var piston: PISTON.Piston = _pistons(level)[0]
	var e: ICER.Emitter = null
	for o: ICER.Emitter in _emitters(level):
		if o.object_name.begins_with("icerup") and absi(o.x - piston.x) < 8:
			e = o
	if e == null:
		level.free()
		return "pistón sin icerup debajo"
	var log: Array = []
	level.sound_requested.connect(func(s: String) -> void: log.append(s))
	p.set_pixel_position(piston.x + 100, piston.y)
	piston.step(level)
	var bad: Array = []
	if piston.y != piston.spawn_y or piston.c_sub != 0 or not piston.visible_parts()[1]["shown"]:
		bad.append("en reposo: y %d C %d" % [piston.y - piston.spawn_y, piston.c_sub])
	var puff := _place_puff(e, piston.x, piston.y + 10)
	puff.speed = 20
	piston.step(level)
	if piston.c_sub != -384 + 38 or puff.speed != 1:
		bad.append("empuje: C %d speed %d" % [piston.c_sub, puff.speed])
	piston.step(level)
	if piston.c_sub != -384 + 2 * 38:
		bad.append("un soplo frenado empuja otra vez: C %d" % piston.c_sub)
	e.slots[0] = null
	var top := piston.y
	for i in 100:
		piston.step(level)
		top = mini(top, piston.y)
		if not piston.raised:
			break
	if top >= piston.spawn_y - 4 or piston.raised or piston.c_sub != 0 or piston.y != piston.spawn_y:
		bad.append("caída: cima %d y %d C %d" % [top - piston.spawn_y, piston.y - piston.spawn_y, piston.c_sub])
	if log.count("Impact1") != 1:
		bad.append("golpes %d" % log.count("Impact1"))
	piston.c_sub = 100
	piston.a_sub += 1000
	piston.reset_spawn()
	if piston.c_sub != 0 or piston.a_sub != piston.spawn_y << 8:
		bad.append("reinicio")
	level.free()
	return true if bad.is_empty() else str(bad)


func test_piston_aplasta_y_protege_del_hielo() -> Variant:
	var level := _level(1)
	var p := level.add_start_player(ReplayInput.new())
	var piston: PISTON.Piston = _pistons(level)[0]
	var block := _block(level)
	var bad: Array = []
	p.set_pixel_position(piston.x, piston.y - C.ICE_PISTON_HALF_H - p.height_radius)
	_place_puff(_emitter(level, "icer1"), p.pixel_x(), p.pixel_y())
	block.step(level)
	if p.frozen:
		bad.append("congela sobre la base")
	p.set_pixel_position(piston.x, piston.y + p.height_radius + 8)
	p.grounded = true
	piston.c_sub = 0
	if piston._crushes(p):
		bad.append("aplasta parado")
	piston.c_sub = 256
	piston.step(level)
	if not p.dead:
		bad.append("no aplasta")
	level.free()
	return true if bad.is_empty() else str(bad)
