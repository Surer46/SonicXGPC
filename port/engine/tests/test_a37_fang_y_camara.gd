extends RefCounted
## A37: corrección del inicio de Fang y bloqueos de cámara en Final Fall Acto 1
## (docs/DECISIONES.md, A37).

const H := preload("res://engine/tests/helpers.gd")
const ACT1 :=preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(427, 240)

## Puntos intermedios de la ruta superior del Acto 1 (x, y) para llevar a Sonic
## desde el inicio hasta la arena final (ActEnd) con entrada programada.
const WAYPOINTS := [
	Vector2i(1400, 1820),
	Vector2i(2400, 1530),
	Vector2i(3400, 1260),
	Vector2i(4900, 1580),
	Vector2i(5750, 1457),
	Vector2i(6400, 1450),
	Vector2i(7400, 1290),
	Vector2i(8400, 1868),
	Vector2i(9400, 970),
	Vector2i(10400, 1324),
	Vector2i(10900, 1292),
]


## Recorre el Acto 1 desde el inicio hasta la meta (arena del jefe, x >= 11345)
## manteniendo derecha y recolocando en el siguiente punto intermedio si Sonic
## se frena o muere. Devuelve el registro de bloqueos de cámara encontrados.
func _traverse_act1() -> Dictionary:
	var sc: Node2D = ACT1.instantiate()
	var inp := ReplayInput.new().add(InputState.make(false, true), 4000)
	sc.setup(SCREEN, false, inp)
	var p: Player = sc.player
	var lv: Level = sc.level
	var cam: PixelCamera = lv.camera
	var locks: Array = []
	var prev_locked := false
	var wp_idx := 0
	var max_x := p.pixel_x()
	var stuck := 0
	var intro_done := false
	var prev_intro := false
	var reached_goal := false
	for t in 3000:
		lv.tick()
		var intro := lv.triggers.is_player_intro_locked(p)
		if prev_intro and not intro:
			intro_done = true
		prev_intro = intro
		var x_locked := cam.min_x == cam.max_x
		var y_locked := cam.min_y == cam.max_y
		var locked := x_locked or y_locked
		if locked != prev_locked:
			locks.append({
				"tick": t,
				"locked": locked,
				"x_locked": x_locked,
				"y_locked": y_locked,
				"px": p.pixel_x(),
				"py": p.pixel_y(),
				"cam_x": cam.cam_x,
				"cam_y": cam.cam_y,
				"fang_fight": H.fang(lv) != null and H.fang(lv).fight_on,
				"act_end_min": lv.act_end.boss_min_active,
			})
			prev_locked = locked
		if lv.act_end.boss_min_active:
			reached_goal = true
			break
		if not intro_done and t < 300:
			continue
		if p.pixel_x() > max_x + 4:
			max_x = p.pixel_x()
			stuck = 0
		else:
			stuck += 1
		if stuck >= 90 or p.dead:
			while wp_idx < WAYPOINTS.size() and WAYPOINTS[wp_idx].x <= max_x + 60:
				wp_idx += 1
			if wp_idx >= WAYPOINTS.size():
				break
			var wp: Vector2i = WAYPOINTS[wp_idx]
			if p.dead:
				PlayerHealth.respawn(p, wp.x, wp.y)
			else:
				p.set_pixel_position(wp.x, wp.y)
			p.grounded = true
			p.gsp = 6 * 256
			p.xsp = 6 * 256
			p.ysp = 0
			max_x = wp.x
			stuck = 0
			wp_idx += 1
	var out := {
		"locks": locks,
		"reached_goal": reached_goal,
		"final_pos": Vector2i(p.pixel_x(), p.pixel_y()),
		"final_cam": Vector2i(cam.cam_x, cam.cam_y),
		"fang_entry": H.fang(lv) != null and H.fang(lv).entry_started,
		"fang_fight": H.fang(lv) != null and H.fang(lv).fight_on,
	}
	sc.free()
	return out


## Con Fang presente, Sonic recorre el sacacorchos id 170 (x ≈ 5840, y ≈ 1457)
## de punta a punta sin perder el control ni disparar la entrada de Fang.
func test_a_sacacorchos_se_completa_con_fang_presente() -> Variant:
	var sc: Node2D = ACT1.instantiate()
	var inp := ReplayInput.new().add(InputState.make(false, true), 300)
	H.allow_fang_in_scene(sc)
	sc.setup(SCREEN, false, inp)
	var p: Player = sc.player
	var lv: Level = sc.level
	var cam: PixelCamera = lv.camera
	if H.fang(lv) == null:
		sc.free()
		return "lv.fang es null en Acto 1"
	p.set_pixel_position(5750, 1457)
	p.grounded = true
	p.gsp = 6 * 256
	cam.reset_to_target()
	var entered_ramp := false
	var exited_ramp := false
	var exit_x := 0
	var exit_y := 0
	var locked_ever := false
	for _t in 200:
		lv.tick()
		if p.control_locked:
			locked_ever = true
		if p.ramp != null and p.ramp.id == 170:
			entered_ramp = true
		elif entered_ramp and not exited_ramp:
			exited_ramp = true
			exit_x = p.pixel_x()
			exit_y = p.pixel_y()
			break
	var got := [entered_ramp, exited_ramp, locked_ever, H.fang(lv).entry_started,
		H.fang(lv).fight_on,cam.min_x == cam.max_x, exit_x >= 6241, exit_y == 1457]
	sc.free()
	if got != [true, true, false, false, false, false, true, true]:
		return "sacacorchos con Fang: %s (exit=%d,%d)" % [str(got), exit_x, exit_y]
	return true


## Recorriendo el Acto 1 hasta la meta con Fang presente, la cámara no queda
## bloqueada en ningún punto del trayecto y llega a la arena final (ActEnd).
func test_b_recorrido_acto1_llega_a_la_meta_sin_bloqueos() -> Variant:
	var r := _traverse_act1()
	var locks: Array = r["locks"]
	if not r["reached_goal"]:
		return "no llegó a la meta: %s" % str(r)
	if r["fang_entry"] or r["fang_fight"]:
		return "Fang se disparó en la ruta superior: %s" % str(r)
	if locks.size() != 1 or not locks[0]["act_end_min"]:
		return "bloqueos de cámara inesperados: %s" % str(locks)
	return true


## Regla de altura de crosses_start: solapar o saltar dentro del margen de la
## arena cuenta; pasar por encima del techo (más allá de FANG_TRIGGER_HEADROOM)
## no dispara la entrada.
func test_c_franja_vertical_de_fangstart() -> Variant:
	var start := Rect2i(6046, 2444, 16, 208)
	var inside := Rect2i(6040, 2500, 28, 28)
	var jump_near := Rect2i(6040, 2444 - 100, 28, 28)
	var above_roof := Rect2i(6040, 2444 - 128 - 28, 28, 28)
	var corkscrew := Rect2i(6040, 1377 - 14, 28, 28)
	var below := Rect2i(6040, 2652, 28, 28)
	var got := [
		FangBoss.crosses_start(inside, start),
		FangBoss.crosses_start(jump_near, start),
		FangBoss.crosses_start(above_roof, start),
		FangBoss.crosses_start(corkscrew, start),
		FangBoss.crosses_start(below, start),
	]
	if got != [true, true, false, false, false]:
		return "crosses_start inesperado: %s" % str(got)
	return true
