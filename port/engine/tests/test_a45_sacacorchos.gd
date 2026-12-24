extends RefCounted
## A45: sacacorchos horizontal en ambos sentidos y capa detrás de 'Active 53'.

const SCENES := {1: preload("res://levels/final_fall/act_1/final_fall_1.tscn"), 2: preload("res://levels/final_fall/act_2/final_fall_2.tscn")}
const ESCENA_TEST := preload("res://engine/tests/test_a13_escena.gd")
const SCREEN := Vector2i(427, 240)

## [acto, ramp_id, y_reposo, x_inicio_cork, x_fin_cork, active53_id].
const CORKSCREWS := [
	[1, 170, 1457, 5840, 6242, 393],
	[2, 102, 706, 2425, 2827, 372],
	[2, 319, 1587, 3507, 3909, 275],
]


func _scene(act: int, x: int, y: int, speed: int, input: InputSource, decor := false) -> Node2D:
	var sc: Node2D = SCENES[act].instantiate()
	sc.setup(SCREEN, decor, input)
	_put(sc.player, x, y, speed)
	sc.level.camera.reset_to_target()
	return sc


func _put(p: Player, x: int, y: int, speed: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = true
	p.gsp = speed * 256
	p.facing_left = speed < 0


func _hold_left(ticks := 400) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(true, false), ticks)


func _hold_right(ticks := 400) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(false, true), ticks)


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


static func _tree_path(n: Node) -> Array[int]:
	var path: Array[int] = []
	var cur := n
	while cur != null and cur.get_parent() != null:
		path.append(cur.get_index())
		cur = cur.get_parent()
	path.reverse()
	return path


static func _draws_behind(a: Node, b: Node) -> bool:
	var za := ESCENA_TEST._effective_z(a)
	var zb := ESCENA_TEST._effective_z(b)
	if za != zb:
		return za < zb
	var pa := _tree_path(a)
	var pb := _tree_path(b)
	for i in mini(pa.size(), pb.size()):
		if pa[i] != pb[i]:
			return pa[i] < pb[i]
	return pa.size() < pb.size()


# 1. De derecha a izquierda con |gsp| >= 4 se entra por el extremo derecho,
# se sube los 80 px del montículo con animación 7 y se sale apoyado a la izquierda.
func test_sacacorchos_derecha_a_izquierda() -> Variant:
	var bad: Array = []
	for c: Array in CORKSCREWS:
		for speed: int in [-4, -6]:
			var sc := _scene(c[0], c[4] + 40, c[2], speed, _hold_left())
			var p: Player = sc.player
			var animator := p.get_node("Animator") as PlayerAnimator
			var r := {"ids": [], "ride_ticks": 0, "exit": {}, "min_y": 1 << 30, "bad_anim": 0}
			for t in 200:
				sc.level.tick()
				animator.tick()
				if p.ramp != null:
					r["ride_ticks"] += 1
					r["min_y"] = mini(r["min_y"], p.pixel_y())
					if animator.anim != PlayerAnimator.ANIM_ROLL:
						r["bad_anim"] += 1
					if r["ids"].is_empty() or r["ids"].back() != p.ramp.id:
						r["ids"].append(p.ramp.id)
				elif not r["ids"].is_empty():
					r["exit"] = {"x": p.pixel_x(), "y": p.pixel_y(), "xsp": p.xsp, "ysp": p.ysp,
						"grounded": p.grounded, "rolling": p.rolling}
					break
			var e: Dictionary = r["exit"]
			var tag := "acto %d id %d a %d" % [c[0], c[1], speed]
			if r["ids"] != [c[1]] or e.is_empty():
				bad.append("%s: piezas %s" % [tag, str(r["ids"])])
			else:
				if not e["grounded"] or e["x"] > c[3] + 1 or e["y"] != c[2]:
					bad.append("%s: sale %s" % [tag, str(e)])
				if e["xsp"] > -6 * 256 or e["xsp"] < -8 * 256 or e["ysp"] != 0:
					bad.append("%s: velocidad %s" % [tag, str(e)])
				if r["min_y"] != c[2] - 80 or r["bad_anim"] != 0:
					bad.append("%s: cima %d, sin anim7=%d" % [tag, r["min_y"], r["bad_anim"]])
				for t in 10:
					sc.level.tick()
				if not p.grounded or p.pixel_x() >= c[3]:
					bad.append("%s: no sigue por el suelo izquierdo" % tag)
			sc.free()
	return true if bad.is_empty() else str(bad)


# 2. Espejo sobre una máscara simétrica: mismo comportamiento al recorrerla de
# izquierda a derecha o al revés (entrada simétrica en ambos extremos, misma
# altura en la cima y salida apoyada en el extremo opuesto; ±1 tick por asr #8
# de Sonic_SlopeResist al subir).
func test_recorrido_espejo_simetrico() -> Variant:
	var w := 201
	var h := 60
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in w:
		var dx := absf(float(x - 100)) / 100.0
		var top_y := clampi(int(round(10.0 + 40.0 * dx * dx)), 0, h - 1)
		for y in range(top_y, h):
			img.set_pixel(x, y, Color(1, 0, 0, 1))
	var ramp := CorkscrewRamp.create(999, "Active 54", "corkscrew_collision", img, Vector2i(1000, 500))
	if ramp == null:
		return "no creó rampa simétrica"
	var traces := {}
	var min_ys := {}
	for dir: int in [1, -1]:
		var p := Player.new()
		p.input_source = _hold_right() if dir > 0 else _hold_left()
		p.ramp_query = func(pl: Player) -> Array:
			var s := ramp.entry_for(pl)
			return [ramp, s] if s >= 0 else []
		p.set_pixel_position(1000 if dir > 0 else 1200, 550 - p.height_radius - 1)
		p.grounded = true
		p.gsp = dir * 6 * 256
		var entered := ramp.entry_for(p)
		if entered < 0:
			p.free()
			return "dir %d no entró en el extremo" % dir
		p.ramp = ramp
		p.ramp_pos = entered
		PlayerRamps.ramp_place(p)
		var list := []
		var my := 1 << 30
		for t in 80:
			p.step()
			if p.ramp != null:
				my = mini(my, p.pixel_y())
				list.append([p.pixel_x(), p.pixel_y(), p.gsp])
			else:
				list.append([p.pixel_x(), p.pixel_y(), p.gsp, p.grounded])
				break
		traces[dir] = list
		min_ys[dir] = my
		p.free()
	var r_trace: Array = traces[1]
	var l_trace: Array = traces[-1]
	var r_end: Array = r_trace[-1]
	var l_end: Array = l_trace[-1]
	if r_end.size() != 4 or l_end.size() != 4 or not r_end[3] or not l_end[3]:
		return "no salió apoyado: R=%s L=%s" % [str(r_end), str(l_end)]
	if min_ys[1] != min_ys[-1] or absi(r_trace.size() - l_trace.size()) > 1:
		return "cima %s, ticks R=%d L=%d" % [str(min_ys), r_trace.size(), l_trace.size()]
	var cx := 1000 + 100
	for i in mini(r_trace.size(), l_trace.size()) - 1:
		var rp: Array = r_trace[i]
		var lp: Array = l_trace[i]
		if absi((rp[0] + lp[0]) - 2 * cx) > 4 or absi(rp[1] - lp[1]) > 1:
			return "desfase en tick %d: R=%s L=%s" % [i, str(rp), str(lp)]
	return true


# 3. Por debajo de 4 px/tick no se entra en ninguno de los dos sentidos, y frenar
# por debajo de 4 px/tick yendo a la izquierda suelta al jugador al foso.
func test_bajo_4_no_entra_en_ningun_sentido() -> Variant:
	var bad: Array = []
	for c: Array in CORKSCREWS:
		for speed: int in [2, 3]:
			var sc_r := _scene(c[0], c[3] - 6, c[2], speed, ReplayInput.new())
			var rr := _ride(sc_r, 60)
			if not rr["ids"].is_empty() or sc_r.player.pixel_y() <= c[2] + 40:
				bad.append("id %d +%d entró: %s y=%d" % [c[1], speed, str(rr["ids"]), sc_r.player.pixel_y()])
			sc_r.free()
			var sc_l := _scene(c[0], c[4] + 6, c[2], -speed, ReplayInput.new())
			var rl := _ride(sc_l, 60)
			if not rl["ids"].is_empty() or sc_l.player.pixel_y() <= c[2] + 40:
				bad.append("id %d -%d entró: %s y=%d" % [c[1], speed, str(rl["ids"]), sc_l.player.pixel_y()])
			sc_l.free()
	# Frenar a mitad yendo de derecha a izquierda cae al foso.
	var brake_in := _hold_left(25).add(InputState.make(false, true), 60)
	var sc_b := _scene(1, 6320, 1457, -6, brake_in)
	var rb := _ride(sc_b, 80)
	sc_b.free()
	var e: Dictionary = rb["exit"]
	if e.is_empty() or e["grounded"] or e["x"] <= 6000 or e["xsp"] <= -4 * 256:
		bad.append("frenado izquierda: exit=%s" % str(e))
	return true if bad.is_empty() else str(bad)


# 4. En el tramo de detrás (Active 53) Sonic y su escudo quedan detrás de Active 53
# y delante de Backdrop 34; fuera de ese tramo quedan delante de Active 53.
func test_capa_detras_de_la_cinta_y_delante_fuera() -> Variant:
	var bad: Array = []
	for c: Array in CORKSCREWS:
		for dir_cfg: Array in [[1, c[3] - 40, 6, _hold_right()], [-1, c[4] + 40, -6, _hold_left()]]:
			var dir: int = dir_cfg[0]
			var sc := _scene(c[0], dir_cfg[1], c[2], dir_cfg[2], dir_cfg[3], true)
			var p: Player = sc.player
			p.shield = PlayerHealth.SHIELD_AQUA
			var animator := p.get_node("Animator") as PlayerAnimator
			var ov: LevelObjectsView = sc.objects_view
			var front_sprite: Sprite2D = ov.sprite_of("inert%d" % int(c[5]))
			var middle_layer := sc.decor.layer_nodes[1] as Node2D
			if front_sprite == null or middle_layer == null:
				bad.append("acto %d id %d: falta sprite Active 53 o capa Middle" % [c[0], c[1]])
				sc.free()
				continue
			var saw_front_on_ramp := 0
			var saw_behind_on_ramp := 0
			var saw_front_after := 0
			var was_on_ramp := false
			for t in 160:
				sc.level.tick()
				animator.tick()
				var shields: Array = ov.player_effects.of_handle(PlayerEffects.HANDLE_SHIELD_AQUATIC)
				var behind := PlayerAnimator.is_behind_corkscrew(p)
				if p.ramp != null:
					was_on_ramp = true
					if behind:
						saw_behind_on_ramp += 1
						if not _draws_behind(animator, front_sprite):
							bad.append("act %d dir %d tick %d: animator no detrás de Active 53" % [c[0], dir, t])
						if _draws_behind(animator, middle_layer):
							bad.append("act %d dir %d tick %d: animator detrás de Middle" % [c[0], dir, t])
						if shields.size() != 1 or not _draws_behind(shields[0].sprite, front_sprite):
							bad.append("act %d dir %d tick %d: escudo no detrás de Active 53" % [c[0], dir, t])
					else:
						saw_front_on_ramp += 1
						if _draws_behind(animator, front_sprite):
							bad.append("act %d dir %d tick %d: animator detrás fuera del tramo" % [c[0], dir, t])
						if shields.size() != 1 or _draws_behind(shields[0].sprite, front_sprite):
							bad.append("act %d dir %d tick %d: escudo detrás fuera del tramo" % [c[0], dir, t])
				else:
					if _draws_behind(animator, front_sprite):
						bad.append("act %d dir %d tick %d: animator detrás sin rampa" % [c[0], dir, t])
					if was_on_ramp:
						saw_front_after += 1
			if saw_front_on_ramp < 5 or saw_behind_on_ramp < 10 or saw_front_after < 3:
				bad.append("act %d dir %d muestras insuficientes: front=%d behind=%d after=%d" % [
					c[0], dir, saw_front_on_ramp, saw_behind_on_ramp, saw_front_after])
			sc.free()
	return true if bad.is_empty() else str(bad)


# 5. Dos jugadores a la vez: el que va detrás de Active 53 queda detrás, mientras
# el otro (en la mitad izquierda o en el suelo) sigue delante, sin afectar la física.
func test_dos_jugadores_capas_independientes_y_sin_efecto_en_fisica() -> Variant:
	var no_decor := _scene(1, 5800, 1457, 6, _hold_right(), false)
	var trace_a := []
	for t in 120:
		no_decor.level.tick()
		trace_a.append([no_decor.player.x_sub, no_decor.player.y_sub, no_decor.player.gsp])
	no_decor.free()

	var sc := _scene(1, 5800, 1457, 6, _hold_right(), true)
	var p1: Player = sc.player
	var p2: Player = sc.level.add_player(ReplayInput.new(), 5790, 1457)
	_put(p2, 5790, 1457, 0)
	var a1 := p1.get_node("Animator") as PlayerAnimator
	var a2 := p2.get_node("Animator") as PlayerAnimator
	var ov: LevelObjectsView = sc.objects_view
	var front: Sprite2D = ov.sprite_of("inert393")
	var diverged := -1
	var both_ok := 0
	for t in 120:
		sc.level.tick()
		a1.tick()
		a2.tick()
		if diverged < 0 and [p1.x_sub, p1.y_sub, p1.gsp] != trace_a[t]:
			diverged = t
		if PlayerAnimator.is_behind_corkscrew(p1) and not PlayerAnimator.is_behind_corkscrew(p2):
			if _draws_behind(a1, front) and not _draws_behind(a2, front):
				both_ok += 1
	sc.free()
	if diverged >= 0:
		return "la vista cambió la física en el tick %d" % diverged
	return true if both_ok >= 10 else "ticks con capas independientes=%d" % both_ok


# 6. A45b: entrando a 6 y a 10 px/tick sin entrada, el avance en X por tick es
# constante (exactamente gsp subpíxeles) de punta a punta en ambos sentidos,
# Sonic sale con la velocidad con que entró y en la cima alcanza la altura máxima.
func test_sacacorchos_velocidad_constante_sin_entrada() -> Variant:
	var bad: Array = []
	for c: Array in CORKSCREWS:
		for speed: int in [6, 10]:
			for dir: int in [1, -1]:
				var start_x: int = c[3] - 4 if dir > 0 else c[4] + 4
				var sc := _scene(c[0], start_x, c[2], dir * speed, ReplayInput.new())
				var p: Player = sc.player
				var entered := false
				var exited := false
				var entry_gsp := 0
				var prev_x := 0
				var on_ticks := 0
				var min_y := 1 << 30
				var bad_dx := 0
				var bad_gsp := 0
				for t in 150:
					sc.level.tick()
					if not entered:
						if p.ramp != null and p.ramp.id == c[1]:
							entered = true
							entry_gsp = p.gsp
							prev_x = p.x_sub
							on_ticks = 1
							min_y = mini(min_y, p.pixel_y())
					elif p.ramp != null:
						on_ticks += 1
						if p.x_sub - prev_x != entry_gsp:
							bad_dx += 1
						if p.gsp != entry_gsp:
							bad_gsp += 1
						prev_x = p.x_sub
						min_y = mini(min_y, p.pixel_y())
					else:
						exited = true
						if p.x_sub - prev_x != entry_gsp:
							bad_dx += 1
						if p.gsp != entry_gsp or p.xsp != entry_gsp or p.ysp != 0 or not p.grounded:
							bad_gsp += 1
						break
				var tag := "acto %d id %d v=%d" % [c[0], c[1], dir * speed]
				if not entered or not exited or on_ticks < 20:
					bad.append("%s: entered=%s exited=%s ticks=%d" % [tag, entered, exited, on_ticks])
				else:
					if bad_dx != 0 or bad_gsp != 0:
						bad.append("%s: bad_dx=%d bad_gsp=%d entry=%d exit_gsp=%d" % [
							tag, bad_dx, bad_gsp, entry_gsp, p.gsp])
					if min_y != c[2] - 80:
						bad.append("%s: cima=%d esperada=%d" % [tag, min_y, c[2] - 80])
				sc.free()
	return true if bad.is_empty() else str(bad)


# 7. A45b: con entrada a favor acelera como en suelo plano sin recortar sobre el
# tope; una speed_ramp sigue frenando en la subida como antes.
func test_sacacorchos_aceleracion_y_speed_ramp_frena() -> Variant:
	var bad: Array = []
	# A 10 px/tick manteniendo la derecha, no recorta al tope (6 px/tick).
	var sc_fast := _scene(1, 5836, 1457, 10, _hold_right())
	var r_fast := _ride(sc_fast, 120)
	var e_fast: Dictionary = r_fast["exit"]
	sc_fast.free()
	if e_fast.is_empty() or not e_fast["grounded"] or e_fast["xsp"] != 10 * 256:
		bad.append("10 con derecha: %s" % str(e_fast))
	# speed_ramp (Active 23, id 211) sigue frenando en la subida por longitud de arco.
	var sc_ramp := _scene(1, 2740, 2300, 12, _hold_right())
	var p: Player = sc_ramp.player
	var entry_gsp := 0
	var exit_gsp := 0
	var entered := false
	for t in 200:
		sc_ramp.level.tick()
		if p.ramp != null and p.ramp.id == 211:
			if not entered:
				entered = true
				entry_gsp = p.gsp
		elif entered:
			exit_gsp = p.gsp
			break
	sc_ramp.free()
	if not entered or exit_gsp >= entry_gsp - 2 * 256:
		bad.append("speed_ramp no frenó: entry=%d exit=%d" % [entry_gsp, exit_gsp])
	return true if bad.is_empty() else str(bad)
