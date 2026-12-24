extends RefCounted
## A46: polvo de Sonic (peel-out, frenado y spindash) y dirección de ANIM_SKID.

const C = preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(400, 240)

const DUST := 462
const SPINDASH_DUST := 344


class HoldInput:
	extends InputSource
	var left := false
	var right := false
	var up := false
	var down := false
	var jump := false
	var _prev_jump := false

	func poll() -> InputState:
		var s := InputState.new()
		s.left = left
		s.right = right
		s.up = up
		s.down = down
		s.jump_held = jump
		s.jump_pressed = jump and not _prev_jump
		_prev_jump = jump
		return s


func _scene(input: InputSource = null) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, input if input != null else ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.setup(level)
	return v


func _land(level: Level, v: LevelObjectsView, ticks := 240) -> void:
	for _i in ticks:
		level.tick()
		v.tick()


func _texture(handle: int, anim: int, frame := 0, direction := 0) -> Texture2D:
	return PlayerAnimationData.for_object(handle).get_direction(anim, direction).textures[frame]


# 1. Polvo del peel-out (Effects_Dust01, 462): delante de Sonic (Z_FRONT),
# alfa BLEND 100 ((128 - 100) / 128) y posición respecto a los pies en ambos sentidos.
func test_polvo_peelout_capa_alfa_y_posicion() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var want_alpha := (128.0 - 100.0) / 128.0
	var bad: Array = []

	for facing_left: bool in [false, true]:
		p.facing_left = facing_left
		p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), facing_left)
		v.tick()
		var dusts := pe.of_handle(DUST)
		if dusts.size() != 1:
			bad.append("peelout facing_left=%s: %d polvos" % [str(facing_left), dusts.size()])
		else:
			var fx: PlayerEffects.Fx = dusts[0]
			var want_pos := Vector2(p.pixel_x(), p.pixel_y() + p.height_radius
				+ PlayerAnimator.FLOOR_GAP + (C.PEELOUT_DUST_OFFSET_Y - PlayerEffects.FUSION_FOOT_OFFSET_Y))
			var want_dirs := [0, 2, 4] if facing_left else [10, 12, 14]
			if fx.sprite.z_index != PlayerEffects.Z_FRONT:
				bad.append("peelout facing_left=%s z=%d (esperado %d)" % [
					str(facing_left), fx.sprite.z_index, PlayerEffects.Z_FRONT])
			if not is_equal_approx(fx.sprite.modulate.a, want_alpha):
				bad.append("peelout facing_left=%s alfa=%.4f (esperado %.4f)" % [
					str(facing_left), fx.sprite.modulate.a, want_alpha])
			if fx.sprite.position != want_pos:
				bad.append("peelout facing_left=%s pos=%s (esperada %s)" % [
					str(facing_left), str(fx.sprite.position), str(want_pos)])
			if not want_dirs.has(fx.direction):
				bad.append("peelout facing_left=%s dir=%d (esperada en %s)" % [
					str(facing_left), fx.direction, str(want_dirs)])
		for _i in 60:
			v.tick()

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2. Polvo del frenado (Effects_Dust01, 462): delante de Sonic (Z_FRONT),
# alfa BLEND 100, posición respecto a los pies y dirección par de {6,7,8} / {5,6,7}.
func test_polvo_frenado_capa_alfa_y_posicion() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var want_alpha := (128.0 - 100.0) / 128.0
	var bad: Array = []

	for facing_left: bool in [false, true]:
		p.gsp = -0x600 if facing_left else 0x600
		p.facing_left = facing_left
		inp.right = facing_left
		inp.left = not facing_left
		var fx: PlayerEffects.Fx = null
		var spawn_player_pos := Vector2i.ZERO
		for _i in 6:
			level.tick()
			v.tick()
			var dusts := pe.of_handle(DUST)
			if not dusts.is_empty():
				fx = dusts[0]
				spawn_player_pos = Vector2i(p.pixel_x(), p.pixel_y())
				break
		if fx == null:
			bad.append("frenado facing_left=%s: no salió polvo" % str(facing_left))
		else:
			var want_pos := Vector2(spawn_player_pos.x, spawn_player_pos.y + p.height_radius
				+ PlayerAnimator.FLOOR_GAP + (PlayerEffects.SKID_DUST_OFFSET.y - PlayerEffects.FUSION_FOOT_OFFSET_Y))
			var want_dirs := [4, 6] if facing_left else [6, 8]
			if fx.sprite.z_index != PlayerEffects.Z_FRONT:
				bad.append("frenado facing_left=%s z=%d (esperado %d)" % [
					str(facing_left), fx.sprite.z_index, PlayerEffects.Z_FRONT])
			if not is_equal_approx(fx.sprite.modulate.a, want_alpha):
				bad.append("frenado facing_left=%s alfa=%.4f (esperado %.4f)" % [
					str(facing_left), fx.sprite.modulate.a, want_alpha])
			if fx.sprite.position.distance_to(want_pos) > 2.0:
				bad.append("frenado facing_left=%s pos=%s (esperada cerca de %s)" % [
					str(facing_left), str(fx.sprite.position), str(want_pos)])
			if not want_dirs.has(fx.direction) or fx.sprite.texture != _texture(DUST, 4, 0, fx.direction):
				bad.append("frenado facing_left=%s dir=%d (esperada en %s)" % [
					str(facing_left), fx.direction, str(want_dirs)])
		inp.left = false
		inp.right = false
		p.gsp = 0
		p.xsp = 0
		for _i in 60:
			level.tick()
			v.tick()

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3. Polvo del spindash (Active 66, 344): delante (Z_FRONT), alfa 1.0 y su base
# coincide exactamente con los pies de Sonic en ambos sentidos.
func test_polvo_spindash_base_igual_pies_de_sonic() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var animator := p.get_node_or_null("Animator") as PlayerAnimator
	if animator == null:
		v.free()
		sc.free()
		return "falta el Animator del jugador"

	p.facing_left = false
	inp.down = true
	level.tick()
	v.tick()
	inp.jump = true
	level.tick()
	v.tick()
	var bad: Array = []

	for facing_left: bool in [false, true]:
		p.facing_left = facing_left
		animator.tick()
		v.tick()
		var sd := pe.of_handle(SPINDASH_DUST)
		if not p.spindash or sd.size() != 1:
			bad.append("spindash facing_left=%s: sprites=%d" % [str(facing_left), sd.size()])
			continue
		var fx: PlayerEffects.Fx = sd[0]
		var want_x := p.pixel_x() + (5 if facing_left else -4)
		var want_dir := 0 if facing_left else 16
		var sonic_feet_y := p.pixel_y() + int(animator.sprite.position.y) + PlayerAnimator.foot_line(animator.current_direction())
		var dust_base_y := int(fx.sprite.position.y) + PlayerAnimator.foot_line(fx.data)
		var expected_feet_y := p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP
		if fx.sprite.z_index != PlayerEffects.Z_FRONT:
			bad.append("spindash facing_left=%s z=%d (esperado %d)" % [
				str(facing_left), fx.sprite.z_index, PlayerEffects.Z_FRONT])
		if not is_equal_approx(fx.sprite.modulate.a, 1.0):
			bad.append("spindash facing_left=%s alfa=%.4f (esperado 1.0)" % [
				str(facing_left), fx.sprite.modulate.a])
		if int(fx.sprite.position.x) != want_x or fx.direction != want_dir:
			bad.append("spindash facing_left=%s x=%d (esperada %d), dir=%d (esperada %d)" % [
				str(facing_left), int(fx.sprite.position.x), want_x, fx.direction, want_dir])
		if dust_base_y != sonic_feet_y or dust_base_y != expected_feet_y:
			bad.append("spindash facing_left=%s base=%d, pies=%d, esperado=%d" % [
				str(facing_left), dust_base_y, sonic_feet_y, expected_feet_y])

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 4. ANIM_SKID (16, F9 #850-#853): mirando a la izquierda al frenar yendo a la
# derecha, y mirando a la derecha al frenar yendo a la izquierda.
func test_anim_skid_direccion_ambos_sentidos() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var animator := p.get_node_or_null("Animator") as PlayerAnimator
	if animator == null:
		v.free()
		sc.free()
		return "falta el Animator del jugador"
	var bad: Array = []

	# Frenando hacia la derecha -> DIR_LEFT.
	p.gsp = 0x600
	p.facing_left = false
	inp.left = true
	inp.right = false
	level.tick()
	animator.tick()
	if animator.anim != PlayerAnimator.ANIM_SKID:
		bad.append("frenado der: anim=%d (esperada %d)" % [animator.anim, PlayerAnimator.ANIM_SKID])
	if PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_SKID) != PlayerAnimator.DIR_LEFT \
			or animator.drawn_direction() != PlayerAnimator.DIR_LEFT:
		bad.append("frenado der: dir=%d, drawn=%d (esperado %d)" % [
			PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_SKID),
			animator.drawn_direction(), PlayerAnimator.DIR_LEFT])

	# Frenando hacia la izquierda -> DIR_RIGHT.
	p.gsp = -0x600
	p.facing_left = true
	inp.left = false
	inp.right = true
	level.tick()
	animator.tick()
	if animator.anim != PlayerAnimator.ANIM_SKID:
		bad.append("frenado izq: anim=%d (esperada %d)" % [animator.anim, PlayerAnimator.ANIM_SKID])
	if PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_SKID) != PlayerAnimator.DIR_RIGHT \
			or animator.drawn_direction() != PlayerAnimator.DIR_RIGHT:
		bad.append("frenado izq: dir=%d, drawn=%d (esperado %d)" % [
			PlayerAnimator.direction_for(p, PlayerAnimator.ANIM_SKID),
			animator.drawn_direction(), PlayerAnimator.DIR_RIGHT])

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
