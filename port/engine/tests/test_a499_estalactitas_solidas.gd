extends RefCounted
## A499: Peak Panic — las estalactitas (`Spike`) son sólidas al clavarse,
## plataformas de una sola cara al caer (llevando al jugador sin soltarlo),
## siguen siendo atravesables colgadas, no regresan al salir de cámara y sí
## vuelven al morir y reaparecer.

const C = preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const ICICLE := preload("res://levels/peak_panic/common/objects/icicle.gd")
const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
const WATER := "res://assets/water/water.json"


func _load_act(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _icicle_by_id(level: Level, target_id: int) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == ICICLE and o.id == target_id:
			return o
	return null


func _disable_bridges(level: Level) -> void:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == BRIDGE:
			o.active = false


func _drop_until_stuck(level: Level, ic: ZoneObject, max_ticks := 240) -> bool:
	ic.loaded = true
	ic.falling = true
	ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
	ic.vy_sub = 0
	for _t in max_ticks:
		ic.step(level)
		if ic.stuck:
			return true
	return false


func _configs() -> Array:
	return [
		["sonic_pie", SonicMoves.new(), false],
		["sonic_rod", SonicMoves.new(), true],
		["tails_pie", TailsMoves.new(), false],
		["tails_rod", TailsMoves.new(), true],
		["knux_pie", KnucklesMoves.new(), false],
		["knux_rod", KnucklesMoves.new(), true],
	]


func _new_player(level: Level, moves: CharacterMoves, rolling: bool, px: int, py: int) -> Player:
	var p := level.add_player(ReplayInput.new(), px, py)
	p.character = moves
	if rolling:
		p.rolling = true
		p.set_roll_radii()
	else:
		p.set_stand_radii()
	p.rings = 5
	return p


func _clear_standing_all(level: Level, ic: ZoneObject) -> void:
	for p: Player in level.players:
		if ic.is_standing(p):
			SolidObject.release(ic, p)
	level.players.clear()


func test_de_pie_encima_clavada_ambos_actos() -> Variant:
	var errors := ""
	for spec in [[1, 162], [2, 218]]:
		var act: int = spec[0]
		var target_id: int = spec[1]
		var level := _load_act(act)
		_disable_bridges(level)
		var ic := _icicle_by_id(level, target_id)
		if ic == null or not _drop_until_stuck(level, ic):
			level.free()
			return "act %d id %d no se clavo" % [act, target_id]
		for cfg in _configs():
			var label: String = cfg[0]
			var p := _new_player(level, cfg[1], cfg[2], ic.x + C.PP_ICICLE_HALF_W, ic.y - 20)
			p.set_pixel_position(ic.x + C.PP_ICICLE_HALF_W, ic.y - p.height_radius)
			p.ysp = 0x100
			p.grounded = false
			ic.step(level)
			for t in 60:
				ic.step(level)
				if not p.grounded or not p.on_object or p.standing_on != ic \
						or p.pixel_y() != ic.y - p.height_radius or p.hurt or p.rings != 5:
					errors += "A%d %s t=%d: gr=%s on=%s py=%d/%d hurt=%s r=%d; " % [
						act, label, t, p.grounded, p.on_object,
						p.pixel_y(), ic.y - p.height_radius, p.hurt, p.rings]
					break
			_clear_standing_all(level, ic)
		level.free()
	return true if errors == "" else errors


func test_de_pie_mientras_cae_y_se_clava_ambos_actos() -> Variant:
	var errors := ""
	for spec in [[1, 162], [2, 218]]:
		var act: int = spec[0]
		var target_id: int = spec[1]
		for cfg in _configs():
			var label: String = cfg[0]
			var level := _load_act(act)
			_disable_bridges(level)
			var ic := _icicle_by_id(level, target_id)
			ic.loaded = true
			ic.falling = true
			ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
			# Velocidad mayor que la gravedad del jugador para comprobar arrastre.
			ic.vy_sub = 0x500
			var p := _new_player(level, cfg[1], cfg[2], ic.x + C.PP_ICICLE_HALF_W, ic.y - 20)
			p.set_pixel_position(ic.x + C.PP_ICICLE_HALF_W, ic.y - p.height_radius)
			p.ysp = 0x100
			p.grounded = false
			ic.step(level)
			if not p.grounded or p.standing_on != ic:
				errors += "A%d %s no aterrizo al caer; " % [act, label]
				level.free()
				continue
			var stuck_ticks := 0
			for t in 200:
				ic.step(level)
				if not p.grounded or not p.on_object or p.standing_on != ic \
						or p.pixel_y() != ic.y - p.height_radius or p.hurt:
					errors += "A%d %s t=%d stuck=%s: gr=%s on=%s py=%d/%d hurt=%s; " % [
						act, label, t, ic.stuck, p.grounded, p.on_object,
						p.pixel_y(), ic.y - p.height_radius, p.hurt]
					break
				if ic.stuck:
					stuck_ticks += 1
					if stuck_ticks >= 10:
						break
			if not ic.stuck:
				errors += "A%d %s no llego a clavarse; " % [act, label]
			level.free()
	return true if errors == "" else errors


func test_frena_por_los_lados_clavada_y_por_debajo_hiere() -> Variant:
	var errors := ""
	for spec in [[1, 162], [2, 218]]:
		var act: int = spec[0]
		var target_id: int = spec[1]
		var level := _load_act(act)
		_disable_bridges(level)
		var ic := _icicle_by_id(level, target_id)
		if not _drop_until_stuck(level, ic):
			level.free()
			return "A%d id %d no se clavo" % [act, target_id]
		for cfg in _configs():
			var label: String = cfg[0]
			# Empuje desde la izquierda.
			var p := _new_player(level, cfg[1], cfg[2], ic.x - 4, ic.y + C.PP_ICICLE_HALF_H)
			p.grounded = true
			p.xsp = 0x400
			p.gsp = 0x400
			ic.step(level)
			if p.xsp != 0 or not p.pushing or p.hurt or p.rings != 5:
				errors += "A%d %s izq: xsp=%d push=%s hurt=%s r=%d; " % [
					act, label, p.xsp, p.pushing, p.hurt, p.rings]
			_clear_standing_all(level, ic)
			# Empuje desde la derecha.
			var pr := _new_player(level, cfg[1], cfg[2], ic.x + C.PP_ICICLE_WIDTH + 4, ic.y + C.PP_ICICLE_HALF_H)
			pr.grounded = true
			pr.xsp = -0x400
			pr.gsp = -0x400
			ic.step(level)
			if pr.xsp != 0 or not pr.pushing or pr.hurt or pr.rings != 5:
				errors += "A%d %s der: xsp=%d push=%s hurt=%s r=%d; " % [
					act, label, pr.xsp, pr.pushing, pr.hurt, pr.rings]
			_clear_standing_all(level, ic)
		# Por debajo con la cabeza tocando la punta clavada: sigue hiriendo.
		var pb := _new_player(level, SonicMoves.new(), false, ic.x + C.PP_ICICLE_HALF_W, ic.y + C.PP_ICICLE_HEIGHT - 4)
		pb.grounded = true
		ic.step(level)
		if not pb.hurt or pb.rings != 0:
			errors += "A%d por debajo no hirio: hurt=%s r=%d; " % [act, pb.hurt, pb.rings]
		level.free()
	return true if errors == "" else errors


func test_cayendo_no_empuja_ni_aplasta_por_lados_ni_debajo() -> Variant:
	var level := _load_act(2)
	_disable_bridges(level)
	var ic := _icicle_by_id(level, 218)
	ic.loaded = true
	ic.falling = true
	ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
	ic.vy_sub = 0
	var ps := _new_player(level, SonicMoves.new(), false, ic.x - 4, ic.y + C.PP_ICICLE_HALF_H)
	ps.grounded = true
	ps.xsp = 0x400
	var pb := _new_player(level, SonicMoves.new(), false, ic.x + C.PP_ICICLE_HALF_W, ic.y + C.PP_ICICLE_HEIGHT - 2)
	pb.grounded = true
	pb.ysp = 0x200
	ic.step(level)
	var ok: bool = (ps.xsp == 0x400 and not ps.pushing and not ps.hurt and not ps.dead
		and pb.ysp == 0x200 and not pb.hurt and not pb.dead)
	var msg := "lado=(xsp=%d push=%s hurt=%s dead=%s) abajo=(ysp=%d hurt=%s dead=%s)" % [
		ps.xsp, ps.pushing, ps.hurt, ps.dead, pb.ysp, pb.hurt, pb.dead]
	level.free()
	return true if ok else msg


func test_colgada_no_se_pisa() -> Variant:
	var level := _load_act(2)
	var ic := _icicle_by_id(level, 218)
	var p := _new_player(level, SonicMoves.new(), false, ic.x + C.PP_ICICLE_HALF_W, ic.y - 20)
	p.set_pixel_position(ic.x + C.PP_ICICLE_HALF_W, ic.y - p.height_radius)
	p.ysp = 0x100
	p.grounded = false
	ic.step(level)
	var ok: bool = not p.grounded and not p.on_object and p.standing_on != ic
	var msg := "colgada se dejo pisar: gr=%s on=%s" % [p.grounded, p.on_object]
	level.free()
	return true if ok else msg


func test_alejar_camara_no_devuelve_y_morir_si() -> Variant:
	var errors := ""
	for spec in [[1, 162], [2, 218]]:
		var act: int = spec[0]
		var target_id: int = spec[1]
		var level := _load_act(act)
		_disable_bridges(level)
		var p := level.add_start_player(ReplayInput.new())
		var ic := _icicle_by_id(level, target_id)
		var spawn_y := ic.spawn_y
		if not _drop_until_stuck(level, ic):
			level.free()
			return "A%d id %d no se clavo" % [act, target_id]
		var stuck_y := ic.y
		# Alejar camara -> se descarga pero conserva clavada e Y.
		ic.mark_obj_gone(ic.spawn_x + 2000, 427)
		if ic.loaded or ic.near_view or not ic.stuck or ic.y != stuck_y:
			errors += "A%d al alejar: loaded=%s near=%s stuck=%s y=%d/%d; " % [
				act, ic.loaded, ic.near_view, ic.stuck, ic.y, stuck_y]
		# Volver camara -> recarga clavada, visible y solida.
		ic.mark_obj_gone(ic.spawn_x - 100, 427)
		if not ic.loaded or not ic.near_view or not ic.stuck or ic.y != stuck_y \
				or ic.visible_parts().is_empty():
			errors += "A%d al volver: loaded=%s near=%s stuck=%s y=%d/%d parts=%d; " % [
				act, ic.loaded, ic.near_view, ic.stuck, ic.y, stuck_y, ic.visible_parts().size()]
		p.set_pixel_position(ic.x + C.PP_ICICLE_HALF_W, ic.y - p.height_radius)
		p.ysp = 0x100
		p.grounded = false
		ic.step(level)
		if not p.grounded or p.standing_on != ic:
			errors += "A%d al volver no es solida; " % act
		# Al morir y reaparecer si vuelve arriba.
		level._respawn(p)
		if ic.stuck or ic.falling or ic.y != spawn_y or ic.vy_sub != 0:
			errors += "A%d al morir no volvio arriba: stuck=%s fall=%s y=%d/%d vy=%d; " % [
				act, ic.stuck, ic.falling, ic.y, spawn_y, ic.vy_sub]
		# Descargada a media caida: al volver sigue cayendo hasta clavarse.
		ic.loaded = true
		ic.falling = true
		ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
		ic.vy_sub = 0
		for _i in 10:
			ic.step(level)
		var mid_y := ic.y
		ic.mark_obj_gone(ic.spawn_x + 2000, 427)
		if ic.loaded or not ic.falling or ic.y != mid_y:
			errors += "A%d media caida al alejar: loaded=%s fall=%s y=%d/%d; " % [
				act, ic.loaded, ic.falling, ic.y, mid_y]
		ic.mark_obj_gone(ic.spawn_x - 100, 427)
		if not ic.loaded or not ic.falling or ic.y != mid_y:
			errors += "A%d media caida al volver: loaded=%s fall=%s y=%d/%d; " % [
				act, ic.loaded, ic.falling, ic.y, mid_y]
		var landed := false
		for _i in 240:
			ic.step(level)
			if ic.stuck:
				landed = true
				break
		if not landed:
			errors += "A%d media caida no termino de clavarse; " % act
		level.free()
	return true if errors == "" else errors


func test_rebote_en_puente_suelta_al_jugador() -> Variant:
	var level := _load_act(1)
	var ic := _icicle_by_id(level, 162)
	ic.loaded = true
	ic.falling = true
	ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
	ic.vy_sub = 0
	var p := _new_player(level, SonicMoves.new(), false, ic.x + C.PP_ICICLE_HALF_W, ic.y - 20)
	p.set_pixel_position(ic.x + C.PP_ICICLE_HALF_W, ic.y - p.height_radius)
	p.ysp = 0x100
	p.grounded = false
	ic.step(level)
	if not p.grounded or p.standing_on != ic:
		level.free()
		return "no iba de pie antes del puente"
	var bounced := false
	for _t in 60:
		ic.step(level)
		if ic.vy_sub < 0:
			bounced = true
			break
	var ok: bool = bounced and not ic.is_standing(p) and not p.on_object \
		and p.standing_on != ic and not p.grounded
	var msg := "bounced=%s is_stand=%s on_obj=%s gr=%s vy=%d" % [
		bounced, ic.is_standing(p), p.on_object, p.grounded, ic.vy_sub]
	level.free()
	return true if ok else msg


func test_impacto_hiere_bajo_la_218_y_respeta_al_de_encima() -> Variant:
	var errors := ""
	var level := _load_act(2)
	_disable_bridges(level)
	var ic := _icicle_by_id(level, 218)
	if ic == null or not _drop_until_stuck(level, ic):
		level.free()
		return "A2 id 218 no se clavo"
	var floor_y := ic.y + C.PP_ICICLE_HEIGHT
	var cx := ic.spawn_x + C.PP_ICICLE_HALF_W
	var chars := [
		["sonic", SonicMoves.new()],
		["tails", TailsMoves.new()],
		["knux", KnucklesMoves.new()],
	]
	for ch in chars:
		var cname: String = ch[0]
		var moves: CharacterMoves = ch[1]
		for dx in [-20, -8, 0, 8, 20]:
			ic.reset_spawn()
			ic.loaded = true
			var victim := _new_player(level, moves, false, cx + dx, floor_y)
			victim.set_pixel_position(cx + dx, floor_y - victim.height_radius)
			victim.grounded = true
			var rider: Player = null
			for _t in 240:
				ic.step(level)
				if ic.falling and rider == null:
					rider = _new_player(level, SonicMoves.new(), false,
						ic.x + C.PP_ICICLE_HALF_W, ic.y - 20)
					rider.set_pixel_position(ic.x + C.PP_ICICLE_HALF_W, ic.y - rider.height_radius)
					rider.ysp = 0x100
					rider.grounded = false
					ic.step(level)
				if ic.stuck:
					break
			if not ic.stuck:
				errors += "%s dx=%d no se clavo; " % [cname, dx]
			elif not victim.hurt or victim.rings != 0 or victim.dead:
				errors += "%s dx=%d: hurt=%s rings=%d dead=%s x=%d; " % [
					cname, dx, victim.hurt, victim.rings, victim.dead, victim.pixel_x()]
			elif rider == null or rider.hurt or rider.rings != 5 \
					or not rider.grounded or rider.standing_on != ic:
				errors += "%s dx=%d rider: null=%s hurt=%s r=%d gr=%s on=%s; " % [
					cname, dx, rider == null,
					rider != null and rider.hurt,
					-1 if rider == null else rider.rings,
					rider != null and rider.grounded,
					rider != null and rider.standing_on == ic]
			_clear_standing_all(level, ic)
	level.free()
	return true if errors == "" else errors
