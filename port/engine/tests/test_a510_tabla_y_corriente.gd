extends RefCounted
## A510: la tabla no tiembla en las cuestas rectas de Peak Panic 2 (ni en giro
## clásico ni en suave) y las corrientes de Wood Works usan ANIM_HURT.

const PP_RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const PP_BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const WW_ACT := "res://levels/wood_works/act_1/wood_works_1.tscn"
const SLIDE := preload("res://levels/wood_works/common/objects/water_slide.gd")

const RIDE_TICKS := 1500
const CORNER_MARGIN_TICKS := 5
const MIN_STRAIGHT_TICKS := 300
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var out := state.duplicate_state()
		state.jump_pressed = false
		return out


static func _angle_diff(a: int, b: int) -> int:
	var d := absi((a - b) & 0xFF)
	return mini(d, 256 - d)


static func _check_board(classic: bool) -> Variant:
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p := level.add_start_player(ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	p.invincible = true

	var segments: Array = []
	var current: Array = []
	var seg_angle := -1
	var seg_slope := NAN
	var max_pos_diff := 0.0
	var max_turn_diff := 0
	var prev_slant := NAN

	for t in RIDE_TICKS:
		level.tick()
		a.tick()
		var on_board := p.grounded and p.board.riding \
				and SonicSkin.BOARD_GROUND_POSES.has(a.anim)
		if not on_board:
			prev_slant = NAN
			if not current.is_empty():
				segments.append(current)
				current = []
				seg_angle = -1
				seg_slope = NAN
			continue
		var d := a.current_direction()
		var raw := BoardRest.rest_on_ground(p, d, clampi(a.frame, 0, d.frame_count() - 1),
				prev_slant)
		prev_slant = atan(BoardRest.edge_line(d).x) + a.sprite.rotation
		var raw_pos := Vector2(raw.y, raw.z).round()
		var drawn_pos := a.sprite.position - Vector2(a.skin.draw_shift(p, a.anim))
		var pos_diff := maxf(absf(drawn_pos.x - raw_pos.x), absf(drawn_pos.y - raw_pos.y))
		var turn_diff := _angle_diff(a.rotation_angle, int(raw.x))
		max_pos_diff = maxf(max_pos_diff, pos_diff)
		max_turn_diff = maxi(max_turn_diff, turn_diff)
		# A557: la tabla empieza a girar cuando su punta pisa la cuesta, antes de
		# que cambie p.ground_angle bajo el centro, así que también se corta el
		# tramo recto si cambia la pendiente real del terreno bajo la tabla.
		var slope := BoardRest.ground_slope(p)
		var slope_changed := is_nan(slope) != is_nan(seg_slope) \
				or (not is_nan(slope) and absf(slope - seg_slope) > 1.0)
		if seg_angle == -1 or _angle_diff(p.ground_angle, seg_angle) > 1 or slope_changed:
			if not current.is_empty():
				segments.append(current)
				current = []
			seg_angle = p.ground_angle
			seg_slope = slope
		current.append({"t": t, "pos": a.sprite.position, "turn": a.rotation_angle,
				"ga": p.ground_angle, "x": p.pixel_x()})
	if not current.is_empty():
		segments.append(current)
	level.free()

	var measured := 0
	var dy_reversals := 0
	var turn_reversals := 0
	var bad: Array[String] = []
	for seg: Array in segments:
		if seg.size() <= CORNER_MARGIN_TICKS * 2 + 2:
			continue
		var prev_dy_sign := 0
		var prev_turn_sign := 0
		for i in range(CORNER_MARGIN_TICKS, seg.size() - CORNER_MARGIN_TICKS):
			measured += 1
			var prev: Dictionary = seg[i - 1]
			var cur: Dictionary = seg[i]
			var dy: float = cur["pos"].y - prev["pos"].y
			var dt := ((int(cur["turn"]) - int(prev["turn"]) + 128) & 0xFF) - 128
			if dy != 0.0:
				var s := 1 if dy > 0.0 else -1
				if prev_dy_sign != 0 and s != prev_dy_sign:
					dy_reversals += 1
					bad.append("altura t=%d x=%d ga=%d %s->%s" % [cur["t"], cur["x"], cur["ga"],
							prev["pos"], cur["pos"]])
				prev_dy_sign = s
			if dt != 0:
				var s := 1 if dt > 0 else -1
				if prev_turn_sign != 0 and s != prev_turn_sign:
					turn_reversals += 1
					bad.append("giro t=%d x=%d ga=%d %d->%d" % [cur["t"], cur["x"], cur["ga"],
							prev["turn"], cur["turn"]])
				prev_turn_sign = s

	if measured < MIN_STRAIGHT_TICKS:
		bad.append("pocos ticks en cuesta recta: %d" % measured)
	if max_pos_diff > 1.0:
		bad.append("se separa %.1f px del apoyo puro" % max_pos_diff)
	if max_turn_diff > 2:
		bad.append("difiere %d unidades del giro puro" % max_turn_diff)
	if bad.is_empty():
		return true
	return "classic=%s ticks=%d dy_rev=%d turn_rev=%d: %s" % [
		classic, measured, dy_reversals, turn_reversals, "; ".join(bad.slice(0, 10))
	]


func test_tabla_no_se_sacude_en_cuesta_recta_clasico() -> Variant:
	return _check_board(true)


func test_tabla_no_se_sacude_en_cuesta_recta_suave() -> Variant:
	return _check_board(false)


func test_apoyo_se_reinicia_al_saltar_pose_y_recolocar() -> Variant:
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p := level.add_start_player(ReplayInput.new())
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = false
	p.invincible = true
	var bad: Array[String] = []
	for t in 30:
		level.tick()
		a.tick()
	if not a._has_edge_rest:
		bad.append("no guarda apoyo en la tabla")
	# Cambiar de pose reinicia el apoyo.
	a.set_animation(PlayerAnimator.ANIM_IDLE)
	if a._has_edge_rest:
		bad.append("set_animation no reinicia el apoyo")
	# Volver a la tabla y saltar lo reinicia.
	a.tick()
	if not a._has_edge_rest:
		bad.append("no vuelve a guardar apoyo")
	p.grounded = false
	a.tick()
	if a._has_edge_rest:
		bad.append("saltar no reinicia el apoyo")
	level.free()
	return true if bad.is_empty() else "; ".join(bad)


static func _open_ww(pad: InputSource, character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(WW_ACT) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, pad)
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close_ww(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _slides(level: Level) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == SLIDE)


static func _longest_run(level: Level) -> Dictionary:
	var zones: Array = _slides(level)[0].slides.zones
	var best: Rect2i = zones[0][1]
	var best_side := 1 if zones[0][0] == SLIDE.Piece.RIGHT else -1
	for z: Array in zones:
		var r: Rect2i = z[1]
		if r.size.x > best.size.x:
			best = r
			best_side = 1 if z[0] == SLIDE.Piece.RIGHT else -1
	return {"rect": best, "side": best_side}


static func _enter_slide(level: Level, p: Player, run: Dictionary) -> bool:
	var r: Rect2i = run["rect"]
	var side: int = run["side"]
	p.set_pixel_position(r.position.x + 20 if side > 0 else r.end.x - 20, r.position.y + 10)
	p.rolling = false
	p.jumping = false
	p.set_stand_radii()
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	for o: LevelObject in level.platforms + level.zone_objects:
		o.set_standing(p, false)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.move_lock = 0
	level.camera.reset_to_target()
	var slide: LevelObject = _slides(level)[0]
	for i in 90:
		level.tick()
		if slide.is_sliding(p):
			return true
	return false


func test_corriente_usa_anim_hurt_y_sale() -> Variant:
	var bad: Array[String] = []
	for character: String in CHARACTERS:
		var pad := Pad.new()
		var scene := _open_ww(pad, character)
		if scene == null:
			bad.append("%s: no carga WW1" % character)
			continue
		var level: Level = scene.level
		var p: Player = scene.player
		var a := p.get_node("Animator") as PlayerAnimator
		p.invincible = true
		var run := _longest_run(level)
		if not _enter_slide(level, p, run):
			bad.append("%s: no entra en la corriente" % character)
			_close_ww(scene)
			continue
		a.tick()
		if not p.sliding or a.anim != PlayerAnimator.ANIM_HURT:
			bad.append("%s: en corriente sliding=%s anim=%d" % [character, p.sliding, a.anim])
		# En el aire, sliding no fuerza ANIM_HURT.
		var air_anim := -1
		pad.state.jump_pressed = true
		pad.state.jump_held = true
		level.tick()
		a.tick()
		air_anim = a.anim
		if p.sliding or air_anim == PlayerAnimator.ANIM_HURT:
			bad.append("%s: tras salir sliding=%s anim=%d" % [character, p.sliding, air_anim])
		_close_ww(scene)
	return true if bad.is_empty() else "; ".join(bad)


func test_corriente_morir_o_reiniciar_limpia_sliding() -> Variant:
	var bad: Array[String] = []
	var pad := Pad.new()
	var scene := _open_ww(pad, "sonic")
	if scene == null:
		return "no carga WW1"
	var level: Level = scene.level
	var p: Player = scene.player
	var slide: LevelObject = _slides(level)[0]
	var run := _longest_run(level)
	# reset_spawn limpia sliding.
	if not _enter_slide(level, p, run) or not p.sliding:
		bad.append("no entra para reset_spawn")
	slide.reset_spawn()
	if p.sliding:
		bad.append("reset_spawn deja sliding=true")
	# reset_abilities limpia sliding.
	p.sliding = true
	p.reset_abilities()
	if p.sliding:
		bad.append("reset_abilities deja sliding=true")
	# Morir dentro de la corriente limpia sliding.
	if not _enter_slide(level, p, run) or not p.sliding:
		bad.append("no entra para muerte")
	p.dead = true
	level.tick()
	if p.sliding:
		bad.append("morir deja sliding=true")
	_close_ww(scene)
	return true if bad.is_empty() else "; ".join(bad)
