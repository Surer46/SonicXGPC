extends RefCounted
## A390: Peak Panic Acto 2 — nube esponjosa (`Fluffy cloud`) y bola péndulo
## (`Wrecking Ball`, `Chain Link 1`-`3`).

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const CLOUD_SCRIPT := preload("res://levels/peak_panic/act_2/objects/fluffy_cloud.gd")
const PENDULUM_SCRIPT := preload("res://levels/peak_panic/act_2/objects/pendulum_ball.gd")
const WATER := "res://assets/water/water.json"


func _level_act2() -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position, rules.layout_path())
	return level


func _objects_of(level: Level, script: Script) -> Array:
	var out: Array = []
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script:
			out.append(o)
	return out


func _place_player_at(p: Player, px: int, py: int, ysp: int, grounded: bool) -> void:
	p.x_sub = px << C.SUBPIXEL_SHIFT
	p.y_sub = py << C.SUBPIXEL_SHIFT
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	p.grounded = grounded
	p.on_object = false
	p.standing_on = null
	p.hurt = false
	p.dead = false
	p.drowning = false
	p.invulnerable_time = 0


func test_claim_acto_2() -> Variant:
	var level := _level_act2()
	var clouds := _objects_of(level, CLOUD_SCRIPT)
	var pendulums := _objects_of(level, PENDULUM_SCRIPT)
	var leftover := 0
	var claimed_names := ["Fluffy cloud", "Wrecking Ball", "Chain Link 1", "Chain Link 2", "Chain Link 3"]
	for e: Dictionary in level.inert_objects:
		if str(e.get("object", "")) in claimed_names:
			leftover += 1
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)
	var bad: Array = []
	if clouds.size() != 7:
		bad.append("nubes=%d (esperado 7)" % clouds.size())
	if pendulums.size() != 2:
		bad.append("pendulos=%d (esperado 2)" % pendulums.size())
	for pb in pendulums:
		if pb.links.size() != 3:
			bad.append("eslabones=%d (esperado 3)" % pb.links.size())
	if leftover != 0:
		bad.append("sobran %d en inert" % leftover)
	if not clouds.is_empty():
		var c0: ZoneObject = clouds[0]
		level.camera.cam_x = c0.spawn_x - 100
		c0.loaded = true
		view.tick()
		if not view._entries.has(c0.get_instance_id()) or not view._entries[c0.get_instance_id()].sprite.visible:
			bad.append("nube no visible en vista")
	if not pendulums.is_empty():
		var pb0: ZoneObject = pendulums[0]
		level.camera.cam_x = pb0.spawn_x - 100
		pb0.loaded = true
		view.tick()
		for part: Dictionary in pb0.visible_parts():
			var k: Variant = part["key"]
			if not view._entries.has(k) or not view._entries[k].sprite.visible:
				bad.append("pieza de pendulo %s no visible" % str(k))
	view.free()
	level.free()
	return true if bad.is_empty() else str(bad)


func test_nube_rebote_y_trayectoria() -> Variant:
	var level := _level_act2()
	var p := level.add_start_player(ReplayInput.new())
	var clouds := _objects_of(level, CLOUD_SCRIPT)
	if clouds.is_empty():
		level.free()
		return "sin nubes"
	var cloud: ZoneObject = clouds[0]
	cloud.loaded = true
	level.camera.cam_x = cloud.spawn_x - 100
	var sounds: Array = []
	level.sound_requested.connect(func(s: String) -> void:
		if s == SampleNames.SHIELD_BUBBLE_BOUNCE:
			sounds.append(s)
	)
	var bad: Array = []
	# Jugador subiendo no rebota.
	_place_player_at(p, cloud.x, cloud.y, -0x200, false)
	cloud.step(level)
	if cloud.sinking or sounds.size() != 0:
		bad.append("reboto subiendo")
	# Jugador cayendo encima: vy = -6, sonido Bounce, C += 26, vel 2 -> 1.8.
	_place_player_at(p, cloud.x, cloud.y, 0x200, false)
	cloud.step(level)
	if p.ysp != C.FLUFFY_CLOUD_BOUNCE_Y:
		bad.append("ysp=%d (esperado %d)" % [p.ysp, C.FLUFFY_CLOUD_BOUNCE_Y])
	if sounds.size() != 1:
		bad.append("sonidos Bounce=%d" % sounds.size())
	if cloud.wear != 26 or not cloud.sinking or cloud.vel_tenths != 18 or cloud.y != cloud.spawn_y + 1:
		bad.append("tick1 wear=%d sink=%s vel=%d dy=%d" % [
			cloud.wear, str(cloud.sinking), cloud.vel_tenths, cloud.y - cloud.spawn_y])
	# Apartamos al jugador para medir el ciclo completo de la nube.
	_place_player_at(p, cloud.x - 500, cloud.y - 500, 0, false)
	for _i in 9:
		cloud.step(level)
	if cloud.vel_tenths != 0 or cloud.y != cloud.spawn_y + 5:
		bad.append("tick10 vel=%d dy=%d" % [cloud.vel_tenths, cloud.y - cloud.spawn_y])
	for _i in 25:
		cloud.step(level)
	# Tick 35: alcanzo -5.0, paso a retorno y sumo +0.4 -> -4.6.
	if cloud.sinking or not cloud.returning or cloud.vel_tenths != -46:
		bad.append("tick35 sink=%s ret=%s vel=%d" % [str(cloud.sinking), str(cloud.returning), cloud.vel_tenths])
	for _i in 13:
		cloud.step(level)
	# Tick 48: retorno terminado, por encima de spawn_y.
	if cloud.returning or cloud.vel_tenths != 0 or cloud.y >= cloud.spawn_y:
		bad.append("tick48 ret=%s vel=%d dy=%d" % [str(cloud.returning), cloud.vel_tenths, cloud.y - cloud.spawn_y])
	var y_before: int = cloud.y
	cloud.step(level)
	if cloud.y != y_before + 1:
		bad.append("recolocacion dy=%d (esperado +1)" % [cloud.y - y_before])
	for _i in 150:
		cloud.step(level)
	if cloud.y != cloud.spawn_y or cloud.wear != 0:
		bad.append("fin ciclo dy=%d wear=%d" % [cloud.y - cloud.spawn_y, cloud.wear])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_nube_desgaste_y_desactivacion() -> Variant:
	var level := _level_act2()
	var p := level.add_start_player(ReplayInput.new())
	var cloud: ZoneObject = _objects_of(level, CLOUD_SCRIPT)[0]
	cloud.loaded = true
	cloud.wear = 104
	_place_player_at(p, cloud.x, cloud.y, 0x200, false)
	cloud.step(level)
	var bad: Array = []
	if cloud.wear != 130 or not cloud.disabled or cloud.disabled_timer != 1:
		bad.append("tras 5o rebote wear=%d dis=%s t=%d" % [cloud.wear, str(cloud.disabled), cloud.disabled_timer])
	var part: Dictionary = cloud.visible_parts()[0]
	if part["shown"] or not is_equal_approx(float(part["alpha"]), 0.0):
		bad.append("visibilidad desgastada shown=%s alpha=%s" % [str(part["shown"]), str(part["alpha"])])
	# Forzamos nube quieta en spawn_y pero desactivada: no debe rebotar.
	cloud.sinking = false
	cloud.returning = false
	cloud.vel_tenths = 0
	cloud.y = cloud.spawn_y - 200
	_place_player_at(p, cloud.x, cloud.y, 0x200, false)
	cloud.step(level)
	if p.ysp != 0x200:
		bad.append("reboto desactivada ysp=%d" % p.ysp)
	# Avanza hasta tick 120 de desactivacion: sigue desactivada.
	_place_player_at(p, cloud.x - 500, cloud.y - 500, 0, false)
	while cloud.disabled_timer < 120:
		cloud.step(level)
	if not cloud.disabled:
		bad.append("se reactivo antes de 120 ticks")
	# Avanza hasta recuperar C == 0 tras D > 120.
	var guard := 0
	while cloud.disabled and guard < 400:
		cloud.step(level)
		guard += 1
	if cloud.disabled or cloud.wear != 0 or cloud.disabled_timer != 0:
		bad.append("no se recupero dis=%s wear=%d t=%d" % [str(cloud.disabled), cloud.wear, cloud.disabled_timer])
	var part_after: Dictionary = cloud.visible_parts()[0]
	if not part_after["shown"] or not is_equal_approx(float(part_after["alpha"]), 1.0):
		bad.append("alpha final=%s" % str(part_after["alpha"]))
	level.free()
	return true if bad.is_empty() else str(bad)


func test_nube_reinicio_al_reaparecer() -> Variant:
	var level := _level_act2()
	var p := level.add_start_player(ReplayInput.new())
	var cloud: ZoneObject = _objects_of(level, CLOUD_SCRIPT)[0]
	cloud.loaded = true
	_place_player_at(p, cloud.x, cloud.y, 0x200, false)
	cloud.step(level)
	level._respawn(p)
	var bad: Array = []
	if cloud.y != cloud.spawn_y or cloud.vel_tenths != 0 or cloud.wear != 0 \
			or cloud.sinking or cloud.disabled or cloud.returning:
		bad.append("no reinicio y=%d/%d vel=%d wear=%d" % [cloud.y, cloud.spawn_y, cloud.vel_tenths, cloud.wear])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_pendulo_movimiento_y_cadena() -> Variant:
	var level := _level_act2()
	var pb: ZoneObject = _objects_of(level, PENDULUM_SCRIPT)[0]
	pb.loaded = true
	var bad: Array = []
	if pb.pivot_x != pb.spawn_x or pb.pivot_y != pb.spawn_y - 120:
		bad.append("pivote=(%d,%d) esperado=(%d,%d)" % [pb.pivot_x, pb.pivot_y, pb.spawn_x, pb.spawn_y - 120])
	# Tick 1: C = 1.
	pb.step(level)
	var theta1 := deg_to_rad(cos(deg_to_rad(1.0)) * 90.0)
	var px0: int = pb.pivot_x
	var py0: int = pb.pivot_y
	var exp_x1 := px0 + roundi(sin(theta1) * 120.0)
	var exp_y1 := py0 + roundi(cos(theta1) * 120.0)
	if pb.angle != 1 or pb.x != exp_x1 or pb.y != exp_y1:
		bad.append("tick1 ang=%d pos=(%d,%d) esp=(%d,%d)" % [pb.angle, pb.x, pb.y, exp_x1, exp_y1])
	var radii := [25, 45, 67]
	for idx in 3:
		var lk: Dictionary = pb.links[idx]
		var lx := int(lk["pivot_x"]) + roundi(sin(theta1) * float(radii[idx]))
		var ly := int(lk["pivot_y"]) + roundi(cos(theta1) * float(radii[idx]))
		if int(lk["x"]) != lx or int(lk["y"]) != ly:
			bad.append("eslabon %d pos=(%d,%d) esp=(%d,%d)" % [idx + 1, int(lk["x"]), int(lk["y"]), lx, ly])
	# Tick 90: C = 90 -> theta = 0 -> fondo (pivot_x, pivot_y + 120).
	for _i in 89:
		pb.step(level)
	if pb.angle != 90 or pb.x != pb.pivot_x or pb.y != pb.pivot_y + 120:
		bad.append("tick90 ang=%d pos=(%d,%d) esp=(%d,%d)" % [pb.angle, pb.x, pb.y, pb.pivot_x, pb.pivot_y + 120])
	# Tick 180: C = 180 -> theta = -90 -> izquierda (pivot_x - 120, pivot_y).
	for _i in 90:
		pb.step(level)
	if pb.angle != 180 or pb.x != pb.pivot_x - 120 or pb.y != pb.pivot_y:
		bad.append("tick180 ang=%d pos=(%d,%d) esp=(%d,%d)" % [pb.angle, pb.x, pb.y, pb.pivot_x - 120, pb.pivot_y])
	# Tick 360: C = 0 -> theta = +90 -> derecha (pivot_x + 120, pivot_y).
	for _i in 180:
		pb.step(level)
	if pb.angle != 0 or pb.x != pb.pivot_x + 120 or pb.y != pb.pivot_y:
		bad.append("tick360 ang=%d pos=(%d,%d) esp=(%d,%d)" % [pb.angle, pb.x, pb.y, pb.pivot_x + 120, pb.pivot_y])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_pendulo_dano_indestructible_y_reinicio() -> Variant:
	var level := _level_act2()
	var p := level.add_start_player(ReplayInput.new())
	var pb: ZoneObject = _objects_of(level, PENDULUM_SCRIPT)[0]
	pb.loaded = true
	var bad: Array = []
	# Avanza al fondo (C = 89 -> siguiente step pone C = 90) para separar bien bola y eslabon 1.
	for _i in 89:
		pb.step(level)
	# Tocar el eslabon 1 (decoracion) en step() no dana.
	var lk0: Dictionary = pb.links[0]
	p.rings = 5
	_place_player_at(p, int(lk0["pivot_x"]) + 8, int(lk0["pivot_y"]) + int(lk0["radius"]) + 8, 0, false)
	pb.step(level)
	if p.hurt or p.rings != 5:
		bad.append("eslabon hizo dano")
	# Tocar la bola (incluso rodando) en step() dana y la bola sigue activa.
	p.rolling = true
	_place_player_at(p, pb.x + C.PENDULUM_BALL_HALF_SIZE, pb.y + C.PENDULUM_BALL_HALF_SIZE, 0, false)
	pb.step(level)
	if not p.hurt or not pb.active:
		bad.append("bola no dano o se destruyo hurt=%s active=%s" % [str(p.hurt), str(pb.active)])
	# Reinicio al reaparecer.
	level._respawn(p)
	if pb.angle != 0 or pb.x != pb.spawn_x or pb.y != pb.spawn_y:
		bad.append("pendulo no reinicio ang=%d pos=(%d,%d)" % [pb.angle, pb.x, pb.y])
	for idx in pb.links.size():
		var lk: Dictionary = pb.links[idx]
		if int(lk["x"]) != int(lk["spawn_x"]) or int(lk["y"]) != int(lk["spawn_y"]):
			bad.append("eslabon %d no reinicio" % (idx + 1))
	level.free()
	return true if bad.is_empty() else str(bad)
