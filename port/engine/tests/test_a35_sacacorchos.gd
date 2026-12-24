extends RefCounted
## A35: sacacorchos y rampas a cuadros de Final Fall (docs/DECISIONES.md, A35).
## Los valores esperados salen de los eventos (F9 G218, F10 G214), del layout y
## de las imágenes, no de las constantes del motor.

const SCENES := {1: preload("res://levels/final_fall/act_1/final_fall_1.tscn"), 2: preload("res://levels/final_fall/act_2/final_fall_2.tscn")}
const SCREEN := Vector2i(427, 240)

## Sacacorchos: [acto, id, x inicial, y de reposo, columnas inicial y final].
## 'Active 54': 402x100, hotspot (-4, 0); suelo en la fila 80, centro 20 px arriba.
const CORKSCREWS := [
	[1, 170, 5750, 1457, 5840, 6242],
	[2, 102, 2380, 706, 2425, 2827],
	[2, 319, 3420, 1587, 3507, 3909],
]


## Escena con el jugador apoyado en (x, y) a speed px/tick.
func _scene(act: int, x: int, y: int, speed: int, input: InputSource) -> Node2D:
	var sc: Node2D = SCENES[act].instantiate()
	sc.setup(SCREEN, false, input)
	_put(sc.player, x, y, speed)
	sc.level.camera.reset_to_target()
	return sc


func _put(p: Player, x: int, y: int, speed: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = true
	p.gsp = speed * 256


func _hold_right(ticks := 400) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(false, true), ticks)


## Avanza hasta ticks y devuelve las piezas pisadas, en orden, y el estado del
## jugador en el primer tick sin rampa tras la última.
func _ride(sc: Node2D, ticks: int) -> Dictionary:
	var p: Player = sc.player
	var out := {"ids": [], "ride_ticks": 0, "exit": {}, "min_y": 1 << 30}
	for t in ticks:
		sc.level.tick()
		if p.ramp != null:
			out["ride_ticks"] += 1
			out["min_y"] = mini(out["min_y"], p.pixel_y())
			if out["ids"].is_empty() or out["ids"].back() != p.ramp.id:
				out["ids"].append(p.ramp.id)
		elif not out["ids"].is_empty():
			out["exit"] = {"x": p.pixel_x(), "y": p.pixel_y(), "xsp": p.xsp, "ysp": p.ysp,
				"grounded": p.grounded, "rolling": p.rolling}
			break
	return out


# Todas las rampas de los dos actos, con su posición (layout y manifiesto) y el
# encadenado 23 -> 14 -> 71 del acto 2.
func test_inventario_de_rampas() -> Variant:
	var want := {
		1: {170: ["corkscrew_collision", 5840, -1], 211: ["speed_ramp", 2890, -1]},
		2: {102: ["corkscrew_collision", 2425, -1], 164: ["speed_ramp_long", 10078, 207],
			205: ["speed_ramp", 10100, 164], 207: ["speed_ramp_mirror", 10989, -1],
			319: ["corkscrew_collision", 3507, -1], 359: ["speed_ramp", 5109, -1]},
	}
	var bad: Array = []
	for act: int in want:
		var sc: Node2D = SCENES[act].instantiate()
		sc.setup(SCREEN, false, ReplayInput.new())
		var got := {}
		for r: CorkscrewRamp in sc.level.ramps:
			got[r.id] = [r.behavior, r.xs[0], r.next.id if r.next != null else -1]
		for id: int in want[act]:
			if got.get(id) != want[act][id]:
				bad.append("acto %d id %d: %s" % [act, id, str(got.get(id))])
		if got.size() != want[act].size():
			bad.append("acto %d: %d rampas" % [act, got.size()])
		sc.free()
	return true if bad.is_empty() else str(bad)


# a) A 4 y 6 px/tick se recorren los tres sacacorchos de punta a punta: suben
# los 80 px del montículo y salen apoyados por la derecha, a unos 7 px/tick (la
# bajada devuelve lo perdido y se sigue pulsando).
func test_sacacorchos_se_recorre() -> Variant:
	var bad: Array = []
	for c: Array in CORKSCREWS:
		for speed: int in [4, 6]:
			var sc := _scene(c[0], c[2], c[3], speed, _hold_right())
			var r := _ride(sc, 200)
			var e: Dictionary = r["exit"]
			var name := "acto %d id %d a %d" % [c[0], c[1], speed]
			if r["ids"] != [c[1]] or e.is_empty():
				bad.append("%s: piezas %s" % [name, str(r["ids"])])
			else:
				if not e["grounded"] or e["x"] < c[5] - 1 or e["y"] != c[3]:
					bad.append("%s: sale %s" % [name, str(e)])
				if e["xsp"] < 6 * 256 or e["xsp"] > 8 * 256 or e["ysp"] != 0:
					bad.append("%s: velocidad %s" % [name, str(e)])
				if r["min_y"] != c[3] - 80:
					bad.append("%s: cima %d" % [name, r["min_y"]])
				# Sigue por el terreno del otro lado.
				for t in 10:
					sc.level.tick()
				if not sc.player.grounded or sc.player.pixel_x() <= c[5]:
					bad.append("%s: no sigue por el suelo" % name)
			sc.free()
	return true if bad.is_empty() else str(bad)


# a) 'Active 23' del acto 1: continúa la pared hacia arriba, Sonic rueda (#2123)
# y sale al aire por arriba hacia la derecha, a 45 grados.
func test_rampa_curva_lanza_arriba() -> Variant:
	var sc := _scene(1, 2740, 2300, 12, _hold_right())
	var r := _ride(sc, 200)
	sc.free()
	var e: Dictionary = r["exit"]
	if r["ids"] != [211] or e.is_empty():
		return "piezas %s" % str(r["ids"])
	if e["grounded"] or not e["rolling"] or e["y"] > 1862:
		return "sale %s" % str(e)
	if e["xsp"] < 4 * 256 or e["ysp"] > -4 * 256 or absi(e["xsp"] + e["ysp"]) > 64:
		return "velocidad %s" % str(e)
	return true


# a) Cadena del acto 2: 23 -> 14 -> 71 y sigue por el suelo a la derecha.
func test_cadena_larga_del_acto_2() -> Variant:
	var sc := _scene(2, 9950, 1636, 18, _hold_right())
	var r := _ride(sc, 300)
	var p: Player = sc.player
	var after := {}
	if not r["exit"].is_empty():
		for t in 20:
			sc.level.tick()
		after = {"x": p.pixel_x(), "grounded": p.grounded}
	sc.free()
	if r["ids"] != [205, 164, 207]:
		return "piezas %s" % str(r["ids"])
	if not r["exit"]["grounded"] or after.is_empty() or not after["grounded"] or after["x"] <= 11060:
		return "salida %s, después %s" % [str(r["exit"]), str(after)]
	return true


# b) #2121 (Int(B) < 4): a 2 px/tick la máscara no es sólida y Sonic cae al
# foso en ambos sentidos (decisión de Zuy en A45: con |gsp| >= 4 recorre ambos).
func test_lento_cae() -> Variant:
	var bad: Array = []
	for c: Array in CORKSCREWS:
		# Sin pulsar nada, desde justo antes del foso.
		var slow := _scene(c[0], c[4] - 6, c[3], 2, ReplayInput.new())
		var r := _ride(slow, 60)
		if not r["ids"].is_empty() or slow.player.pixel_y() <= c[3] + 40:
			bad.append("id %d lento derecha: %s y=%d" % [c[1], str(r["ids"]), slow.player.pixel_y()])
		slow.free()
		var slow_left := _scene(c[0], c[5] + 6, c[3], -2, ReplayInput.new())
		r = _ride(slow_left, 60)
		if not r["ids"].is_empty() or slow_left.player.pixel_y() <= c[3] + 40:
			bad.append("id %d lento izquierda: %s y=%d" % [c[1], str(r["ids"]), slow_left.player.pixel_y()])
		slow_left.free()
	return true if bad.is_empty() else str(bad)


# b) Frenar a mitad: al bajar de 4 px/tick deja de ser sólido y cae.
func test_frenar_a_mitad_cae() -> Variant:
	var input := _hold_right(25)
	input.add(InputState.make(true, false), 60)
	var sc := _scene(1, 5750, 1457, 6, input)
	var r := _ride(sc, 80)
	sc.free()
	var e: Dictionary = r["exit"]
	if e.is_empty():
		return "no se soltó: %s" % str(r["ids"])
	return true if not e["grounded"] and e["x"] < 6000 and e["xsp"] < 4 * 256 else "sale %s" % str(e)


# c) Sobre el sacacorchos la animación es la 7 (#864) sin que Sonic ruede; fuera
# vuelve a la de correr. En 'Active 23' rueda, también con la 7.
func test_animacion_de_giro() -> Variant:
	var bad: Array = []
	for c: Array in [[1, 5750, 1457, 6], [1, 2740, 2300, 12]]:
		var sc := _scene(c[0], c[1], c[2], c[3], _hold_right())
		var p: Player = sc.player
		var animator := PlayerAnimator.new()
		animator.target = p
		var before := PlayerAnimator.anim_for(p)
		var on_ramp := 0
		var wrong := 0
		for t in 120:
			sc.level.tick()
			animator.tick()
			if p.ramp != null:
				on_ramp += 1
				if animator.anim != 7:
					wrong += 1
		if before == 7 or on_ramp < 20 or wrong != 0:
			bad.append("%s: antes %d, %d ticks, %d sin la 7" % [str(c), before, on_ramp, wrong])
		if c[1] == 5750 and (p.rolling or animator.anim == 7):
			bad.append("sacacorchos: al salir anim %d, rolling %s" % [animator.anim, p.rolling])
		animator.free()
		sc.free()
	return true if bad.is_empty() else str(bad)


# d) Se puede saltar a mitad del sacacorchos; en el aire la máscara se apaga
# (#2120), así que con un salto corto atraviesa 'Active 54' cayendo al foso.
func test_saltar_a_mitad() -> Variant:
	var input := _hold_right(30)
	input.add(InputState.make(false, false, false, false, true, true))
	input.add(InputState.new(), 200)
	var sc := _scene(1, 5750, 1457, 6, input)
	var p: Player = sc.player
	for t in 30:
		sc.level.tick()
	var was_on := p.ramp != null
	sc.level.tick()
	var jumped := p.ramp == null and not p.grounded and p.jumping and p.ysp < -4 * 256
	var again := false
	var crossed_pit := false
	for t in 150:
		sc.level.tick()
		again = again or p.ramp != null
		if p.pixel_x() > 5840 and p.pixel_x() < 6242 and p.pixel_y() > 1477:
			crossed_pit = true
	sc.free()
	if not was_on or not jumped:
		return "en rampa %s, saltó %s" % [was_on, jumped]
	if again:
		return "volvió a la rampa"
	return true if crossed_pit else "no cruzó Active 54 cayendo al foso"


# d) F9 #2120: cayendo desde el aire sobre 'Active 54', la máscara no es sólida
# aunque lleve velocidad suficiente.
func test_caer_desde_arriba_sobre_sacacorchos() -> Variant:
	var sc := _scene(1, 6000, 1320, 6, ReplayInput.new())
	var p: Player = sc.player
	p.grounded = false
	p.xsp = 6 * 256
	p.ysp = 0
	var touched := false
	var crossed_pit := false
	for t in 80:
		sc.level.tick()
		if p.ramp != null:
			touched = true
		if p.pixel_x() > 5840 and p.pixel_x() < 6242 and p.pixel_y() > 1477:
			crossed_pit = true
	sc.free()
	if touched:
		return "se apoyó en Active 54 desde el aire"
	return true if crossed_pit else "no cayó al foso atravesando Active 54"


# d) G71 #510 / G77 #565: sobre las rampas curvas el salto no hace nada.
func test_sin_salto_en_la_rampa_curva() -> Variant:
	var input := _hold_right(25)
	input.add(InputState.make(false, true, false, false, true, true))
	input.add(_hold_right(1).frames[0], 100)
	var sc := _scene(1, 2740, 2300, 12, input)
	var p: Player = sc.player
	for t in 25:
		sc.level.tick()
	var was_on := p.ramp != null
	sc.level.tick()
	var still := p.ramp != null and p.grounded and not p.jumping
	sc.free()
	return true if was_on and still else "en rampa %s, sigue %s" % [was_on, still]


# e) Dos jugadores en el mismo nivel: cada uno con su estado. El rápido hace lo
# mismo que solo; el lento cae al foso.
func test_dos_jugadores() -> Variant:
	var solo := _scene(1, 5750, 1457, 6, _hold_right())
	var alone: Array = []
	for t in 100:
		solo.level.tick()
		alone.append(Vector2i(solo.player.x_sub, solo.player.y_sub))
	solo.free()
	var sc := _scene(1, 5750, 1457, 6, _hold_right())
	var a: Player = sc.player
	var b: Player = sc.level.add_player(ReplayInput.new(), 5834, 1457)
	_put(b, 5834, 1457, 2)
	var diverged := -1
	var both := false
	var b_used := false
	for t in 100:
		sc.level.tick()
		if diverged < 0 and Vector2i(a.x_sub, a.y_sub) != alone[t]:
			diverged = t
		both = both or (a.ramp != null and b.pixel_y() > 1500)
		b_used = b_used or b.ramp != null
	var b_y := b.pixel_y()
	sc.free()
	if diverged >= 0:
		return "el rápido cambió en el tick %d" % diverged
	if b_used or b_y <= 1500 or not both:
		return "el lento: rampa %s, y=%d, a la vez %s" % [b_used, b_y, both]
	return true


# e) Los dos a la vez sobre el mismo sacacorchos, en puntos distintos.
func test_dos_jugadores_en_la_misma_rampa() -> Variant:
	var sc := _scene(1, 5750, 1457, 6, _hold_right())
	var a: Player = sc.player
	var b: Player = sc.level.add_player(_hold_right(), 5800, 1457)
	_put(b, 5800, 1457, 6)
	var together := 0
	for t in 120:
		sc.level.tick()
		if a.ramp != null and a.ramp == b.ramp and a.ramp_pos != b.ramp_pos:
			together += 1
	var xs := [a.pixel_x(), b.pixel_x()]
	sc.free()
	return true if together > 20 and xs[0] > 6242 and xs[1] > 6242 else "juntos %d, x %s" % [together, str(xs)]


# Recargar o recolocar saca al jugador de la rampa.
func test_recolocar_suelta_la_rampa() -> Variant:
	var sc := _scene(1, 5750, 1457, 6, _hold_right())
	var p: Player = sc.player
	for t in 30:
		sc.level.tick()
	var was_on := p.ramp != null
	p.set_pixel_position(5750, 1457)
	var released := p.ramp == null
	sc.free()
	return true if was_on and released else "en rampa %s, suelta %s" % [was_on, released]


# Hallazgo 2: frenar en la punta de 'Active 23' (ángulo 0xE0, cuadrante de suelo)
# desprende a Sonic al bajar de SLOPE_REPEL_MIN_SPEED en lugar de dejarlo parado.
func test_no_queda_parado_en_punta_de_rampa_curva() -> Variant:
	var inp := ReplayInput.new().add(InputState.make(false, true), 53)
	inp.add(InputState.make(true, false), 21)
	inp.add(InputState.new(), 120)
	var sc := _scene(1, 2740, 2300, 11, inp)
	var p: Player = sc.player
	var entered := false
	var stalled := false
	for t in 194:
		sc.level.tick()
		if p.ramp != null and p.ramp.id == 211:
			entered = true
			if p.gsp == 0:
				stalled = true
	var end_on := p.ramp != null
	sc.free()
	if not entered:
		return "no entró en id 211"
	if stalled or end_on:
		return "parado en punta: stalled=%s end_on=%s" % [stalled, end_on]
	return true


# Hallazgo 3: capture_for_special_stage limpia p.ramp; al liberar no vuelve a
# quedar enganchado con gsp == 0.
func test_captura_special_stage_suelta_la_rampa() -> Variant:
	var bad: Array = []
	for c: Array in [[1, 5750, 1457, 6, 30], [1, 2740, 2300, 12, 25]]:
		var sc := _scene(c[0], c[1], c[2], c[3], _hold_right())
		var p: Player = sc.player
		for t in c[4]:
			sc.level.tick()
		var before := p.ramp != null
		sc.level.capture_for_special_stage(p, c[0], 1)
		sc.level.tick()
		var during := p.ramp != null
		sc.level.release_captured_player(p)
		var after_rel := p.ramp != null
		for t in 10:
			sc.level.tick()
		var after_ticks := p.ramp != null
		sc.free()
		if not before or during or after_rel or after_ticks:
			bad.append("%s: before=%s during=%s rel=%s after=%s" % [
				str(c), before, during, after_rel, after_ticks])
	return true if bad.is_empty() else str(bad)


# Hallazgo 5: F10 #2053/#2054 ('Active 14' exige 9 px/tick): a 12 px/tick no
# llega con 9 al final de 'Active 23' y se rechaza; a 14 px/tick entra y se
# suelta al bajar de 9 en el domo.
func test_domo_rechaza_lento_y_suelta_bajo_9() -> Variant:
	var sc12 := _scene(2, 9950, 1636, 12, _hold_right())
	var r12 := _ride(sc12, 200)
	sc12.free()
	if r12["ids"] != [205] or r12["exit"].is_empty() or r12["exit"]["grounded"]:
		return "a 12: ids=%s exit=%s" % [str(r12["ids"]), str(r12["exit"])]
	var sc14 := _scene(2, 9950, 1636, 14, _hold_right())
	var r14 := _ride(sc14, 200)
	sc14.free()
	if r14["ids"] != [205, 164] or r14["exit"].is_empty() or r14["exit"]["grounded"]:
		return "a 14: ids=%s exit=%s" % [str(r14["ids"]), str(r14["exit"])]
	return true


# Hallazgo 5: entrada hacia la izquierda en 'Active 71' (id 207) y salida al
# aire por ramp_pos < 0.
func test_rampa_espejo_entrada_izquierda_y_salida_negativa() -> Variant:
	var left_in := ReplayInput.new().add(InputState.make(true, false), 200)
	var sc := _scene(2, 11120, 1656, -14, left_in)
	var r := _ride(sc, 200)
	sc.free()
	var e: Dictionary = r["exit"]
	if r["ids"] != [207] or e.is_empty():
		return "piezas %s" % str(r["ids"])
	if e["grounded"] or e["y"] > 1215 or e["xsp"] > -4 * 256 or e["ysp"] > -4 * 256:
		return "sale %s" % str(e)
	return true


# Hallazgo 5: F10 G71 #510 / G77 #565: el salto también se ignora sobre 'Active 14'
# y 'Active 71'.
func test_sin_salto_en_domo_y_espejo() -> Variant:
	var sc := _scene(2, 9950, 1636, 18, _hold_right(300))
	var p: Player = sc.player
	var checked := {164: false, 207: false}
	var bad: Array = []
	for t in 260:
		sc.level.tick()
		if p.ramp != null and checked.has(p.ramp.id) and not checked[p.ramp.id]:
			var rid := p.ramp.id
			checked[rid] = true
			p.input_source = ReplayInput.new() \
				.add(InputState.make(false, true, false, false, true, true)) \
				.add(InputState.make(false, true), 200)
			sc.level.tick()
			if p.ramp == null or p.ramp.id != rid or not p.grounded or p.jumping:
				bad.append("id %d: ramp=%s g=%s jump=%s" % [
					rid, str(p.ramp.id if p.ramp != null else -1), p.grounded, p.jumping])
	sc.free()
	for rid: int in checked:
		if not checked[rid]:
			bad.append("no pasó por id %d" % rid)
	return true if bad.is_empty() else str(bad)


# Hallazgo 5: daño, muerte, ahogo y control_locked liberan la rampa.
func test_suelta_rampa_con_dano_muerte_ahogo_y_control_locked() -> Variant:
	var bad: Array = []
	# Daño (con anillos para entrar en hurt).
	var sc := _scene(1, 5750, 1457, 6, _hold_right())
	var p: Player = sc.player
	p.rings = 5
	for t in 30:
		sc.level.tick()
	var on_before := p.ramp != null
	PlayerHealth.hurt(p, p.pixel_x() + 8, sc.level)
	sc.level.tick()
	if not on_before or not p.hurt or p.ramp != null:
		bad.append("daño: before=%s hurt=%s ramp=%s" % [on_before, p.hurt, p.ramp != null])
	sc.free()
	# Muerte.
	sc = _scene(1, 5750, 1457, 6, _hold_right())
	p = sc.player
	for t in 30:
		sc.level.tick()
	on_before = p.ramp != null
	PlayerHealth.kill(p)
	sc.level.tick()
	if not on_before or not p.dead or p.ramp != null:
		bad.append("muerte: before=%s dead=%s ramp=%s" % [on_before, p.dead, p.ramp != null])
	sc.free()
	# Ahogo.
	sc = _scene(1, 5750, 1457, 6, _hold_right())
	p = sc.player
	for t in 30:
		sc.level.tick()
	on_before = p.ramp != null
	sc.level.water_level = null
	p.water_level = null
	p.underwater = true
	p.air_left = 0
	p._air_timer = 0
	sc.level.tick()
	sc.level.tick()
	if not on_before or not p.drowning or p.ramp != null:
		bad.append("ahogo: before=%s drown=%s ramp=%s" % [on_before, p.drowning, p.ramp != null])
	sc.free()
	# control_locked: al quedarse sin entrada en 'Active 54', frena y se suelta.
	sc = _scene(1, 5750, 1457, 6, _hold_right())
	p = sc.player
	for t in 30:
		sc.level.tick()
	on_before = p.ramp != null
	p.control_locked = true
	for t in 80:
		sc.level.tick()
	if not on_before or p.ramp != null:
		bad.append("control_locked: before=%s ramp=%s" % [on_before, p.ramp != null])
	sc.free()
	return true if bad.is_empty() else str(bad)


# Hallazgo 6: si un resorte despega a Sonic desde 'Active 54' (después de
# Player.step, cuando p.ramp aún no se limpió pero grounded == false), anim_for
# devuelve ANIM_SPRING_UP desde el primer tick.
func test_resorte_desde_sacacorchos_anima_resorte_en_primer_tick() -> Variant:
	var sc := _scene(1, 5750, 1457, 6, _hold_right())
	var p: Player = sc.player
	for t in 30:
		sc.level.tick()
	var on_ramp := p.ramp != null and p.ramp.forces_ball()
	p.grounded = false
	p.spring_launched = true
	p.ysp = -10 * 256
	var anim := PlayerAnimator.anim_for(p)
	sc.free()
	if not on_ramp:
		return "no estaba en Active 54"
	return true if anim == PlayerAnimator.ANIM_SPRING_UP else "anim=%d" % anim
