extends RefCounted
## A540: la tabla de nieve se acopla al piso en CLASSIC y en suave con el mismo
## criterio (minimizar hueco máximo + hueco medio sin hundir puntos, con
## preferencia por el ángulo anterior y paso máximo de 12° por tick; A557).

const PP_RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const PP_BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const H := preload("res://engine/tests/helpers.gd")

const RIDE_TICKS := 2600
const MIN_GE80_TICKS := 1250
## A557 reparte el hueco entre las dos puntas en los cambios de pendiente, así
## que más ticks quedan con menos de 40 % del tramo a <= 2 px (pero el hueco
## máximo baja de 16,38 px a 7,73 px).
const MAX_LT40_TICKS := 130
const MAX_SINK_PX := 1.0
const MAX_TURN_DEG := 12.0


static func _ride(classic: bool, remake: bool) -> Dictionary:
	var prev_style := UserSettings.active().sprite_style
	UserSettings.active().sprite_style = (
		UserSettings.SpriteStyle.REMAKE if remake else UserSettings.SpriteStyle.CLASSIC
	)
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p := level.add_start_player(ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	a._sprite_replacements.load_from_settings(a.skin.body_handle)

	var ge80 := 0
	var lt40 := 0
	var sink_gt1 := 0
	var worst_sink := 0.0
	var max_turn_deg := 0.0
	var jumps12 := 0
	var prev_slant := NAN
	var trace: Array = []

	for t in RIDE_TICKS:
		p.rings = 30
		p.dead = false
		p.invulnerable_time = 0
		if p.grounded and p.gsp < 0x500:
			p.gsp = 0x500
		level.tick()
		a.tick()
		if not p.board.riding:
			break
		if not p.grounded:
			prev_slant = NAN
			continue
		var d := a.current_direction()
		var line := BoardRest.edge_line(d)
		var sp := BoardRest.edge_span(d)
		var c := Vector2(p.pixel_x(), p.pixel_y())
		var ok := 0
		var worst := 0.0
		for k in 21:
			var x := lerpf(sp.x + 1.0, sp.y - 1.0, k / 20.0)
			var at := c + a.sprite.position + Vector2(x, line.x * x + line.y).rotated(a.sprite.rotation)
			var s := BoardRest._ground_at(p, at.x, at.y)
			if is_nan(s):
				continue
			if absf(s - at.y) <= BoardRest.EDGE_CONTACT:
				ok += 1
			worst = minf(worst, s - at.y)
		var frac := float(ok) / 21.0
		if frac >= 0.8:
			ge80 += 1
		if frac < 0.4:
			lt40 += 1
		worst_sink = minf(worst_sink, worst)
		if worst < -MAX_SINK_PX:
			sink_gt1 += 1
		var slant := atan(line.x) + a.sprite.rotation
		if not is_nan(prev_slant):
			var ddeg := rad_to_deg(absf(angle_difference(prev_slant, slant)))
			max_turn_deg = maxf(max_turn_deg, ddeg)
			if ddeg > MAX_TURN_DEG:
				jumps12 += 1
		prev_slant = slant
		trace.append([a.anim, a.sprite.rotation, a.sprite.position])

	level.free()
	UserSettings.active().sprite_style = prev_style
	return {
		"ge80": ge80,
		"lt40": lt40,
		"sink_gt1": sink_gt1,
		"worst_sink": worst_sink,
		"max_turn_deg": max_turn_deg,
		"jumps12": jumps12,
		"trace": trace,
	}


func test_contacto_giro_y_sin_hundir_en_todos_los_modos() -> Variant:
	var bad: Array[String] = []
	for remake: bool in [false, true]:
		var rc := _ride(true, remake)
		var rs := _ride(false, remake)
		var tag := "remake" if remake else "classic_sprites"
		for pair: Array in [["classic", rc], ["smooth", rs]]:
			var mode: String = pair[0]
			var r: Dictionary = pair[1]
			if int(r["ge80"]) < MIN_GE80_TICKS:
				bad.append("%s/%s: ge80=%d < %d" % [tag, mode, r["ge80"], MIN_GE80_TICKS])
			if int(r["lt40"]) > MAX_LT40_TICKS:
				bad.append("%s/%s: lt40=%d > %d" % [tag, mode, r["lt40"], MAX_LT40_TICKS])
			if int(r["sink_gt1"]) > 0:
				bad.append("%s/%s: sink_gt1=%d (worst=%.2f)" % [tag, mode, r["sink_gt1"], r["worst_sink"]])
			if int(r["jumps12"]) > 0:
				bad.append("%s/%s: jumps12=%d (max=%.2f°)" % [tag, mode, r["jumps12"], r["max_turn_deg"]])
		if rc["trace"] != rs["trace"]:
			bad.append("%s: CLASSIC y suave difieren" % tag)
	return true if bad.is_empty() else "; ".join(bad)


func test_sin_suelo_en_una_punta_sigue_ajustando_altura() -> Variant:
	var cmap := H.flat_floor_map()
	# Quitar suelo desde la columna 20 (x=320) para que la punta derecha quede al aire.
	cmap.fill_rect(20, 10, 108, 6, LevelCollisionMap.EMPTY)
	var p := H.make_player(cmap, ReplayInput.new())
	p.board.riding = true
	p.board.pose = PlayerBoard.POSE_FLAT
	p.ground_angle = 0
	p.grounded = true
	# Elevar artificialmente 4 px por encima del borde derecho del suelo (y=160).
	p.set_pixel_position(318, 160 - p.height_radius - 1 - 4)
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = true
	a.tick()
	var d := a.current_direction()
	var line := BoardRest.edge_line(d)
	var sp := BoardRest.edge_span(d)
	var left_pt := Vector2(p.pixel_x(), p.pixel_y()) + a.sprite.position \
			+ Vector2(sp.x + 1.0, line.x * (sp.x + 1.0) + line.y).rotated(a.sprite.rotation)
	var right_pt := Vector2(p.pixel_x(), p.pixel_y()) + a.sprite.position \
			+ Vector2(sp.y - 1.0, line.x * (sp.y - 1.0) + line.y).rotated(a.sprite.rotation)
	var s_left := BoardRest._ground_at(p, left_pt.x, left_pt.y)
	var s_right := BoardRest._ground_at(p, right_pt.x, right_pt.y)
	var bad: Array[String] = []
	if is_nan(s_left):
		bad.append("la punta izquierda debía tener suelo")
	elif absf(s_left - left_pt.y) > BoardRest.EDGE_CONTACT:
		bad.append("punta izquierda separada %.2f px del suelo" % (s_left - left_pt.y))
	if not is_nan(s_right):
		bad.append("la punta derecha no debía tener suelo")
	p.free()
	return true if bad.is_empty() else "; ".join(bad)
