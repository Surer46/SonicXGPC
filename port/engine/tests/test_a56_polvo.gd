extends RefCounted
## A56: dispersión, velocidad, altura y capa del polvo de peel-out y frenado
## (Effects_Dust01, handle 462).

const C = preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(400, 240)

const DUST := 462
const SAMPLE_COUNT := 200
const CHECK_TICKS := 40
const DIST_TOLERANCE := 1.0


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


func _land(level: Level, v: LevelObjectsView = null, ticks := 240) -> void:
	for _i in ticks:
		level.tick()
		if v != null:
			v.tick()


func _texture(handle: int, anim: int, frame := 0, direction := 0) -> Texture2D:
	return PlayerAnimationData.for_object(handle).get_direction(anim, direction).textures[frame]


func _vel_to_fusion_dir(vx: float, vy: float) -> int:
	var deg := rad_to_deg(atan2(-vy, vx))
	if deg < 0.0:
		deg += 360.0
	return int(round(deg / 11.25)) % 32


func _expected_delta(dir: int, dist: float) -> Vector2:
	var rad := float(dir) * (TAU / 32.0)
	return Vector2(cos(rad) * dist, -sin(rad) * dist)


# 1. Peel-out: 200 nubes en cada sentido. Solo salen direcciones de la lista,
# salen todas, la imagen usa la par más cercana (menor en empate), y tras 40 ticks
# avanzan 45 px (±1 px) en el ángulo de su dirección.
func test_peelout_200_nubes_direcciones_y_desplazamiento() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var bad: Array = []

	for facing_left: bool in [false, true]:
		var allowed: Array[int] = PlayerEffects.PEELOUT_DUST_DIRS_LEFT if facing_left \
			else PlayerEffects.PEELOUT_DUST_DIRS_RIGHT
		var seen := {}
		var batch: Array = []
		p.facing_left = facing_left
		for _i in SAMPLE_COUNT:
			p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), facing_left)
		v.tick()
		var dusts := pe.of_handle(DUST)
		if dusts.size() != SAMPLE_COUNT:
			bad.append("peelout facing_left=%s: %d nubes (esperadas %d)" % [
				str(facing_left), dusts.size(), SAMPLE_COUNT])
			break
		for fx: PlayerEffects.Fx in dusts:
			var d := _vel_to_fusion_dir(fx.vx, fx.vy)
			if not allowed.has(d):
				bad.append("peelout facing_left=%s: dir %d fuera de %s" % [
					str(facing_left), d, str(allowed)])
				break
			var want_sprite_dir := d - (d % 2)
			if fx.direction != want_sprite_dir or fx.sprite.texture != _texture(DUST, 4, 0, want_sprite_dir):
				bad.append("peelout facing_left=%s: dir=%d usó sprite dir=%d (esperada %d)" % [
					str(facing_left), d, fx.direction, want_sprite_dir])
				break
			seen[d] = true
			batch.append({"fx": fx, "dir": d, "p0": fx.sprite.position})
		for d: int in allowed:
			if not seen.has(d):
				bad.append("peelout facing_left=%s: faltó la dirección %d en %d nubes" % [
					str(facing_left), d, SAMPLE_COUNT])
		for _t in CHECK_TICKS:
			v.tick()
		for item: Dictionary in batch:
			var fx: PlayerEffects.Fx = item["fx"]
			var d: int = item["dir"]
			var p0: Vector2 = item["p0"]
			var got_delta := fx.sprite.position - p0
			var want_delta := _expected_delta(d, 45.0)
			if got_delta.distance_to(want_delta) > DIST_TOLERANCE:
				bad.append("peelout facing_left=%s dir=%d: delta=%s (esperado %s)" % [
					str(facing_left), d, str(got_delta), str(want_delta)])
				break
		for _t in 20:
			v.tick()

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2. Frenado: 200 nubes en cada sentido. Solo salen direcciones de la lista,
# salen todas, la imagen usa la par más cercana (menor en empate), y tras 40 ticks
# avanzan 20 px (±1 px) en el ángulo de su dirección.
func test_frenado_200_nubes_direcciones_y_desplazamiento() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var anchor_x := p.pixel_x()
	var anchor_y := p.pixel_y()
	var bad: Array = []

	for facing_left: bool in [false, true]:
		var allowed: Array[int] = PlayerEffects.SKID_DUST_DIRS_LEFT if facing_left \
			else PlayerEffects.SKID_DUST_DIRS_RIGHT
		var seen := {}
		var tracked := {}
		var checked := 0
		var spawned := 0
		inp.right = facing_left
		inp.left = not facing_left

		var guard := 0
		while checked < SAMPLE_COUNT and guard < 2500:
			guard += 1
			if spawned < SAMPLE_COUNT:
				p.set_pixel_position(anchor_x, anchor_y)
				p.grounded = true
				p.gsp = -0x600 if facing_left else 0x600
				p.facing_left = facing_left
			else:
				inp.left = false
				inp.right = false
				p.gsp = 0
			level.tick()
			v.tick()
			for fx: PlayerEffects.Fx in pe.of_handle(DUST):
				if not tracked.has(fx) and spawned < SAMPLE_COUNT:
					spawned += 1
					var d := _vel_to_fusion_dir(fx.vx, fx.vy)
					if not allowed.has(d):
						bad.append("frenado facing_left=%s: dir %d fuera de %s" % [
							str(facing_left), d, str(allowed)])
						guard = 9999
						break
					var want_sprite_dir := d - (d % 2)
					if fx.direction != want_sprite_dir or fx.sprite.texture != _texture(DUST, 4, 0, want_sprite_dir):
						bad.append("frenado facing_left=%s: dir=%d usó sprite dir=%d (esperada %d)" % [
							str(facing_left), d, fx.direction, want_sprite_dir])
						guard = 9999
						break
					seen[d] = true
					tracked[fx] = {"dir": d, "p0": fx.sprite.position, "done": false}
				elif tracked.has(fx) and not tracked[fx]["done"] and fx.age == CHECK_TICKS + 1:
					var info: Dictionary = tracked[fx]
					info["done"] = true
					checked += 1
					var got_delta := fx.sprite.position - (info["p0"] as Vector2)
					var want_delta := _expected_delta(info["dir"], 20.0)
					if got_delta.distance_to(want_delta) > DIST_TOLERANCE:
						bad.append("frenado facing_left=%s dir=%d: delta=%s (esperado %s)" % [
							str(facing_left), info["dir"], str(got_delta), str(want_delta)])
						guard = 9999
						break

		if checked < SAMPLE_COUNT and bad.is_empty():
			bad.append("frenado facing_left=%s: solo se comprobaron %d/%d nubes" % [
				str(facing_left), checked, SAMPLE_COUNT])
		for d: int in allowed:
			if not seen.has(d):
				bad.append("frenado facing_left=%s: faltó la dirección %d en %d nubes" % [
					str(facing_left), d, SAMPLE_COUNT])
		inp.left = false
		inp.right = false
		p.gsp = 0
		for _t in 60:
			level.tick()
			v.tick()

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3. Cargando un peel-out 60 ticks (una vez empieza a emitir polvo), las nubes
# vivas ocupan más de 40 px de ancho (antes quedaban en un solo camino estrecho).
func test_peelout_60_ticks_dispersion_ancho() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var bad: Array = []

	for facing_left: bool in [false, true]:
		p.facing_left = facing_left
		p.gsp = 0
		p.xsp = 0
		inp.up = true
		inp.jump = true
		level.tick()
		v.tick()
		inp.jump = false
		# Esperar el umbral de carga del peel-out hasta la primera nube (CS.G > 40).
		for _w in 60:
			if not pe.of_handle(DUST).is_empty():
				break
			level.tick()
			v.tick()
		for _t in 60:
			level.tick()
			v.tick()
		var dusts := pe.of_handle(DUST)
		if dusts.is_empty():
			bad.append("peelout 60 ticks facing_left=%s: sin nubes vivas" % str(facing_left))
		else:
			var min_x := INF
			var max_x := -INF
			for fx: PlayerEffects.Fx in dusts:
				min_x = minf(min_x, fx.sprite.position.x)
				max_x = maxf(max_x, fx.sprite.position.x)
			var span := max_x - min_x
			if span <= 40.0:
				bad.append("peelout 60 ticks facing_left=%s: ancho=%.2f px (esperado > 40)" % [
					str(facing_left), span])
		inp.up = false
		p.character.peelout.active = false
		p.gsp = 0
		p.xsp = 0
		for _t in 60:
			level.tick()
			v.tick()

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 4. Altura inicial respecto a los pies (+22 peel-out, +19 frenado de pie) y capa Z_FRONT.
func test_altura_pies_y_capa_z_front() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var bad: Array = []

	var feet_y := p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP
	if feet_y != p.pixel_y() + 20:
		bad.append("pies de pie en %d (esperado %d)" % [feet_y, p.pixel_y() + 20])

	for facing_left: bool in [false, true]:
		p.facing_left = facing_left
		p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), facing_left)
		v.tick()
		var dusts := pe.of_handle(DUST)
		if dusts.size() != 1:
			bad.append("peelout altura facing_left=%s: %d nubes" % [str(facing_left), dusts.size()])
		else:
			var fx: PlayerEffects.Fx = dusts[0]
			var want_y := feet_y + (C.PEELOUT_DUST_OFFSET_Y - PlayerEffects.FUSION_FOOT_OFFSET_Y)
			if int(fx.sprite.position.y) != want_y or int(fx.sprite.position.y) != p.pixel_y() + 22:
				bad.append("peelout facing_left=%s y=%d (esperado %d)" % [
					str(facing_left), int(fx.sprite.position.y), want_y])
			if fx.sprite.z_index != PlayerEffects.Z_FRONT:
				bad.append("peelout facing_left=%s z=%d (esperado %d)" % [
					str(facing_left), fx.sprite.z_index, PlayerEffects.Z_FRONT])
		for _t in 60:
			v.tick()

	for facing_left: bool in [false, true]:
		p.gsp = -0x600 if facing_left else 0x600
		p.facing_left = facing_left
		inp.right = facing_left
		inp.left = not facing_left
		var fx: PlayerEffects.Fx = null
		var spawn_py := 0
		var spawn_hr := 0
		for _t in 6:
			level.tick()
			v.tick()
			var dusts := pe.of_handle(DUST)
			if not dusts.is_empty():
				fx = dusts[0]
				spawn_py = p.pixel_y()
				spawn_hr = p.height_radius
				break
		if fx == null:
			bad.append("frenado altura facing_left=%s: sin nube" % str(facing_left))
		else:
			var want_y := spawn_py + spawn_hr + PlayerAnimator.FLOOR_GAP \
				+ (PlayerEffects.SKID_DUST_OFFSET.y - PlayerEffects.FUSION_FOOT_OFFSET_Y)
			if int(fx.sprite.position.y) != want_y or int(fx.sprite.position.y) != spawn_py + 19:
				bad.append("frenado facing_left=%s y=%d (esperado %d)" % [
					str(facing_left), int(fx.sprite.position.y), want_y])
			if fx.sprite.z_index != PlayerEffects.Z_FRONT:
				bad.append("frenado facing_left=%s z=%d (esperado %d)" % [
					str(facing_left), fx.sprite.z_index, PlayerEffects.Z_FRONT])
		inp.left = false
		inp.right = false
		p.gsp = 0
		for _t in 60:
			level.tick()
			v.tick()

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 5. Determinismo: dos partidas iguales producen exactamente el mismo dibujo
# (semilla fija propia) y el estado de simulación / RNG del nivel no cambia con vista.
func test_determinismo_y_replay_intacto() -> Variant:
	var run_sample := func(with_view: bool) -> Dictionary:
		var inp := HoldInput.new()
		var sc := _scene(inp)
		var level: Level = sc.level
		var p: Player = sc.player
		var v: LevelObjectsView = _view(level) if with_view else null
		_land(level, v)
		# Carga de peel-out 50 ticks.
		inp.up = true
		inp.jump = true
		level.tick()
		if v != null:
			v.tick()
		inp.jump = false
		for _t in 49:
			level.tick()
			if v != null:
				v.tick()
		inp.up = false
		# Suelta y frena.
		level.tick()
		if v != null:
			v.tick()
		inp.left = true
		for _t in 20:
			level.tick()
			if v != null:
				v.tick()
		var draw_snap: Array = []
		if v != null:
			for fx: PlayerEffects.Fx in v.player_effects.of_handle(DUST):
				draw_snap.append([fx.sprite.position, fx.vx, fx.vy, fx.direction, fx.sprite.z_index])
		var sim_snap := [
			p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp, p.facing_left, p.character.peelout.active,
			level.next_random(10000),
		]
		if v != null:
			v.free()
		sc.free()
		return {"draw": draw_snap, "sim": sim_snap}

	var a: Dictionary = run_sample.call(true)
	var b: Dictionary = run_sample.call(true)
	var no_view: Dictionary = run_sample.call(false)
	var bad: Array = []
	if a["draw"].is_empty():
		bad.append("la corrida con vista no generó polvo")
	if a["draw"] != b["draw"]:
		bad.append("dos partidas iguales dieron distinto dibujo de polvo")
	if a["sim"] != no_view["sim"]:
		bad.append("la vista alteró la simulación o el RNG del nivel: %s vs %s" % [
			str(a["sim"]), str(no_view["sim"])])
	return true if bad.is_empty() else str(bad)
