extends RefCounted
## A12: estados de solo dibujo del Player (balance, spring_launched,
## blink_time) y su uso en PlayerAnimator (anims 21/22, 14/20 y parpadeo).
## Esperados calculados a mano; ver los comentarios de cada prueba.

const H := preload("res://engine/tests/helpers.gd")
const REPLAY_TEST := preload("res://engine/tests/test_instances_and_replay.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


## Plataforma de terreno: celdas llenas en las columnas 10..19 y filas
## 10..15 (x de 160 a 319 px, superficie y = 160). Fuera, vacío.
static func _platform_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(10, 10, 10, 6, full)
	return m


## Jugador quieto (sin input) en x, de pie sobre la superficie (y = 140,
## radio_y 19), tras un tick. Devuelve [balance, anim, dirección dibujada,
## x_sub, y_sub, grounded].
static func _still_at(x: int) -> Array:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(x, 140)
	var a: PlayerAnimator = p.get_node("Animator")
	p.step()
	a.tick()
	var r := [p.balance, a.anim, a.drawn_direction(), p.x_sub, p.y_sub, p.grounded]
	p.free()
	return r


# a) Equilibrio.
# Borde derecho en x = 319. En x = 324: el sensor central (324, 159) no ve
# celda en dos filas (distancia >= 16 >= $C); el derecho (333) tampoco ->
# balance 1. El izquierdo (315) ve el suelo (distancia 0): sigue en el suelo.
# Borde izquierdo en x = 160. En x = 156: centro sin suelo, derecho (165) con
# suelo, izquierdo (147) sin celda -> -1. En x = 240, el centro ve suelo -> 0.
func test_equilibrio_bordes() -> Variant:
	var right := _still_at(324)
	var left := _still_at(156)
	var mid := _still_at(240)
	var want_r := [1, 21, 0, 324 << 8, 140 << 8, true]
	var want_l := [-1, 22, 16, 156 << 8, 140 << 8, true]
	var want_m := [0, 0, 0, 240 << 8, 140 << 8, true]
	if right != want_r:
		return "borde derecho: %s; esperado %s" % [str(right), str(want_r)]
	if left != want_l:
		return "borde izquierdo: %s; esperado %s" % [str(left), str(want_l)]
	if mid != want_m:
		return "en medio: %s; esperado %s" % [str(mid), str(want_m)]
	return true


# La dirección del equilibrio es la del borde, no la de facing (21 solo dir
# 0, 22 solo dir 16), y facing_left no cambia.
func test_equilibrio_no_cambia_facing() -> Variant:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(324, 140)
	p.facing_left = true
	var a: PlayerAnimator = p.get_node("Animator")
	p.step()
	a.tick()
	var r := [p.balance, a.anim, a.drawn_direction(), p.facing_left]
	p.free()
	if r != [1, 21, 0, true]:
		return "resultado: %s; esperado [1, 21, 0, true]" % str(r)
	return true


# Con gsp != 0 no hay equilibrio: en x = 324, tras un tick quieto (balance 1)
# se pone gsp = $100 y se recalcula: balance 0 y anim 1 (caminar).
func test_equilibrio_con_gsp() -> Variant:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(324, 140)
	p.step()
	var before := p.balance
	p.gsp = 0x100
	PlayerTerrain.update_balance(p)
	var with_gsp := p.balance
	var anim := PlayerAnimator.anim_for(p)
	p.free()
	if [before, with_gsp, anim] != [1, 0, 1]:
		return "resultado: %s; esperado [1, 0, 1]" % str([before, with_gsp, anim])
	return true


# Con abajo: en medio de la plataforma se agacha (anim 10, sin equilibrio); en
# el borde Sonic_Balance corre antes de Sonic_Duck y lo impide (A12b punto 5):
# no se agacha y sigue el equilibrio (anim 21).
func test_equilibrio_agachado() -> Variant:
	var r := []
	for x in [240, 324]:
		var src := ReplayInput.new().add(InputState.make(false, false, false, true), 2)
		var p := H.make_player(_platform_map(), src)
		p.set_pixel_position(x, 140)
		p.step()
		r.append([p.ducking, p.balance, PlayerAnimator.anim_for(p)])
		p.free()
	var want := [[true, 0, 10], [false, 1, 21]]
	if r != want:
		return "resultado: %s; esperado %s" % [str(r), str(want)]
	return true


# A12b punto 5 (Sonic_Balance salta Sonic_Lookup / Sonic_Duck y llama a
# Obj01_ResetScr). Borde derecho (x = 324): con abajo 130 ticks no se agacha,
# balance 1, bias de cámara 0; salto en el tick 131 = salto normal, sin
# spindash. Con arriba 130 ticks el bias tampoco se mueve.
func test_equilibrio_borde_sin_agacharse_ni_camara() -> Variant:
	var down_src := ReplayInput.new().add(InputState.make(false, false, false, true), 130).add(InputState.make(false, false, false, true, true, true), 1)
	var pd := H.make_player(_platform_map(), down_src)
	pd.set_pixel_position(324, 140)
	var ad: PlayerAnimator = pd.get_node("Animator")
	for i in 130:
		pd.step()
		ad.tick()
	var r := [pd.ducking, pd.balance, pd.camera_bias_offset, ad.anim]
	pd.step()
	ad.tick()
	r.append([pd.spindash, pd.jumping, pd.grounded])
	pd.free()
	var want := [false, 1, 0, 21, [false, true, false]]
	if r != want:
		return "abajo: %s; esperado %s" % [str(r), str(want)]
	var up_src := ReplayInput.new().add(InputState.make(false, false, true, false), 130)
	var pu := H.make_player(_platform_map(), up_src)
	pu.set_pixel_position(324, 140)
	for i in 130:
		pu.step()
	var ru := [pu.balance, pu.camera_bias_offset, pu.look_delay_counter]
	pu.free()
	if ru != [1, 0, 0]:
		return "arriba: %s; esperado [1, 0, 0]" % str(ru)
	return true


# A12b punto 5, estado previo no trivial: en el borde (x = 324) con ducking,
# contador de espera y bias de cámara ya puestos, un tick con abajo sostenido
# deja ducking en false, balance 1 y contador 0 (Obj01_ResetScr), y el bias
# baja 2 px hacia 0 (40 -> 38).
func test_equilibrio_borde_limpia_agachado_y_camara() -> Variant:
	var src := ReplayInput.new().add(InputState.make(false, false, false, true), 2)
	var p := H.make_player(_platform_map(), src)
	p.set_pixel_position(324, 140)
	p.camera_bias_offset = 40
	p.look_delay_counter = 120
	p.ducking = true
	p.step()
	var r := [p.ducking, p.balance, p.look_delay_counter, p.camera_bias_offset]
	p.free()
	var want := [false, 1, 0, 38]
	if r != want:
		return "resultado: %s; esperado %s" % [str(r), str(want)]
	return true


# El cálculo no toca la física: en el borde, llamar a update_balance varias
# veces no cambia posición, velocidades, ángulo ni las ranuras de ángulo.
func test_equilibrio_no_toca_fisica() -> Variant:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(324, 140)
	p.step()
	var before := [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, p.grounded, p._angle_slots]
	for i in 5:
		PlayerTerrain.update_balance(p)
	var after := [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, p.grounded, p._angle_slots]
	p.free()
	if before != after:
		return "cambió: %s -> %s" % [str(before), str(after)]
	return true


# Equilibrio sobre un objeto (standing_on): resorte Up (width_pixels 16) en
# x = 120. d1 = 16 + x - 120: borde izquierdo con d1 < 2 (x < 106), derecho
# con d1 >= 30 (x >= 134). Se usa el objeto sin nivel, solo para el cálculo.
func test_equilibrio_sobre_objeto() -> Variant:
	var s := Spring.create(1, "Spring", 120, 792, "yellow", "up")
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.on_object = true
	p.standing_on = s
	var r := []
	for x in [105, 106, 120, 133, 134]:
		p.set_pixel_position(x, 140)
		PlayerTerrain.update_balance(p)
		r.append(p.balance)
	p.free()
	if r != [-1, 0, 0, 0, 1]:
		return "resultado: %s; esperado [-1, 0, 0, 0, 1]" % str(r)
	return true


# b) Resorte. Mismo montaje que test_a6_resortes (resorte Up amarillo en
# (120, 792), suelo en y = 800, jugador cae desde (120, 740)): dispara en el
# frame 15 con ysp -2560. Desde ahí, en el aire, anim 14 con ysp < 0 y 20
# con ysp >= 0 (ysp sube 56 por frame: >= 0 desde el frame 61).
static func _spring_level(m: LevelCollisionMap, springs: Array) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(m)
	lv.set_objects([], [], springs)
	return lv


## 128 x 64 celdas, suelo lleno en las filas 50..63: superficie y = 800.
static func _tall_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	return m


static func _drop(lv: Level, x: int, y: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = false
	p.jumping = false
	p.ysp = 0
	p.xsp = 0
	p.gsp = 0
	return p


func test_resorte_arriba_anims() -> Variant:
	var lv := _spring_level(_tall_map(), [Spring.create(1, "Spring", 120, 792, "yellow", "up")])
	var p := _drop(lv, 120, 740)
	var a: PlayerAnimator = p.get_node("Animator")
	var at := {}
	var bad := []
	for f in range(1, 100):
		lv.tick()
		a.tick()
		if f in [14, 15, 16, 60, 61, 62]:
			at[f] = [p.spring_launched, p.ysp < 0, a.anim]
		if f >= 16 and not p.grounded:
			var want := 14 if p.ysp < 0 else 20
			if a.anim != want or not p.spring_launched:
				bad.append(f)
	lv.free()
	var want_at := {
		14: [false, false, 1],
		15: [true, true, 14],
		16: [true, true, 14],
		60: [true, true, 14],
		61: [true, false, 20],
		62: [true, false, 20],
	}
	for f in want_at:
		if at[f] != want_at[f]:
			return "frame %d: %s; esperado %s" % [f, str(at[f]), str(want_at[f])]
	if not bad.is_empty():
		return "anim de resorte incorrecta en los frames %s" % str(bad)
	return true


# Al aterrizar, spring_launched vuelve a false (y la anim deja el resorte).
# Suelo plano (y = 160); el jugador cae desde y = 100 con el flag puesto.
func test_resorte_se_borra_al_aterrizar() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.set_pixel_position(64, 100)
	p.grounded = false
	p.spring_launched = true
	var a: PlayerAnimator = p.get_node("Animator")
	var landed := -1
	var seen_fall := false
	for f in 60:
		p.step()
		a.tick()
		if not p.grounded:
			seen_fall = seen_fall or a.anim == 20
		elif landed < 0:
			landed = f
	var r := [landed >= 0, seen_fall, p.spring_launched, a.anim]
	p.free()
	if r != [true, true, false, 0]:
		return "resultado: %s; esperado [true, true, false, 0]" % str(r)
	return true


# Daño o muerte borran el flag (sin tocar la física: solo se mira el flag).
func test_resorte_se_borra_con_dano() -> Variant:
	var r := []
	for which in ["hurt", "dead"]:
		var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
		p.set_pixel_position(64, 60)
		p.grounded = false
		p.spring_launched = true
		p.set(which, true)
		p.step()
		r.append(p.spring_launched)
		p.free()
	if r != [false, false]:
		return "resultado: %s; esperado [false, false]" % str(r)
	return true


# Un resorte lateral no lo activa (montaje de test_resorte_lateral_por_cercania:
# rojo "right" en (200, 144), jugador quieto en (220, 140), dispara en el
# primer tick).
func test_resorte_lateral_no_marca() -> Variant:
	var lv := _spring_level(H.flat_floor_map(), [Spring.create(1, "Spring", 200, 144, "red", "right")])
	var p := lv.add_player(ReplayInput.new(), 220, 140)
	lv.tick()
	var r := [p.xsp, p.spring_launched]
	lv.free()
	if r != [4096, false]:
		return "resultado: %s; esperado [4096, false]" % str(r)
	return true


# c) Parpadeo (Obj01_Display: d0 = invulnerable_time antes de restar; dibuja
# si el bit 2 de d0 es 1). Con invulnerable_time = 16, los ticks 1..16 ven
# d0 = 16, 15, ..., 1: 16 oculto; 15..12 visible; 11..8 oculto; 7..4
# visible; 3..1 oculto. El tick 17 ve 0: visible.
func _blink(invuln: int, ticks: int) -> Array:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.invulnerable_time = invuln
	var a: PlayerAnimator = p.get_node("Animator")
	var out := []
	for i in ticks:
		p.step()
		a.tick()
		out.append(a.sprite.visible)
	out.append(a.visible)
	p.free()
	return out


func test_parpadeo_patron() -> Variant:
	var r := _blink(16, 17)
	var want := [false, true, true, true, true, false, false, false, false, true, true, true, true, false, false, false, true, true]
	if r != want:
		return "visibilidad: %s; esperado %s" % [str(r), str(want)]
	return true


func test_parpadeo_sin_invulnerabilidad() -> Variant:
	var r := _blink(0, 16)
	for v in r:
		if not v:
			return "con invulnerable_time 0 debe verse siempre: %s" % str(r)
	return true


# Herido: S2 dibuja siempre (Obj01_Hurt no pasa por Obj01_Display).
func test_parpadeo_herido_visible() -> Variant:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.set_pixel_position(64, 60)
	p.grounded = false
	p.hurt = true
	p.invulnerable_time = 120
	var a: PlayerAnimator = p.get_node("Animator")
	var r := []
	for i in 8:
		p.step()
		a.tick()
		r.append(a.sprite.visible)
	r.append(p.blink_time)
	p.free()
	if r != [true, true, true, true, true, true, true, true, 0]:
		return "resultado: %s" % str(r)
	return true


# d) Solo dibujo: el replay de test_instances_and_replay da la misma traza
# (posición, velocidades y estado) con el animador y sin él. Además se fija su
# estado final como constante, medido en la rama antes de A12b punto 5 (la
# física coincide con main: A12 solo añade estado de dibujo).
func _trace(with_animator: bool) -> PackedInt64Array:
	var script: ReplayInput = REPLAY_TEST.new()._script()
	var p := H.make_player(H.flat_floor_map(), script)
	var a: PlayerAnimator = p.get_node("Animator")
	if not with_animator:
		p.remove_child(a)
		a.free()
		a = null
	var out := PackedInt64Array()
	for i in 200:
		p.step()
		if a != null:
			a.tick()
		out.append_array([p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, int(p.facing_left), int(p.grounded), int(p.rolling), int(p.jumping), p.ground_angle])
	p.free()
	return out


func test_solo_dibujo_replay() -> Variant:
	var without := _trace(false)
	var with_a := _trace(true)
	if without.size() != 2000:
		return "traza incompleta"
	if without != with_a:
		return "el animador cambió la física"
	# Últimos 10 valores de la traza: x_sub, y_sub, gsp, xsp, ysp, facing_left,
	# grounded, rolling, jumping, ground_angle.
	var final := Array(without.slice(without.size() - 10))
	var want := [73469, 27400, -512, 204, 1360, 0, 0, 1, 1, 0]
	if final != want:
		return "estado final: %s; esperado %s" % [str(final), str(want)]
	return true


# Replay con Level: resorte, borde de equilibrio e invulnerabilidad. Suelo en
# las columnas 0..24 (borde derecho en x = 400); resorte Up en (128, 792);
# el jugador cae sobre él (tick ~15), vuela, aterriza, corre a la derecha 40
# ticks y frena junto al borde (x = 403, balance 1). invulnerable_time = 330.
# Devuelve la traza y los contadores [ticks con balance, spring_launched,
# blink_time].
func _level_trace(with_animator: bool) -> Array:
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 25, 14, full)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(m)
	lv.set_objects([], [], [Spring.create(1, "Spring", 128, 792, "yellow", "up")])
	var src := ReplayInput.new()
	src.add(InputState.make(), 140)
	src.add(InputState.make(false, true), 40)
	src.add(InputState.make(), 120)
	var p := lv.add_player(src, 128, 740)
	p.grounded = false
	p.invulnerable_time = 330
	var a: PlayerAnimator = p.get_node("Animator")
	if not with_animator:
		p.remove_child(a)
		a.free()
		a = null
	var out := PackedInt64Array()
	var cover := [0, 0, 0]
	for i in 300:
		lv.tick()
		if a != null:
			a.tick()
		out.append_array([p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, int(p.facing_left), int(p.grounded), int(p.rolling), int(p.jumping), p.ground_angle])
		cover[0] += int(p.balance != 0)
		cover[1] += int(p.spring_launched)
		cover[2] += int(p.blink_time != 0)
	lv.free()
	return [out, cover]


func test_solo_dibujo_replay_borde_resorte_parpadeo() -> Variant:
	var without := _level_trace(false)
	var with_a := _level_trace(true)
	if without[0] != with_a[0]:
		return "el animador cambió la física"
	var cover: Array = without[1]
	for c in cover:
		if c == 0:
			return "el replay no ejercitó balance/spring_launched/blink_time: %s" % str(cover)
	var trace: PackedInt64Array = without[0]
	var final := Array(trace.slice(trace.size() - 10))
	var want := [103375, 199888, 0, 0, 0, 0, 1, 0, 0, 0]
	if final != want:
		return "estado final: %s; esperado %s" % [str(final), str(want)]
	return true


# e) Dos jugadores: uno en el borde y otro en medio; cada uno su balance.
func test_dos_jugadores_equilibrio() -> Variant:
	var map := _platform_map()
	var pa := H.make_player(map, ReplayInput.new())
	var pb := H.make_player(map, ReplayInput.new())
	pa.set_pixel_position(324, 140)
	pb.set_pixel_position(240, 140)
	var aa: PlayerAnimator = pa.get_node("Animator")
	var ab: PlayerAnimator = pb.get_node("Animator")
	pa.step()
	pb.step()
	aa.tick()
	ab.tick()
	var r := [pa.balance, pb.balance, aa.anim, ab.anim]
	pa.free()
	pb.free()
	if r != [1, 0, 21, 0]:
		return "resultado: %s; esperado [1, 0, 21, 0]" % str(r)
	return true


# --- A12b: correcciones de AUD-A12 ----------------------------------------------

# Hallazgo 1. Sonic_ResetOnFloor reinicia la anim al aterrizar también sobre
# un objeto sólido: tras un resorte, caer sobre un Monitor y saltar en el tick
# siguiente da anim 7 (rodar), no 14/20.
func test_resorte_aterriza_en_objeto_y_salta() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(_tall_map())
	lv.set_objects([], [], [], [], [Monitor.create(1, "Monitor_10Rings", 120, 785, "10rings")])
	var p := lv.add_player(ReplayInput.new(), 120, 730)
	p.grounded = false
	p.spring_launched = true
	p.ysp = 0x200
	var a: PlayerAnimator = p.get_node("Animator")
	var landed := -1
	var r := []
	for f in range(1, 30):
		lv.tick()
		a.tick()
		if landed < 0 and p.on_object:
			landed = f
			r.append(p.spring_launched)
			p.input_source = ReplayInput.new().add(InputState.make(false, false, false, false, true, true), 1).add(InputState.make(false, false, false, false, false, true), 10)
		elif landed > 0 and f <= landed + 4:
			r.append([p.jumping, p.spring_launched, a.anim])
	lv.free()
	if landed < 0:
		return "no aterrizó sobre el monitor"
	var want := [false, [true, false, 7], [true, false, 7], [true, false, 7], [true, false, 7]]
	if r != want:
		return "resultado: %s; esperado %s" % [str(r), str(want)]
	return true


# Hallazgo 4. Resorte diagonal (Obj41_DiagonallyUp): activa spring_launched.
# Diagonal up_right en (120, 792); el jugador cae desde (125, 740).
func test_resorte_diagonal_marca() -> Variant:
	var lv := _spring_level(_tall_map(), [Spring.create(1, "Spring", 120, 792, "red", "diagonal_up_right")])
	var p := _drop(lv, 125, 740)
	var r: Variant = null
	for f in range(1, 40):
		lv.tick()
		if p.ysp < 0 and not p.grounded:
			r = [p.spring_launched, PlayerAnimator.anim_for(p)]
			break
	lv.free()
	if r != [true, 14]:
		return "resultado: %s; esperado [true, 14]" % str(r)
	return true


# Hallazgo 4. Resorte Down: no activa spring_launched (en el original los
# eventos #1233/#1241 sí ponen M = 39/40; pendiente de Zuy en DECISIONES.md).
# Montaje de test_resorte_abajo_desde_abajo: resorte en (120, 400), jugador
# en (120, 460) con ysp -1024; dispara en el frame 15 (ysp pasa a positivo).
func test_resorte_down_no_marca() -> Variant:
	var lv := _spring_level(_tall_map(), [Spring.create(1, "Spring", 120, 400, "yellow", "down")])
	var p := _drop(lv, 120, 460)
	p.ysp = -1024
	var fired := -1
	for f in range(1, 20):
		lv.tick()
		if p.ysp > 2000 and fired < 0:
			fired = f
			break
	var r := [fired > 0, p.spring_launched]
	lv.free()
	if r != [true, false]:
		return "resultado: %s; esperado [true, false]" % str(r)
	return true


# Hallazgo 4. Exclusiones de Sonic_Balance: en x = 324 (borde, balance 1) no
# hay equilibrio si rueda, carga spindash, tiene move_lock o el suelo no es
# plano ((ángulo + $20) & $C0 != 0).
func test_equilibrio_exclusiones() -> Variant:
	var r := []
	for which in ["base", "rolling", "spindash", "move_lock", "pendiente"]:
		var p := H.make_player(_platform_map(), ReplayInput.new())
		p.set_pixel_position(324, 140)
		p.step()
		match which:
			"rolling":
				p.rolling = true
			"spindash":
				p.spindash = true
			"move_lock":
				p.move_lock = 5
			"pendiente":
				p.ground_angle = 0x40
		PlayerTerrain.update_balance(p)
		r.append(p.balance)
		p.free()
	if r != [1, 0, 0, 0, 0]:
		return "resultado: %s; esperado [1, 0, 0, 0, 0]" % str(r)
	return true


# Hallazgo 1. Daño de pinchos con el flag puesto: queda en false ese mismo tick.
func test_resorte_dano_pinchos_mismo_tick() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	lv.set_objects([], [], [], [Spikes.create(1, "Hazard_Spikes_Up", 120, 144, "up")])
	var p := lv.add_player(ReplayInput.new(), 120, 100)
	p.rings = 10
	p.grounded = false
	p.spring_launched = true
	p.ysp = 0x200
	var r: Variant = null
	for f in range(1, 30):
		lv.tick()
		if p.hurt:
			r = p.spring_launched
			break
	lv.free()
	if r == null:
		return "no recibió daño"
	if r != false:
		return "spring_launched debe ser false en el tick del daño"
	return true


# Hallazgo 3. Time Over con invulnerable_time = 10 (bit 2 en 0): el sprite
# sigue visible y anim 4 (muerte). blink_time puede valer 10 en el primer tick
# (Time Over se activa en Level después de step()); el dibujo ya no lo mira.
func test_muerte_con_invulnerabilidad_visible() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	var p := lv.add_player(ReplayInput.new(), 120, 140)
	p.invulnerable_time = 10
	p.act_time = PhysicsConstants.TIME_OVER_TICKS - 1
	var a: PlayerAnimator = p.get_node("Animator")
	var r := []
	for i in 2:
		lv.tick()
		a.tick()
		r.append([p.dead, a.anim, a.sprite.visible])
	lv.free()
	var want := [[true, 4, true], [true, 4, true]]
	if r != want:
		return "resultado: %s; esperado %s" % [str(r), str(want)]
	return true
# Hallazgo 2. Muerte dentro de step(): caída por debajo del borde inferior del
# nivel (_level_bound -> KillCharacter) con invulnerable_time = 10. En el tick
# de la muerte dead ya es true cuando se evalúa Obj01_Display: blink_time = 0,
# anim 4 y sprite visible (sin la guarda valdría 10 y el bit 2 lo ocultaría).
func test_muerte_en_step_con_invulnerabilidad_visible() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(_platform_map())
	var p := lv.add_player(ReplayInput.new(), 64, 250)
	p.grounded = false
	p.ysp = 0x400
	p.invulnerable_time = 10
	var a: PlayerAnimator = p.get_node("Animator")
	var r: Variant = null
	for f in 60:
		lv.tick()
		a.tick()
		if p.dead:
			r = [p.dead, p.blink_time, a.anim, a.sprite.visible]
			break
	lv.free()
	if r == null:
		return "no murió por caída"
	var want := [true, 0, 4, true]
	if r != want:
		return "resultado: %s; esperado %s" % [str(r), str(want)]
	return true



# e) Dos jugadores: el resorte de uno no marca al otro. P1 cae sobre el
# resorte Up (120, 792); P2 cae lejos (x = 400) y aterriza en el suelo.
func test_dos_jugadores_resorte() -> Variant:
	var lv := _spring_level(_tall_map(), [Spring.create(1, "Spring", 120, 792, "yellow", "up")])
	var pa := _drop(lv, 120, 740)
	var pb := _drop(lv, 400, 740)
	var aa: PlayerAnimator = pa.get_node("Animator")
	var ab: PlayerAnimator = pb.get_node("Animator")
	for f in 30:
		lv.tick()
		aa.tick()
		ab.tick()
	var r := [pa.spring_launched, pb.spring_launched, aa.anim, ab.anim, pb.grounded]
	lv.free()
	if r != [true, false, 14, 0, true]:
		return "resultado: %s; esperado [true, false, 14, 0, true]" % str(r)
	return true
