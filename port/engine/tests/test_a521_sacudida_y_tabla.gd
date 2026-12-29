extends RefCounted
## A521: el parallax acompaña a la sacudida de Camera2D.offset en el mismo tick
## (sin borde amarillo en los cuatro lados), y el animador elige la pose de la
## tabla en el suelo por la inclinación entre ±16 px (BoardRest.ground_slope)
## con margen por animador, sin tocar la simulación ni el aire/truco.

const PP_SCENE := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const PP_RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const PP_BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"

const RIDE_TICKS := 2600
const MIN_POSE_RUN := 6


class IdlePad:
	extends InputSource
	func poll() -> InputState:
		return InputState.new()


class ShakerBoss:
	extends BossActor
	var shake := Vector2i.ZERO
	func shake_offset() -> Vector2i:
		return shake


static func _open_pp2() -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(PP_SCENE) as PackedScene).instantiate()
	scene.with_audio = false
	var ok: bool = scene.setup(Vector2i(533, 240), true, IdlePad.new())
	MenuRoutes.launched_character_id = prev
	if not ok:
		scene.free()
		AudioCatalog.set_zone("")
		return null
	if scene.has_method("flush_staged_setup"):
		scene.flush_staged_setup()
	return scene


static func _close_pp2(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


## Comprueba que la unión de las piezas visibles del parallax cubre los cuatro
## bordes de la vista desplazada por camera.offset.
static func _edges_covered(parallax: LevelParallax, camera: PixelCamera) -> Array[String]:
	var size := camera.screen_size()
	var view := Rect2(Vector2(camera.cam_x, camera.view_y()) + camera.offset, Vector2(size))
	var bad: Array[String] = []
	var top_ok := false
	var bottom_ok := false
	var left_ok := false
	var right_ok := false
	for p: LevelParallax.Piece in parallax.pieces:
		if p.sprite == null or not p.sprite.visible:
			continue
		var r := Rect2(
			parallax.position + p.sprite.position + p.sprite.offset,
			p.sprite.region_rect.size
		)
		if r.position.x <= view.position.x and r.end.x >= view.end.x:
			if r.position.y <= view.position.y:
				top_ok = true
			if r.end.y >= view.end.y:
				bottom_ok = true
		if r.position.y <= view.position.y and r.end.y >= view.end.y:
			if r.position.x <= view.position.x:
				left_ok = true
			if r.end.x >= view.end.x:
				right_ok = true
	if not top_ok:
		bad.append("borde superior descubierto")
	if not bottom_ok:
		bad.append("borde inferior descubierto")
	if not left_ok:
		bad.append("borde izquierdo descubierto")
	if not right_ok:
		bad.append("borde derecho descubierto")
	return bad


func test_sacudida_mueve_parallax_en_el_mismo_tick_y_cubre_bordes() -> Variant:
	var scene := _open_pp2()
	if scene == null:
		return "no carga Peak Panic 2"
	var level: Level = scene.level
	var parallax: LevelParallax = scene.parallax
	var boss := ShakerBoss.new()
	level.bosses.append(boss)
	var bad: Array[String] = []

	# Sin sacudida: parallax en el origen.
	level.tick()
	if parallax.position != Vector2.ZERO:
		bad.append("sin sacudida parallax.position=%s" % [parallax.position])
	var rest_pos := parallax.position

	# Con sacudida en los cuatro extremos: el parallax sigue a camera.offset en
	# el mismo tick y cubre los cuatro bordes de la vista desplazada.
	for shake: Vector2i in [Vector2i(4, 4), Vector2i(-4, -4), Vector2i(4, -4), Vector2i(-4, 4)]:
		boss.shake = shake
		level.tick()
		if level.camera.offset != Vector2(shake):
			bad.append("offset=%s esperado=%s" % [level.camera.offset, shake])
		if parallax.position != Vector2(shake):
			bad.append("con shake=%s parallax.position=%s" % [shake, parallax.position])
		for edge in _edges_covered(parallax, level.camera):
			bad.append("shake=%s: %s" % [shake, edge])

	# Al terminar la sacudida: vuelve al origen en el mismo tick.
	boss.shake = Vector2i.ZERO
	level.tick()
	if level.camera.offset != Vector2.ZERO or parallax.position != rest_pos:
		bad.append("al acabar: offset=%s pos=%s" % [level.camera.offset, parallax.position])

	_close_pp2(scene)
	return true if bad.is_empty() else "; ".join(bad)


static func _check_short_poses(classic: bool) -> Variant:
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p := level.add_start_player(IdlePad.new())
	var a := p.get_node("Animator") as PlayerAnimator
	a.classic_rotation = classic
	p.invulnerable_time = 100000

	var runs: Array = []
	var prev := -1
	for t in RIDE_TICKS:
		p.invulnerable_time = 100
		level.tick()
		a.tick()
		if not p.board.riding:
			prev = -1
			continue
		if not p.grounded or not SonicSkin.BOARD_GROUND_POSES.has(a.anim):
			prev = -1
			continue
		if a.anim != prev:
			runs.append([a.anim, 1, t, p.pixel_x()])
			prev = a.anim
		else:
			runs[-1][1] += 1
	level.free()

	var bad: Array[String] = []
	for run: Array in runs:
		if int(run[1]) < MIN_POSE_RUN:
			bad.append("pose %d dura %d ticks (t=%d x=%d)" % [run[0], run[1], run[2], run[3]])
	if runs.is_empty():
		bad.append("sin tramos de pose en el suelo")
	return true if bad.is_empty() else "classic=%s: %s" % [classic, "; ".join(bad)]


func test_sin_poses_cortas_en_clasico() -> Variant:
	return _check_short_poses(true)


func test_sin_poses_cortas_en_moderno() -> Variant:
	return _check_short_poses(false)


func test_dos_jugadores_en_tabla_no_comparten_pose() -> Variant:
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p1 := level.add_start_player(IdlePad.new())
	var p2 := level.add_player(IdlePad.new(), rules.start_position.x, rules.start_position.y)
	var a1 := p1.get_node("Animator") as PlayerAnimator
	var a2 := p2.get_node("Animator") as PlayerAnimator
	p1.invulnerable_time = 100000
	p2.invulnerable_time = 100000
	p2.board.mount(p2)

	# Avanzar hasta que p1 esté en una cuesta distinta de 0 (llano).
	var p1_pose := PlayerBoard.POSE_FLAT
	for t in 120:
		level.tick()
		a1.tick()
		a2.tick()
		if p1.grounded and a1.anim != PlayerBoard.POSE_FLAT:
			p1_pose = a1.anim
			break
	# Poner a p2 quieto en suelo plano (inicio) y actualizar ambos animadores.
	p2.set_pixel_position(rules.start_position.x, rules.start_position.y)
	p2.ground_angle = 0
	p2.gsp = 0
	p2.xsp = 0
	p2.ysp = 0
	p2.grounded = true
	p2.board.pose = PlayerBoard.POSE_FLAT
	a2.tick()
	a1.tick()

	var bad: Array[String] = []
	if p1_pose == PlayerBoard.POSE_FLAT:
		bad.append("p1 no llegó a una cuesta")
	if a1.anim == a2.anim:
		bad.append("ambos animadores terminan en la misma pose %d" % a1.anim)
	if a1._board_pose_last == a2._board_pose_last:
		bad.append("comparten _board_pose_last=%d" % a1._board_pose_last)
	level.free()
	return true if bad.is_empty() else "; ".join(bad)


func test_aire_y_truco_mantienen_pose_de_hoy() -> Variant:
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	var p := level.add_start_player(IdlePad.new())
	var a := p.get_node("Animator") as PlayerAnimator
	var bad: Array[String] = []

	# En el aire sobre cuesta: conserva la pose exacta de PlayerBoard.
	p.grounded = false
	for pose: int in [PlayerBoard.POSE_FLAT, PlayerBoard.POSE_DOWN,
			PlayerBoard.POSE_STEEP, PlayerBoard.POSE_UP, PlayerBoard.POSE_TRICK]:
		p.board.pose = pose
		a.tick()
		if a.anim != pose:
			bad.append("aire pose=%d dio anim=%d" % [pose, a.anim])
		if a._board_pose_last != -1:
			bad.append("aire pose=%d dejó _board_pose_last=%d" % [pose, a._board_pose_last])

	# Truco en el suelo: también se respeta y borra la pose previa.
	p.grounded = true
	p.board.pose = PlayerBoard.POSE_TRICK
	a.tick()
	if a.anim != PlayerBoard.POSE_TRICK or a._board_pose_last != -1:
		bad.append("truco en suelo anim=%d last=%d" % [a.anim, a._board_pose_last])

	level.free()
	return true if bad.is_empty() else "; ".join(bad)
