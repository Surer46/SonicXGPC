extends RefCounted
## A393: tabla de nieve de Peak Panic (docs/eventos/peak-panic-objetos.md).

const C := preload("res://engine/physics_constants.gd")
const RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const SNOW := preload("res://levels/peak_panic/common/objects/snowboard.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"


class Beaten:
	extends BossActor

	func is_defeated() -> bool:
		return true


static func _level(act: int) -> Level:
	var level := Level.new()
	var rules := RULES.new(act)
	level.zone = rules
	var frame: int = BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


static func _of(level: Level, kind: Script) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool: return o.get_script() == kind)


static func _ticks(level: Level, n: int) -> void:
	for i in n:
		level.tick()


## Acto 2 con un jugador ya montado y en el suelo.
static func _mounted(input: ReplayInput) -> Array:
	var level := _level(2)
	var p := level.add_start_player(input)
	_ticks(level, C.PP_SNOW_START_MIN_TICKS + 1)
	return [level, p]


func test_claim_toma_lo_suyo_y_deja_la_esfera_del_jefe() -> Variant:
	var two := _level(2)
	var got := [_of(two, SNOW.Ramp).size(), _of(two, SNOW.Obstacle).size(), _of(two, SNOW.Rider).size()]
	two.free()
	var one := _level(1)
	var drop := _of(one, SNOW.Drop).size()
	var rider := _of(one, SNOW.Rider).size()
	var obstacles := _of(one, SNOW.Obstacle).size()
	var left := one.inert_objects.any(func(e: Dictionary) -> bool: return int(e["id"]) in [498, 552])
	one.free()
	if got != [6, 5, 1] or drop != 1 or rider != 0 or obstacles != 0 or left:
		return "acto 2 %s; acto 1 caída %d, jinete %d, obstáculos %d, sobra %s" % [got, drop, rider, obstacles, left]
	return true


func test_monta_solo_sonic_en_su_ventana() -> Variant:
	var level := _level(2)
	var p := level.add_start_player(ReplayInput.new())
	_ticks(level, C.PP_SNOW_START_MIN_TICKS)
	var early := p.board.riding
	_ticks(level, 1)
	var on_time := p.board.riding
	p.board.reset()
	p.character = TailsMoves.new()
	_ticks(level, C.PP_SNOW_START_MAX_TICKS)
	var tails := p.board.riding
	p.character = SonicMoves.new()
	_ticks(level, 1)
	var late := p.board.riding
	p.board.reset()
	p.set_pixel_position(C.PP_SNOW_START_MAX_X, p.pixel_y())
	_ticks(level, C.PP_SNOW_START_MIN_TICKS + 1)
	var far := p.board.riding
	level.free()
	if early or not on_time or tails or late or far:
		return "antes %s, a tiempo %s, Tails %s, tarde %s, lejos %s" % [early, on_time, tails, late, far]
	return true


func test_avanza_solo_sin_mando_ni_friccion() -> Variant:
	var input := ReplayInput.new()
	input.add(InputState.new(), C.PP_SNOW_START_MIN_TICKS + 1)
	input.add(InputState.make(true), 12)
	var made := _mounted(input)
	var level: Level = made[0]
	var p: Player = made[1]
	var got: Array[int] = []
	for i in 9:
		level.tick()
		got.append(p.gsp)
	var flat := p.ground_angle == 0 and p.grounded
	var left := p.facing_left
	level.free()
	var want: Array[int] = [128, 256, 384, 512, 640, 768, 768, 768, 768]
	return true if flat and not left and got == want else "gsp %s, llano %s" % [got, flat]


func test_tope_y_cuesta_arriba() -> Variant:
	var p := Player.new()
	p.board.riding = true
	var got: Array[int] = []
	for case: Array in [[3072, 0], [3073, 0], [1000, 240], [1000, 16], [700, 0]]:
		p.gsp = case[0]
		p.ground_angle = case[1]
		p.board.ride(p)
		got.append(p.gsp)
	p.free()
	var want: Array[int] = [3072, 2560, 977, 1000, 828]
	return true if got == want else "velocidades %s" % str(got)


func test_poses() -> Variant:
	var p := Player.new()
	p.board.riding = true
	var got: Array[int] = []
	# Ángulos MD: 0 llano, 16 (337 grados), 40 (303), 240 (22).
	for angle: int in [0, 16, 40, 240]:
		p.ground_angle = angle
		p.board.update_pose(p)
		got.append(p.board.pose)
	p.grounded = false
	for ysp: int in [-513, -512, 255, 256]:
		p.ysp = ysp
		p.board.update_pose(p)
		got.append(p.board.pose)
	p.free()
	var want: Array[int] = [33, 34, 35, 36, 36, 33, 33, 34]
	return true if got == want else "poses %s" % str(got)


## Se mira la imagen dibujada: cada pose saca la de su animación.
func test_el_animador_dibuja_cada_pose() -> Variant:
	var p := Player.new()
	var animator := PlayerAnimator.new()
	animator.target = p
	var data := PlayerAnimationData.for_object(PlayerArt.SONIC_HANDLE)
	var bad: Array = []
	var cases := {PlayerBoard.POSE_FLAT: 33, PlayerBoard.POSE_DOWN: 34,
			PlayerBoard.POSE_STEEP: 35, PlayerBoard.POSE_UP: 36,
			PlayerBoard.POSE_TRICK: 37, PlayerBoard.POSE_FALL: PlayerAnimator.ANIM_HURT}
	for pose: int in cases:
		p.board.pose = pose
		animator.tick()
		var d := data.get_direction(cases[pose], PlayerAnimator.DIR_RIGHT)
		if not d.textures.has(animator.sprite.texture):
			bad.append(pose)
	var speed := PlayerAnimator.anim_speed(p, PlayerBoard.POSE_TRICK, 25)
	animator.free()
	p.free()
	return true if bad.is_empty() and speed == 15 else "poses mal %s, truco %d" % [bad, speed]


func test_agachado_y_salto_salta_sin_spindash() -> Variant:
	var input := ReplayInput.new()
	input.add(InputState.new(), C.PP_SNOW_START_MIN_TICKS + 8)
	input.add(InputState.make(false, false, false, true), 2)
	input.add(InputState.make(false, false, false, true, true, true), 1)
	var made := _mounted(input)
	var level: Level = made[0]
	var p: Player = made[1]
	_ticks(level, 10)
	var spin := p.spindash
	var air := not p.grounded and p.ysp < 0
	level.free()
	return true if air and not spin else "spindash %s, en el aire %s" % [spin, air]


func test_truco_en_la_rampa() -> Variant:
	var input := ReplayInput.new()
	input.add(InputState.new(), C.PP_SNOW_START_MIN_TICKS + 1)
	input.add(InputState.make(false, false, false, false, true, true), 1)
	input.add(InputState.make(false, false, false, false, false, true), 100)
	var made := _mounted(input)
	var level: Level = made[0]
	var p: Player = made[1]
	var ramp: ZoneObject = _of(level, SNOW.Ramp)[0]
	ramp.x = p.pixel_x() - 8
	ramp.y = p.pixel_y() - 16
	p.gsp = 2000
	p.xsp = 2000
	level.tick()
	var xsp := p.xsp
	var pose := p.board.pose
	level.free()
	# El salto conserva los 2000 en x; el truco multiplica por 1,2.
	return true if xsp == 2400 and pose == PlayerBoard.POSE_TRICK else "xsp %d, pose %d" % [xsp, pose]


func test_chocar_de_frente_tira_la_tabla_y_reaparecer_la_devuelve() -> Variant:
	var made := _mounted(ReplayInput.new())
	var level: Level = made[0]
	var p: Player = made[1]
	var rider: ZoneObject = _of(level, SNOW.Rider)[0]
	var wall: ZoneObject = _of(level, SNOW.Obstacle)[0]
	var sounds: Array[String] = []
	p.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	p.rings = 7
	wall.x = p.pixel_x() + 40
	wall.y = p.pixel_y()
	p.gsp = 2560
	var hit := false
	for i in 10:
		level.tick()
		if not p.board.riding:
			hit = true
			break
	var bad: Array = []
	if not hit or p.xsp != -512 or p.ysp != -1024 or p.grounded:
		bad.append("caída %s v(%d, %d)" % [hit, p.xsp, p.ysp])
	if sounds != ["Impact1"] or p.rings != 7 or p.board.pose != PlayerBoard.POSE_FALL:
		bad.append("sonidos %s anillos %d pose %d" % [sounds, p.rings, p.board.pose])
	if rider.thrown.size() != 1:
		bad.append("tablas %d" % rider.thrown.size())
	else:
		var speed: int = -rider.thrown[0]["ysp"] + C.PP_SNOW_THROWN_GRAVITY
		if speed < 6 * 256 or speed > 9 * 256 or speed % 256 != 0 or rider.thrown[0]["angle"] != 8:
			bad.append("tabla %s" % str(rider.thrown[0]))
	_ticks(level, 5)
	if p.board.riding:
		bad.append("vuelve a montar")
	level._respawn(p)
	if p.board.riding or p.board.fell or not rider.thrown.is_empty():
		bad.append("no se reinicia")
	_ticks(level, C.PP_SNOW_START_MIN_TICKS + 1)
	if not p.board.riding:
		bad.append("no monta al reaparecer")
	level.free()
	return true if bad.is_empty() else str(bad)


func test_estela_dura_32_ticks() -> Variant:
	var made := _mounted(ReplayInput.new())
	var level: Level = made[0]
	var p: Player = made[1]
	var rider: ZoneObject = _of(level, SNOW.Rider)[0]
	p.gsp = 1100
	level.tick()
	var first: Dictionary = rider.trail[0] if rider.trail.size() == 1 else {}
	var bad := ""
	if first.get("fade") != 4 or first.get("y") != p.pixel_y() + p.height_radius + 2:
		bad = "estela %s" % str(rider.trail)
	p.gsp = 800
	_ticks(level, 30)
	var alive: int = rider.trail.size()
	_ticks(level, 1)
	if alive != 1 or not rider.trail.is_empty():
		bad += " vida %d/%d" % [alive, rider.trail.size()]
	level.free()
	return true if bad == "" else bad


func test_tabla_no_activa_chaos_dash() -> Variant:
	var made := _mounted(ReplayInput.new())
	var level: Level = made[0]
	var p: Player = made[1]
	var sounds: Array[String] = []
	p.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	p.board.riding = true
	p.gsp = 6 * 256
	for i in 200:
		level.tick()
	var dash_sounds := sounds.filter(func(s: String) -> bool: return s == C.PEELOUT_DASH_SOUND)
	var boosting := p.is_boosting()
	level.free()
	return true if dash_sounds.is_empty() and not boosting else "dash=%s boosting=%s" % [dash_sounds, boosting]


func test_acto_1_la_tabla_cae_tras_el_jefe() -> Variant:
	var level := _level(1)
	level.add_start_player(ReplayInput.new())
	var drop: ZoneObject = _of(level, SNOW.Drop)[0]
	var sounds: Array[String] = []
	level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	level.bosses.clear()
	_ticks(level, 5)
	var hidden: bool = not drop.visible_parts()[0]["shown"]
	level.bosses.append(Beaten.new())
	_ticks(level, 200)
	var part: Dictionary = drop.visible_parts()[0]
	var bad: Array = []
	if not hidden or not part["shown"] or Vector2i(part["x"], part["y"]) != Vector2i(14075, 1371):
		bad.append("pieza %s, oculta antes %s" % [part, hidden])
	if sounds.filter(func(s: String) -> bool: return s in ["Something is falling", "S3K_6B"]) \
			!= ["Something is falling", "S3K_6B"]:
		bad.append("sonidos %s" % str(sounds))
	drop.reset_spawn()
	if drop.visible_parts()[0]["shown"]:
		bad.append("no se reinicia")
	level.free()
	return true if bad.is_empty() else str(bad)
