extends RefCounted
## A36: efectos visuales del jugador (engine/render/player_effects.gd).
## Los valores esperados salen de los eventos del original y animations.json.

const C = preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/render/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall_2.tscn")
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
	p.chaos_dash_counter = C.CHAOS_DASH_TICKS
	p.chaos_dash_fired = false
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
		if b.sprite.position != Vector2(after_px, after_py) and b.sprite.position != Vector2(px, py):
			bad.append("boom en %s, jugador en (%d,%d)->(%d,%d)" % [str(b.sprite.position), px, py, after_px, after_py])

	# Avanzamos 6 ticks manteniendo el boost para generar varias 'starl 4'.
	var stars_seen := 0
	var star_offsets_ok := true
	var seen_ids := {}
	for _i in 6:
		p.gsp = C.CHAOS_DASH_SPEED
		level.tick()
		v.tick()
		for st: PlayerEffects.Fx in pe.of_handle(STAR_BOOST):
			if not seen_ids.has(st):
				seen_ids[st] = true
				stars_seen += 1
				var dx := int(st.sprite.position.x) - p.pixel_x()
				var dy := int(st.sprite.position.y) - p.pixel_y()
				if dx < -16 or dx > 15 or dy < -16 or dy > 15:
					star_offsets_ok = false
				if st.sprite.texture != _texture(STAR_BOOST, 0, 0, 0):
					bad.append("starl 4 no empezó en imagen 0")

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

	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, true)
	p.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)

	var boom_last := 0
	var star_last := 0
	var star_second_pass := false
	for age in range(1, 40):
		v.tick()
		var booms := pe.of_handle(BOOM_ACT1)
		if not booms.is_empty():
			boom_last = age
			if age == 1 and booms[0].sprite.texture != _texture(BOOM_ACT1, 0, 0, 16):
				v.free()
				sc.free()
				return "boom mirando izq no usó dir 16"
		var stars := pe.of_handle(STAR_BOOST)
		if not stars.is_empty():
			star_last = age
			# En el tick 14 (steps = 49*13/100 = 6) vuelve a imagen 0 (segunda pasada).
			if age == 14 and stars[0].sprite.texture == _texture(STAR_BOOST, 0, 0, 0):
				star_second_pass = true

	var left := pe.count()
	var nodes := pe.get_child_count()
	v.free()
	sc.free()
	if boom_last != 12 or star_last != 25 or not star_second_pass or left != 0 or nodes != 0:
		return "boom_last=%d (12), star_last=%d (25), 2a_pasada=%s, left=%d, nodes=%d" % [
			boom_last, star_last, str(star_second_pass), left, nodes]
	return true


# 1c. Acto 2 usa handle 1336 para 'Peel Out Boom' (9 imágenes, vel 30 -> 30 ticks).
func test_boost_boom_acto2() -> Variant:
	var sc := _scene(null, true)
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var pe: PlayerEffects = v.player_effects
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	var last := 0
	for age in range(1, 40):
		v.tick()
		if not pe.of_handle(BOOM_ACT2).is_empty():
			last = age
	var left := pe.count()
	v.free()
	sc.free()
	if last != 30 or left != 0:
		return "acto 2 boom last=%d (30), left=%d" % [last, left]
	return true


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
# imágenes vel 18 -> 56 ticks) en (0, 13) del jugador y desaparece al acabar.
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
	var spawned_tex: Texture2D = null
	for _i in 6:
		level.tick()
		v.tick()
		var dusts := pe.of_handle(DUST)
		if not dusts.is_empty() and spawned_pos == Vector2.INF:
			spawned_pos = dusts[0].sprite.position
			spawned_tex = dusts[0].sprite.texture
			var want := Vector2(p.pixel_x(), p.pixel_y() + 13)
			if spawned_pos.distance_to(want) > 2.0:
				v.free()
				sc.free()
				return "polvo frenado en %s, esperado cerca de %s" % [str(spawned_pos), str(want)]
			break

	var bad: Array = []
	if spawned_pos == Vector2.INF:
		bad.append("no salió polvo al frenar")
	elif spawned_tex != _texture(DUST, 4, 0, 6):
		bad.append("textura inicial del polvo de frenado incorrecta")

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
		var want_r := Vector2(p.pixel_x() - 4, p.pixel_y() + 13)
		if fx.sprite.position != want_r or fx.direction != 16 or fx.sprite.texture != _texture(SPINDASH_DUST, 0, 0, 16):
			bad.append("spindash der: pos=%s (esperada %s), dir=%d" % [str(fx.sprite.position), str(want_r), fx.direction])
		# Comprobamos también mirando a la izquierda (#1781).
		p.facing_left = true
		v.tick()
		var want_l := Vector2(p.pixel_x() + 5, p.pixel_y() + 13)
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
# 'Effects_Dust01' en (0, 16) y desaparece tras 56 ticks.
func test_polvo_peelout() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = sc.player
	var v := _view(level)
	var pe: PlayerEffects = v.player_effects

	p.effect_requested.emit(C.PEELOUT_DUST_EFFECT, Vector2i(0, C.PEELOUT_DUST_OFFSET_Y), false)
	var last := 0
	for age in range(1, 65):
		v.tick()
		var dusts := pe.of_handle(DUST)
		if not dusts.is_empty():
			last = age
			if age == 1 and dusts[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() + 16):
				v.free()
				sc.free()
				return "peelout polvo en %s" % str(dusts[0].sprite.position)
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

	# Normal (#993): handle 242, (X+2, Y-4), z 0 (delante).
	p.shield = PlayerHealth.SHIELD_NORMAL
	v.tick()
	var sh := pe.of_handle(242)
	if sh.size() != 1:
		bad.append("normal: %d sprites" % sh.size())
	else:
		var fx: PlayerEffects.Fx = sh[0]
		if fx.sprite.position != Vector2(p.pixel_x() + 2, p.pixel_y() - 4) \
				or fx.sprite.z_index != PlayerEffects.Z_FRONT \
				or fx.sprite.texture != _texture(242, 0, 0, 0):
			bad.append("normal pos/z/tex mal: %s z=%d" % [str(fx.sprite.position), fx.sprite.z_index])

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
		if ff[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() - 1):
			bad.append("fuego en bola en %s (esperado y-1)" % str(ff[0].sprite.position))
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

	# Agua (#1030/#1031): handle 1012, (0, 0) de pie, (0, 5) en bola.
	p.shield = PlayerHealth.SHIELD_AQUA
	v.tick()
	var sa := pe.of_handle(1012)
	if sa.size() != 1 or sa[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y()) \
			or sa[0].sprite.z_index != PlayerEffects.Z_FRONT:
		bad.append("agua de pie mal")
	p.rolling = true
	v.tick()
	if sa.size() == 1 and sa[0].sprite.position != Vector2(p.pixel_x(), p.pixel_y() + 5):
		bad.append("agua en bola en %s" % str(sa[0].sprite.position))
	p.rolling = false

	# Con invencibilidad los escudos elementales se ocultan (#1003/#1016/#1033).
	p.invincible = true
	v.tick()
	if pe.of_handle(1012).size() != 0:
		bad.append("escudo agua visible con invencibilidad")
	p.invincible = false

	# Al perder el escudo desaparecen todos los nodos.
	p.shield = PlayerHealth.SHIELD_NONE
	v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("al quitar escudo quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
