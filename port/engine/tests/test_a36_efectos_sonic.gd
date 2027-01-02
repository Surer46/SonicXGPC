extends RefCounted
## A36: efectos visuales del jugador (engine/presentation/player/player_effects.gd).
## Los valores esperados salen de los eventos del original y animations.json.

const C = preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const SCREEN := Vector2i(400, 240)

const BOOM_ACT1 := 546
const BOOM_ACT2 := 1336
const STAR_BOOST := 903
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


func _scene(input: InputSource = null, act2 := false) -> Node2D:
	var sc: Node2D = (SCENE_2 if act2 else SCENE).instantiate()
	sc.setup(SCREEN, false, input if input != null else ReplayInput.new())
	return sc


func _view(level: Level, culling := false) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = culling
	v.setup(level)
	return v


## Nivel sintético con suelo plano y un Lamp Post en x = 400 (como test_a9).
func _lamp_level() -> Array:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	lv.set_objects([], [], [], [], [], [], [lp])
	lv.start_position = Vector2i(400, 780)
	var p := lv.add_player(ReplayInput.new(), 400, 780)
	p.grounded = true
	p.ground_angle = 0
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	return [lv, p]


func _texture(handle: int, anim: int, frame := 0, direction := 0) -> Texture2D:
	return PlayerAnimationData.for_object(handle).get_direction(anim, direction).textures[frame]


## Aterriza al jugador tras la caída inicial de Final Fall 1 (219 ticks).
func _land(level: Level, v: LevelObjectsView, ticks := 240) -> void:
	for _i in ticks:
		level.tick()
		v.tick()


# 1. Boost (chaos dash, F9 G86 #720, #722-#724):
# - Al disparar el chaos dash (tick 101 con |B| >= 5) aparece 'Peel Out Boom'
#   (handle 546, anim 0, 6 imágenes a vel 50, repeat 1 -> vive 12 ticks) en la
#   posición del jugador.
# - Cada CHAOS_DASH_STAR_INTERVAL_TICKS (2) ticks aparece 'starl 4' (handle 903,
#   anim 0, 6 imágenes a vel 49, repeat 2 -> vive 25 ticks) a [-16..15, -16..15]
#   del jugador.
# - Todos desaparecen al terminar su animación sin dejar nodos vivos.
func test_boost_destello_y_estela() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects

	# Colocamos al jugador a 1 tick de disparar el chaos dash (sin tocar física
	# desde PlayerEffects; la prueba solo prepara el estado de partida).
	p.gsp = C.CHAOS_DASH_SPEED
	p.facing_left = false
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS
	p.character.chaos_dash.fired = false
	inp.right = true

	var before := pe.count()
	var px := p.pixel_x()
	var py := p.pixel_y()
	level.tick()
	var after_px := p.pixel_x()
	var after_py := p.pixel_y()
	v.tick()

	var bad: Array = []
	var booms := pe.of_handle(BOOM_ACT1)
	if before != 0 or booms.size() != 1:
		bad.append("antes %d, booms %d" % [before, booms.size()])
	else:
		var b: PlayerEffects.Fx = booms[0]
		if b.sprite.texture != _texture(BOOM_ACT1, 0, 0, 0) or not b.sprite.visible:
			bad.append("textura/visibilidad boom incorrecta")
		var mat := b.sprite.material as CanvasItemMaterial
		if mat == null or mat.blend_mode != CanvasItemMaterial.BLEND_MODE_ADD:
			bad.append("boom sin mezcla aditiva (material %s)" % str(b.sprite.material))
		if b.sprite.position != Vector2(after_px, after_py) and b.sprite.position != Vector2(px, py):
			bad.append("boom en %s, jugador en (%d,%d)->(%d,%d)" % [str(b.sprite.position), px, py, after_px, after_py])

	# Avanzamos 6 ticks manteniendo el boost para generar varias estrellas grandes.
	var stars_seen := 0
	var star_offsets_ok := true
	var seen_ids := {}
	var star_tex0 := BoostBurst.star_textures()[0]
	for st: PlayerEffects.Fx in pe.boost_stars_of(p):
		seen_ids[st] = true
		stars_seen += 1
		var dx := int(st.sprite.position.x) - after_px
		var dy := int(st.sprite.position.y) - after_py
		if dx < -20 or dx > 19 or dy < -20 or dy > 19:
			star_offsets_ok = false
		if st.sprite.texture != star_tex0:
			bad.append("estrella grande no empezó en imagen 0")
	for _i in 6:
		p.gsp = C.CHAOS_DASH_SPEED
		level.tick()
		v.tick()
		for st: PlayerEffects.Fx in pe.boost_stars_of(p):
			if not seen_ids.has(st):
				seen_ids[st] = true
				stars_seen += 1
				var dx := int(st.sprite.position.x) - p.pixel_x()
				var dy := int(st.sprite.position.y) - p.pixel_y()
				if dx < -20 or dx > 19 or dy < -20 or dy > 19:
					star_offsets_ok = false
				if st.sprite.texture != star_tex0:
					bad.append("estrella grande no empezó en imagen 0")

	if stars_seen < 3 or not star_offsets_ok:
		bad.append("estrellas vistas %d, offsets_ok=%s" % [stars_seen, str(star_offsets_ok)])

	# Cortamos el boost y comprobamos que el boom muere en el tick 12 y las
	# estrellas terminan todas tras 40 ticks.
	inp.right = false
	p.gsp = 0
	p.xsp = 0
	for _i in 40:
		p.gsp = 0
		p.xsp = 0
		level.tick()
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("tras terminar quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 1b. Duración exacta de 'Peel Out Boom' (F9: 6 imágenes vel 50 -> 12 ticks) y
# 'starl 4' (6 imágenes vel 49, repeat 2 -> 25 ticks, recorriendo las 2 pasadas).
func test_boost_duracion_exacta() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var pe: PlayerEffects = v.player_effects

	# #50: el boom solo sobrevive con la animación 2/29 (correr/carrera) o en
	# plena carga de peel-out; aquí lo mantenemos en anim 2.
	p.gsp = 0x600
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, true)
	p.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)

	var boom_last := 0
	var star_last := 0
	var star_texs := BoostBurst.star_textures()
	var star_saw_last := false
	for age in range(1, 40):
		v.tick()
		var booms := pe.of_handle(BOOM_ACT1)
		if not booms.is_empty():
			boom_last = age
			if age == 1 and booms[0].sprite.texture != _texture(BOOM_ACT1, 0, 0, 16):
				v.free()
				sc.free()
				return "boom mirando izq no usó dir 16"
		var stars := pe.boost_stars_of(p)
		if not stars.is_empty():
			star_last = age
			# En el tick 8 (steps = 43*7/100 = 3) muestra la última imagen (star_3).
			if age == 8 and stars[0].sprite.texture == star_texs[3]:
				star_saw_last = true

	var left := pe.count()
	var nodes := pe.get_child_count()
	v.free()
	sc.free()
	if boom_last != 12 or star_last != 10 or not star_saw_last or left != 0 or nodes != 0:
		return "boom_last=%d (12), star_last=%d (10), ultima=%s, left=%d, nodes=%d" % [
			boom_last, star_last, str(star_saw_last), left, nodes]
	return true


# 1c. Acto 2 usa handle 1336 para 'Peel Out Boom' (9 imágenes, vel 30 -> 30 ticks).
func test_boost_boom_acto2() -> Variant:
	var sc := _scene(null, true)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var pe: PlayerEffects = v.player_effects
	# Animación 2 para que #50 no lo destruya antes de tiempo.
	p.gsp = 0x600
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	var last := 0
	var additive_ok := false
	for age in range(1, 40):
		v.tick()
		var booms := pe.of_handle(BOOM_ACT2)
		if not booms.is_empty():
			last = age
			if age == 1:
				var mat := booms[0].sprite.material as CanvasItemMaterial
				additive_ok = mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
	var left := pe.count()
	v.free()
	sc.free()
	if last != 30 or left != 0 or not additive_ok:
		return "acto 2 boom last=%d (30), left=%d, additive=%s" % [last, left, str(additive_ok)]
	return true


# 1e. #50 (F10 #52) y #51 (F10 #53): el boom se destruye al dejar la animación
# 2/29 y copia el ángulo de dibujo de Sonic en pendientes.
func test_boom_corte_y_angulo() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var pe: PlayerEffects = v.player_effects
	var bad: Array = []

	# En una rampa de 45° corriendo (anim 2): el boom gira con Sonic.
	p.gsp = 0x600
	p.grounded = true
	p.ground_angle = 0x20
	var animator := p.get_node_or_null("Animator") as PlayerAnimator
	if animator == null:
		v.free()
		sc.free()
		return "falta el Animator del jugador"
	animator.tick()
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	v.tick()
	var booms := pe.of_handle(BOOM_ACT1)
	if booms.size() != 1:
		bad.append("boom en rampa: %d" % booms.size())
	else:
		var rot: float = booms[0].sprite.rotation
		if not is_equal_approx(rot, animator.sprite.rotation) or not is_equal_approx(rot, PI / 4.0):
			bad.append("giro del boom %.4f, Sonic %.4f (esperado %.4f)" % [
				rot, animator.sprite.rotation, PI / 4.0])

	# Al perder la animación 2/29 (parado, anim 0) el boom desaparece.
	p.gsp = 0
	p.ground_angle = 0
	v.tick()
	if not pe.of_handle(BOOM_ACT1).is_empty():
		bad.append("el boom siguió vivo fuera de anim 2/29")

	# La misma secuencia sin rampa (giro 0) y con corte inmediato.
	p.gsp = 0x600
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	v.tick()
	p.gsp = 0
	v.tick()
	if not pe.of_handle(BOOM_ACT1).is_empty():
		bad.append("el boom no se destruyó al dejar de correr")
	if pe.get_child_count() != 0:
		bad.append("quedan %d nodos" % pe.get_child_count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 1d. Varios jugadores y culling: cada jugador tiene sus efectos y los de fuera
# de vista se ocultan pero igualmente terminan y se liberan.
func test_boost_varios_jugadores_y_culling() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p1: Player = sc.player
	var v := _view(level, true)
	var pe: PlayerEffects = v.player_effects
	_land(level, v)
	var p2: Player = level.add_player(ReplayInput.new(), p1.pixel_x() + 1200, p1.pixel_y())
	v.tick()

	p1.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)
	p2.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)
	v.tick()

	var fx1 := pe.of_player(p1)
	var fx2 := pe.of_player(p2)
	var bad: Array = []
	if fx1.size() != 1 or fx2.size() != 1:
		bad.append("p1=%d, p2=%d" % [fx1.size(), fx2.size()])
	else:
		if not fx1[0].sprite.visible:
			bad.append("efecto de p1 en vista debería ser visible")
		if fx2[0].sprite.visible:
			bad.append("efecto de p2 fuera de vista debería estar oculto por culling")

	for _i in 30:
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2a. Polvo al frenar / derrape (F9 G191 #1776-#1777):
# Con animación ANIM_SKID aparece 'Effects_Dust01' (handle 462, anim 4, 10
# imágenes vel 18 -> 56 ticks) a la altura de los pies (offset 13 - 14) y desaparece al acabar.
func test_polvo_frenado() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects

	# Corriendo a la derecha, pulsamos izquierda para frenar (ANIM_SKID).
	p.gsp = 0x600
	p.facing_left = false
	inp.left = true
	var spawned_pos := Vector2.INF
	var spawned_dir := -1
	var spawned_tex: Texture2D = null
	var valid_dirs := [6, 8]
	for _i in 6:
		level.tick()
		v.tick()
		var dusts := pe.of_handle(DUST)
		if not dusts.is_empty() and spawned_pos == Vector2.INF:
			spawned_pos = dusts[0].sprite.position
			spawned_dir = dusts[0].direction
			spawned_tex = dusts[0].sprite.texture
			var want := Vector2(p.pixel_x(), p.pixel_y() + p.height_radius
				+ PlayerAnimator.FLOOR_GAP + (PlayerEffects.SKID_DUST_OFFSET.y - PlayerEffects.FUSION_FOOT_OFFSET_Y))
			if spawned_pos.distance_to(want) > 2.0:
				var msg := "polvo frenado en %s, esperado cerca de %s" % [str(spawned_pos), str(want)]
				v.free()
				sc.free()
				return msg
			break

	var bad: Array = []
	if spawned_pos == Vector2.INF:
		bad.append("no salió polvo al frenar")
	elif not valid_dirs.has(spawned_dir) or spawned_tex != _texture(DUST, 4, 0, spawned_dir):
		bad.append("textura/dirección inicial del polvo de frenado incorrecta (dir=%d)" % spawned_dir)

	# Soltamos el frenado y avanzamos 60 ticks: el polvo (56 ticks) desaparece.
	inp.left = false
	p.gsp = 0
	for _i in 60:
		level.tick()
		v.tick()
	if pe.of_handle(DUST).size() != 0 or pe.get_child_count() != 0:
		bad.append("quedan %d polvos y %d nodos" % [pe.of_handle(DUST).size(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2a2. Frenado mirando a la izquierda (#1777): polvo con dir par de {5, 6, 7} -> {4, 6}.
func test_polvo_frenado_izquierda() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects

	p.gsp = -0x600
	p.facing_left = true
	inp.right = true
	var dust: PlayerEffects.Fx = null
	for _i in 6:
		level.tick()
		v.tick()
		var dusts := pe.of_handle(DUST)
		if not dusts.is_empty():
			dust = dusts[0]
			break
	var bad: Array = []
	var valid_dirs := [4, 6]
	if dust == null:
		bad.append("no salió polvo frenando a la izquierda")
	elif not valid_dirs.has(dust.direction) or dust.sprite.texture != _texture(DUST, 4, 0, dust.direction):
		bad.append("polvo izquierda dir=%d (esperado en %s)" % [dust.direction, str(valid_dirs)])
	inp.right = false
	p.gsp = 0
	for _i in 60:
		level.tick()
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2b. Polvo del spindash (F9 G192 #1780-#1781, #1784-#1785):
# Mientras p.spindash == true aparece 'Active 66' (handle 344, anim 0, 7
# imágenes vel 40, bucle) en (-4, 13) dir 16 (der) o (5, 13) dir 0 (izq), y se
# libera al soltar el spindash.
func test_polvo_spindash() -> Variant:
	var inp := HoldInput.new()
	var sc := _scene(inp)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects

	# Agacharse y cargar spindash mirando a la derecha.
	p.facing_left = false
	inp.down = true
	level.tick()
	v.tick()
	inp.jump = true
	level.tick()
	v.tick()

	var bad: Array = []
	var sd := pe.of_handle(SPINDASH_DUST)
	if not p.spindash or sd.size() != 1:
		bad.append("spindash=%s, sprites=%d" % [str(p.spindash), sd.size()])
	else:
		var fx: PlayerEffects.Fx = sd[0]
		var d_r := PlayerAnimationData.for_object(SPINDASH_DUST).get_direction(0, 16)
		var want_r := Vector2(p.pixel_x() - 4,
			p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP - PlayerAnimator.foot_line(d_r))
		if fx.sprite.position != want_r or fx.direction != 16 or fx.sprite.texture != _texture(SPINDASH_DUST, 0, 0, 16):
			bad.append("spindash der: pos=%s (esperada %s), dir=%d" % [str(fx.sprite.position), str(want_r), fx.direction])
		# Comprobamos también mirando a la izquierda (#1781).
		p.facing_left = true
		v.tick()
		var d_l := PlayerAnimationData.for_object(SPINDASH_DUST).get_direction(0, 0)
		var want_l := Vector2(p.pixel_x() + 5,
			p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP - PlayerAnimator.foot_line(d_l))
		if fx.sprite.position != want_l or fx.direction != 0:
			bad.append("spindash izq: pos=%s (esperada %s), dir=%d" % [str(fx.sprite.position), str(want_l), fx.direction])

	# Al soltar abajo termina el spindash y el sprite desaparece en el acto.
	inp.down = false
	inp.jump = false
	level.tick()
	v.tick()
	if pe.of_handle(SPINDASH_DUST).size() != 0 or pe.get_child_count() != 0:
		bad.append("tras soltar spindash quedan %d sprites y %d nodos" % [pe.of_handle(SPINDASH_DUST).size(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2c. Polvo del peel-out (F9 G3 #47-#48): via effect_requested crea
# 'Effects_Dust01' a la altura de los pies (offset 16 - 14) y desaparece tras 56 ticks.
func test_polvo_peelout() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var pe: PlayerEffects = v.player_effects

	p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), false)
	var want_pos := Vector2(p.pixel_x(), p.pixel_y() + p.height_radius
		+ PlayerAnimator.FLOOR_GAP + (C.PEELOUT_DUST_OFFSET_Y - PlayerEffects.FUSION_FOOT_OFFSET_Y))
	var last := 0
	for age in range(1, 65):
		v.tick()
		var dusts := pe.of_handle(DUST)
		if not dusts.is_empty():
			last = age
			if age == 1 and dusts[0].sprite.position != want_pos:
				var msg := "peelout polvo en %s (esperado %s)" % [str(dusts[0].sprite.position), str(want_pos)]
				v.free()
				sc.free()
				return msg
	var left := pe.count()
	v.free()
	sc.free()
	if last != 56 or left != 0:
		return "peelout polvo last=%d (56), left=%d" % [last, left]
	return true


# 3a. Escudos normal, fuego (back detrás y front delante), eléctrico y agua
# (F9 G116-G119 #991-#1034): posición, animación, capa z y liberación al perderlos.
func test_escudos_capas_posicion_y_desaparicion() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var bad: Array = []

	# Normal (#993): handle 242, centrado en (0, 0) de pie (en vez del defecto
	# (X+2, Y-4) del original), z 0 (delante) y alfa semitransparente de #2302:
	# (128 - 75) / 128.
	p.shield = PlayerHealth.SHIELD_NORMAL
	v.tick()
	var sh := pe.of_handle(242)
	if sh.size() != 1:
		bad.append("normal: %d sprites" % sh.size())
	else:
		var fx: PlayerEffects.Fx = sh[0]
		if fx.sprite.position != Vector2(p.pixel_x(), p.pixel_y()) \
				or fx.sprite.z_index != PlayerEffects.Z_FRONT \
				or fx.sprite.texture != _texture(242, 0, 0, 0):
			bad.append("normal pos/z/tex mal: %s z=%d" % [str(fx.sprite.position), fx.sprite.z_index])
		var shield_alpha := BlendTable.alpha_for(242)
		if not is_equal_approx(fx.sprite.modulate.a, shield_alpha):
			bad.append("alfa del escudo normal %.4f (esperado %.4f)" % [
				fx.sprite.modulate.a, shield_alpha])

	# Fuego (#997/#998): Back (471) en Z_BACK (-1) y Front (1003) en Z_FRONT (0),
	# (0, -4) de pie y (0, -1) en bola (anim 7).
	p.shield = PlayerHealth.SHIELD_FIRE
	v.tick()
	var fb := pe.of_handle(471)
	var ff := pe.of_handle(1003)
	if pe.of_handle(242).size() != 0 or fb.size() != 1 or ff.size() != 1:
		bad.append("fuego: normal=%d back=%d front=%d" % [pe.of_handle(242).size(), fb.size(), ff.size()])
	else:
		if fb[0].sprite.z_index != PlayerEffects.Z_BACK or ff[0].sprite.z_index != PlayerEffects.Z_FRONT:
			bad.append("fuego z: back=%d front=%d" % [fb[0].sprite.z_index, ff[0].sprite.z_index])
		if fb[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() - 4) \
				or ff[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() - 4):
			bad.append("fuego de pie en %s" % str(ff[0].sprite.position))
		p.rolling = true
		v.tick()
		if ff[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() - 1) \
				or fb[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() - 1):
			bad.append("fuego en bola en front=%s back=%s (esperado y-1)" % [
				str(ff[0].sprite.position), str(fb[0].sprite.position)])
		p.rolling = false

	# Eléctrico (#1014/#1015): handle 311, (0, -2) de pie, (0, 0) en bola.
	p.shield = PlayerHealth.SHIELD_LIGHTNING
	v.tick()
	var sm := pe.of_handle(311)
	if sm.size() != 1 or sm[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() - 2) \
			or sm[0].sprite.z_index != PlayerEffects.Z_FRONT:
		bad.append("eléctrico de pie mal")
	p.rolling = true
	v.tick()
	if sm.size() == 1 and sm[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y()):
		bad.append("eléctrico en bola en %s" % str(sm[0].sprite.position))
	p.rolling = false

	# Agua (#1030/#1031): handle 1012, (0, 4) de pie, (0, 6) en bola (los
	# valores del original (0, 0) y (0, 5) eran un defecto de centrado).
	p.shield = PlayerHealth.SHIELD_AQUA
	v.tick()
	var sa := pe.of_handle(1012)
	if sa.size() != 1 or sa[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() + 4) \
			or sa[0].sprite.z_index != PlayerEffects.Z_FRONT:
		bad.append("agua de pie mal")
	p.rolling = true
	v.tick()
	if sa.size() == 1 and sa[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() + 6):
		bad.append("agua en bola en %s" % str(sa[0].sprite.position))
	p.rolling = false

	# Con invencibilidad (#2299, F10 #2236) no se dibuja ninguno de los cuatro.
	var shields_by_handles := {
		PlayerHealth.SHIELD_NORMAL: [242],
		PlayerHealth.SHIELD_FIRE: [471, 1003],
		PlayerHealth.SHIELD_LIGHTNING: [311],
		PlayerHealth.SHIELD_AQUA: [1012],
	}
	for shield: int in shields_by_handles:
		p.shield = shield
		p.invincible = true
		v.tick()
		for handle: int in shields_by_handles[shield]:
			if not pe.of_handle(handle).is_empty():
				bad.append("escudo %d (handle %d) visible con invencibilidad" % [shield, handle])
		p.invincible = false
	p.shield = PlayerHealth.SHIELD_AQUA

	# Al perder el escudo desaparecen sus nodos en el acto (y las estrellas de
	# invencibilidad que hayan nacido acaban tras 12 ticks).
	p.shield = PlayerHealth.SHIELD_NONE
	v.tick()
	if pe.of_handle(1012).size() != 0 or pe.of_handle(242).size() != 0 \
			or pe.of_handle(471).size() != 0 or pe.of_handle(1003).size() != 0 \
			or pe.of_handle(311).size() != 0:
		bad.append("al quitar escudo siguen vivos sprites de escudo")
	for _i in 15:
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("al quitar escudo quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 4. Invencibilidad (F9 G149 #1201-#1203):
# Cada 3 ticks (50 ms) aparece 'Active 30' (handle 1068, anim 0, 3 imágenes a
# vel 25 -> 12 ticks) en [-16..15, -16..15] del jugador y desaparece al acabar.
func test_invencibilidad_estrellas() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects

	p.invincible = true
	p.invincibility_time = 100
	var bad: Array = []
	var seen := {}
	for tick_i in range(1, 10):
		v.tick()
		for st: PlayerEffects.Fx in pe.of_handle(1068):
			if not seen.has(st):
				seen[st] = tick_i
				var dx := int(st.sprite.position.x) - p.pixel_x()
				var dy := int(st.sprite.position.y) - p.pixel_y()
				if dx < -16 or dx > 15 or dy < -16 or dy > 15:
					bad.append("estrella fuera de rango (%d,%d)" % [dx, dy])
				if st.sprite.texture != _texture(1068, 0, 0, 0):
					bad.append("estrella no empezó en imagen 0")
	# En 9 ticks (ticks 1, 4, 7) deben haber nacido 3 estrellas.
	if seen.size() != 3:
		bad.append("esperadas 3 estrellas en 9 ticks, nacieron %d" % seen.size())

	# Apagamos invencibilidad y comprobamos que la última estrella (nacida en
	# tick 7, vive 12 ticks -> hasta tick 18) desaparece en el tick 19.
	p.invincible = false
	p.invincibility_time = 0
	var last := 0
	for tick_i in range(10, 25):
		v.tick()
		if not pe.of_handle(1068).is_empty():
			last = tick_i
	if last != 18 or pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("last=%d (18), left=%d, nodes=%d" % [last, pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3b. level.remove_player(p): en el tick siguiente se poda el estado por jugador,
# se desconecta effect_requested y sus emisiones ya no crean efectos.
func test_remove_player_poda_y_desconecta() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p1: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var p2 := level.add_player(ReplayInput.new(), p1.pixel_x() + 200, p1.pixel_y())
	v.tick()
	var pid := p2.get_instance_id()
	p2.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)
	v.tick()

	var bad: Array = []
	if pe.of_player(p2).size() != 1:
		bad.append("antes de quitar: %d efectos de p2" % pe.of_player(p2).size())
	level.remove_player(p2)
	v.tick()
	if pe._prev_anim.has(pid) or pe._skid_pulse.has(pid) or pe._invincible_ticks.has(pid):
		bad.append("quedó estado por jugador de p2")
	if p2.effect_requested.get_connections().size() != 0:
		bad.append("effect_requested de p2 sigue conectada (%d)" % p2.effect_requested.get_connections().size())
	p2.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	v.tick()
	if not pe.of_handle(BOOM_ACT1).is_empty():
		bad.append("un p2 quitado siguió creando booms")
	for _i in 30:
		v.tick()
	if pe.get_child_count() != 0:
		bad.append("quedan %d nodos" % pe.get_child_count())
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3c. Jugador capturado por el Anillo Gigante (p.visible == false): sin escudos
# ni estrellas nuevas (#1937/#1938).
func test_capturado_sin_escudos_ni_estrellas() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	_land(level, v)
	var pe: PlayerEffects = v.player_effects
	var bad: Array = []
	p.shield = PlayerHealth.SHIELD_FIRE
	v.tick()
	if pe.of_handle(471).is_empty() or pe.of_handle(1003).is_empty():
		bad.append("el escudo de fuego no se dibujó antes de capturar")
	level.capture_for_special_stage(p, 1, -1)
	if p.visible:
		bad.append("el jugador capturado sigue visible")
	v.tick()
	if not pe.of_handle(471).is_empty() or not pe.of_handle(1003).is_empty():
		bad.append("escudos flotando sobre el jugador capturado")
	p.invincible = true
	p.invincibility_time = 50
	for _i in 10:
		v.tick()
	if not pe.of_handle(1068).is_empty():
		bad.append("estrellas de invencibilidad sobre el jugador capturado")
	level.release_captured_player(p)
	p.invincible = false
	p.invincibility_time = 0
	v.tick()
	if not p.visible:
		bad.append("el jugador no volvió a ser visible al liberarlo")
	if pe.of_handle(471).is_empty() or pe.of_handle(1003).is_empty():
		bad.append("el escudo no volvió tras liberar al jugador")
	p.shield = PlayerHealth.SHIELD_NONE
	for _i in 60:
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 3d. Muerte y reaparición en el Lamp Post: los efectos del jugador se liberan
# durante la muerte y vuelven a dibujarse tras reaparecer en el checkpoint.
func test_muerte_y_reaparicion_en_lamp_post() -> Variant:
	var made := _lamp_level()
	var lv: Level = made[0]
	var p: Player = made[1]
	var pe := PlayerEffects.new()
	pe.setup(lv)
	var bad: Array = []

	p.rings = 10
	lv.tick()
	pe.tick(Rect2i(), false)
	p.shield = PlayerHealth.SHIELD_FIRE
	lv.tick()
	pe.tick(Rect2i(), false)
	if pe.of_handle(471).is_empty() or pe.of_handle(1003).is_empty():
		bad.append("el escudo de fuego no se dibujó antes de morir")
	p.invincible = true
	p.invincibility_time = 60
	lv.tick()
	pe.tick(Rect2i(), false)
	if pe.of_handle(1068).is_empty():
		bad.append("no salieron estrellas de invencibilidad antes de morir")

	PlayerHealth.kill(p)
	var cleared_while_dead := false
	var respawned := false
	for i in 220:
		lv.tick()
		pe.tick(Rect2i(), false)
		if p.dead and i >= 30 and pe.count() == 0:
			cleared_while_dead = true
		if not p.dead and not p.gone and p.pixel_x() == 400 and i >= 150:
			respawned = true
			break
	if not cleared_while_dead:
		bad.append("quedaron efectos durante la muerte")
	if not respawned:
		bad.append("no reapareció en el Lamp Post (dead=%s, gone=%s, x=%d)" % [
			str(p.dead), str(p.gone), p.pixel_x()])
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("al reaparecer quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])

	# Tras reaparecer, los efectos vuelven con el nuevo estado del jugador.
	p.invincible = false
	p.invincibility_time = 0
	p.shield = PlayerHealth.SHIELD_NORMAL
	lv.tick()
	pe.tick(Rect2i(), false)
	var sh := pe.of_handle(242)
	if sh.size() != 1:
		bad.append("tras reaparecer no se dibujó el escudo normal (%d)" % sh.size())
	elif not is_equal_approx(sh[0].sprite.modulate.a, BlendTable.alpha_for(242)):
		bad.append("alfa del escudo tras reaparecer %.4f" % sh[0].sprite.modulate.a)
	p.shield = PlayerHealth.SHIELD_NONE
	for _i in 60:
		lv.tick()
		pe.tick(Rect2i(), false)
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("al final quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	pe.free()
	lv.free()
	return true if bad.is_empty() else str(bad)


func _run_example_replay(with_effects: bool) -> Array:
	var rf := ReplayFile.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr").simplify_path()
	if not rf.load(path):
		return [rf.error_message]
	var sc: Node2D = SCENE.instantiate()
	sc.setup(rf.screen, false, ReplayInput.new(rf.frames))
	var level: Level = sc.level
	level.rng_seed = rf.rng_seed
	var p: Player = sc.player
	var v: LevelObjectsView = VIEW.new()
	v.effects_enabled = with_effects
	v.setup(level)
	var h := 0
	for _i in rf.frames.size():
		level.tick()
		v.tick()
		h = ReplayFile.hash_step(h, p)
	var ok := h == rf.final_hash and Vector2i(p.x_sub, p.y_sub) == rf.final_pos
	var out := [h, ok, p.rings, p.score, p.x_sub, p.y_sub, level.next_random(1000000)]
	v.free()
	sc.free()
	return out


# Final a1): el hash del replay de ejemplo es idéntico con y sin efectos.
func test_replay_ejemplo_hash_igual_con_y_sin_efectos() -> Variant:
	var with_fx := _run_example_replay(true)
	var without_fx := _run_example_replay(false)
	if with_fx != without_fx or with_fx.size() < 2 or not with_fx[1]:
		return "con=%s, sin=%s" % [str(with_fx), str(without_fx)]
	return true


## Corrida por fases con un solo jugador: guarda hash, máximo de efectos y qué
## handles aparecieron en cada fase.
class PhaseRunner:
	extends RefCounted
	var level: Level
	var view: LevelObjectsView
	var player: Player
	var input: HoldInput
	var scene: Node2D
	var fx: PlayerEffects = null
	var hash := 0
	var most := 0
	var phase := ""
	var seen_by_phase := {}

	func start_phase(name: String) -> void:
		phase = name
		if not seen_by_phase.has(name):
			seen_by_phase[name] = {}

	func tick(n: int) -> void:
		for _i in n:
			level.tick()
			view.tick()
			hash = ReplayFile.hash_step(hash, player)
			if fx != null:
				most = maxi(most, fx.count())
				var seen: Dictionary = seen_by_phase.get(phase, {})
				for f: PlayerEffects.Fx in fx.get_alive():
					seen[f.handle] = true
				seen_by_phase[phase] = seen

	func seen(name: String) -> Dictionary:
		return seen_by_phase.get(name, {})

	func free_all() -> void:
		view.free()
		scene.free()


## Provoca cada estado por separado (escudo, boost, frenado, spindash, peel-out
## real por level.tick() e invencibilidad) para que ninguno enmascare a otro.
func _run_phases(with_effects: bool, drain := 80) -> PhaseRunner:
	var r := PhaseRunner.new()
	r.input = HoldInput.new()
	r.scene = _scene(r.input)
	r.level = r.scene.level
	r.player = r.scene.player
	var v: LevelObjectsView = VIEW.new()
	v.effects_enabled = with_effects
	v.setup(r.level)
	r.view = v
	r.fx = v.player_effects
	var p := r.player
	var inp := r.input

	r.start_phase("entrada")
	r.tick(240)

	# 1. Escudo de fuego visible sin invencibilidad.
	r.start_phase("escudo")
	p.shield = PlayerHealth.SHIELD_FIRE
	r.tick(4)

	# 2. Boost (boom + estela).
	r.start_phase("boost")
	p.shield = PlayerHealth.SHIELD_NONE
	p.gsp = C.CHAOS_DASH_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS
	p.character.chaos_dash.fired = false
	inp.right = true
	r.tick(6)
	inp.right = false
	p.gsp = 0
	p.xsp = 0
	r.start_phase("boost_espera")
	r.tick(40)

	# 3. Frenado (polvo) hacia la derecha.
	r.start_phase("frenado")
	p.gsp = 0x600
	p.facing_left = false
	inp.left = true
	r.tick(6)
	inp.left = false
	p.gsp = 0
	p.xsp = 0
	r.start_phase("frenado_espera")
	r.tick(60)

	# 4. Spindash (polvo mientras dura).
	r.start_phase("spindash")
	p.spindash = false
	p.gsp = 0
	p.xsp = 0
	p.grounded = true
	inp.down = true
	r.tick(1)
	inp.jump = true
	r.tick(1)
	inp.jump = false
	r.tick(6)
	inp.down = false
	r.tick(2)

	# 5. Peel-out real: arriba + salto, 90 ticks de carga (boom al pasar de 80 y
	# polvo desde el tick 41), y salida.
	r.start_phase("peelout")
	p.spindash = false
	p.gsp = 0
	p.xsp = 0
	p.move_lock = 0
	p.rolling = false
	p.ducking = false
	p.grounded = true
	p.ground_angle = 0
	inp.down = false
	inp.left = false
	inp.right = false
	inp.jump = false
	r.tick(2)
	inp.up = true
	inp.jump = true
	r.tick(1)
	inp.jump = false
	r.tick(90)
	inp.up = false
	r.start_phase("peelout_salida")
	r.tick(20)
	p.gsp = 0
	p.xsp = 0

	# 6. Invencibilidad (estrellas; el escudo de fuego queda oculto).
	r.start_phase("invencibilidad")
	p.shield = PlayerHealth.SHIELD_FIRE
	p.invincible = true
	p.invincibility_time = 50
	r.tick(10)
	p.invincible = false
	p.invincibility_time = 0
	p.shield = PlayerHealth.SHIELD_NONE
	r.start_phase("drenaje")
	r.tick(drain)
	return r


# Final a2): con todos los efectos del jugador provocados por fases, física y
# RNG del nivel no cambian ni un bit.
func test_estado_igual_con_efectos_del_jugador_provocados() -> Variant:
	var with_fx := _run_phases(true, 80)
	var out_with := [with_fx.hash, with_fx.player.rings, with_fx.player.score,
		with_fx.player.x_sub, with_fx.player.y_sub,
		with_fx.level.next_random(1000000), with_fx.most]
	with_fx.free_all()
	var without_fx := _run_phases(false, 80)
	var out_without := [without_fx.hash, without_fx.player.rings, without_fx.player.score,
		without_fx.player.x_sub, without_fx.player.y_sub,
		without_fx.level.next_random(1000000), without_fx.most]
	var had_fx: bool = without_fx.fx != null
	without_fx.free_all()
	if out_with.slice(0, 6) != out_without.slice(0, 6) or out_with[6] < 5 \
			or out_without[6] != 0 or had_fx:
		return "con=%s, sin=%s" % [str(out_with), str(out_without)]
	return true


# Final b): cada fase comprueba sus handles (546, 903, 462, 344, 471, 1003,
# 1068) y, tras 600 ticks, no queda ningún nodo vivo en PlayerEffects.
func test_fases_handles_y_sin_fugas_600_ticks() -> Variant:
	var r := _run_phases(true, 600)
	var want := {
		"escudo": [471, 1003],
		"boost": [546],
		"frenado": [462],
		"spindash": [344],
		"peelout": [546, 462],
		"invencibilidad": [1068],
	}
	var bad: Array = []
	for name: String in want:
		var seen := r.seen(name)
		for handle: int in want[name]:
			if not seen.has(handle):
				bad.append("fase %s sin handle %d" % [name, handle])
	var all := {}
	for name: String in r.seen_by_phase:
		for handle: int in r.seen_by_phase[name]:
			all[handle] = true
	for handle: int in [546, 462, 344, 471, 1003, 1068]:
		if not all.has(handle):
			bad.append("no apareció el handle %d en ninguna fase" % handle)
	var left := r.fx.count()
	var nodes := r.fx.get_child_count()
	r.free_all()
	if not bad.is_empty():
		return str(bad)
	if left != 0 or nodes != 0:
		return "quedan %d efectos y %d nodos" % [left, nodes]
	return true
