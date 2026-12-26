extends RefCounted
## A155: Sonic se ve mientras se va la tarjeta de acto, antes del primer tick.

const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(426, 240)
const TICKS_COMPARADOS := 40


## Escena que se juega sola (con tarjeta). En el runner root no está en el árbol,
## así que los _ready se llaman a mano.
func _sola(scene: PackedScene) -> Node2D:
	var tree := Engine.get_main_loop() as SceneTree
	var sc: Node2D = scene.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var a := _animador(sc)
	if a != null and not a.is_node_ready():
		a._ready()
	return sc


func _animador(sc: Node2D) -> PlayerAnimator:
	if sc.player == null:
		return null
	return sc.player.get_node_or_null("Animator") as PlayerAnimator


func _soltar(sc: Node2D) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(sc)
	sc.free()


func _foto(a: PlayerAnimator) -> Array:
	return [a.sprite.texture, a.sprite.position, a.sprite.offset, a.sprite.rotation,
			a.anim, a.direction, a.frame]


func _estado(p: Player, level: Level) -> Array:
	return [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.grounded, p.frame_count,
			p.act_time, level.tick_count, level._rng.state]


## A331: también Tails, más bajo, empieza pisando el suelo y se ve.
func test_todos_visibles_con_la_tarjeta() -> Variant:
	var saved := MenuRoutes.launched_character_id
	var fallo := ""
	for id: String in ["sonic", "tails", "knuckles"]:
		MenuRoutes.launched_character_id = id
		var sc := _sola(SCENE_2)
		var y: int = sc.player.pixel_y()
		if fallo == "" and _animador(sc).sprite.texture == null:
			fallo = "%s no se ve con la tarjeta" % id
		sc.level.tick()
		if fallo == "" and (not sc.player.grounded or absi(sc.player.pixel_y() - y) > 1):
			fallo = "%s no empieza en el suelo: de %d a %d" % [id, y, sc.player.pixel_y()]
		_soltar(sc)
	MenuRoutes.launched_character_id = saved
	return true if fallo == "" else fallo


func test_a_acto2_visible_con_la_tarjeta() -> Variant:
	var sc := _sola(SCENE_2)
	var p: Player = sc.player
	var a := _animador(sc)
	var fallo := ""
	if sc.act_card == null or sc.level.process_mode != Node.PROCESS_MODE_DISABLED:
		fallo = "no hay tarjeta con el nivel en pausa"
	elif not a.visible or not a.sprite.visible or a.sprite.texture == null:
		fallo = "Sonic no se ve con la tarjeta: textura %s" % [a.sprite.texture]
	elif p.position != Vector2(sc.level.start_position) or Vector2i(a.draw_x, a.draw_y) != sc.level.start_position:
		fallo = "no está en el inicio: %s / %d,%d" % [p.position, a.draw_x, a.draw_y]
	elif a.anim != PlayerAnimator.ANIM_IDLE or a.direction != PlayerAnimator.DIR_LEFT:
		fallo = "pose %d dirección %d" % [a.anim, a.direction]
	elif p.frame_count != 0 or p.act_time != 0 or sc.level.tick_count != 0:
		fallo = "la simulación avanzó"
	else:
		var antes := _foto(a)
		var estado := _estado(p, sc.level)
		a.show_initial_pose()
		if _estado(p, sc.level) != estado or _foto(a) != antes:
			fallo = "repetir la pose cambió algo"
		else:
			sc.level.tick()
			a.tick()
			if _foto(a) != antes:
				fallo = "el primer tick cambia la pose: %s -> %s" % [antes, _foto(a)]
	_soltar(sc)
	return true if fallo == "" else fallo


# La pose inicial no adelanta la animación: mismos cuadros y contadores que un
# animador que nunca la dibujó.
func test_b_mismos_contadores_que_sin_pose_inicial() -> Variant:
	var con := _sola(SCENE_2)
	var sin_pose: Node2D = SCENE_2.instantiate()
	if not sin_pose.setup(SCREEN, false, ReplayInput.new()):
		_soltar(con)
		sin_pose.free()
		return "setup falló"
	var a := _animador(con)
	var b := _animador(sin_pose)
	var fallo := ""
	if a.sprite.texture == null or b.sprite.texture != null:
		fallo = "preparación: pose %s, control %s" % [a.sprite.texture, b.sprite.texture]
	for i in TICKS_COMPARADOS:
		if fallo != "":
			break
		con.level.tick()
		a.tick()
		sin_pose.level.tick()
		b.tick()
		var x := [a.anim, a.frame, a.accumulator, a.frame_hold, a.loops]
		var y := [b.anim, b.frame, b.accumulator, b.frame_hold, b.loops]
		if x != y:
			fallo = "tick %d: %s != %s" % [i + 1, x, y]
	_soltar(con)
	sin_pose.free()
	return true if fallo == "" else fallo


# Sin grounded pero justo sobre el suelo: de pie solo en el dibujo.
func test_c_sobre_el_suelo_sin_grounded() -> Variant:
	var sc: Node2D = SCENE_2.instantiate()
	if not sc.setup(SCREEN, false, ReplayInput.new()):
		sc.free()
		return "setup falló"
	var p: Player = sc.player
	var a := _animador(sc)
	p.grounded = false
	a.show_initial_pose()
	var r := [a.anim, a.sprite.texture != null, p.grounded]
	sc.free()
	if r != [PlayerAnimator.ANIM_IDLE, true, false]:
		return "anim, textura, grounded: %s" % [r]
	return true


# Acto 1: entra por el aire; como antes, aparece cayendo con el primer tick.
func test_d_acto1_entra_cayendo() -> Variant:
	var sc := _sola(SCENE_1)
	var a := _animador(sc)
	var sin_textura := a.sprite.texture == null
	sc.level.tick()
	a.tick()
	var anim := a.anim
	var con_textura := a.sprite.texture != null
	_soltar(sc)
	if not sin_textura:
		return "se dibuja en el aire antes del primer tick"
	if anim != PlayerAnimator.ANIM_HURT or not con_textura:
		return "primer tick: anim %d" % anim
	return true
