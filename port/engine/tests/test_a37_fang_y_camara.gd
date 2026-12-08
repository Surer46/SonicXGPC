extends RefCounted
## A37: reproducción de los fallos del inicio de Fang y bloqueos de cámara en
## Final Fall Acto 1 (docs/DECISIONES.md, A37).

const ACT1 := preload("res://levels/final_fall_1.tscn")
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
				"fang_fight": lv.fang != null and lv.fang.fight_on,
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
		"fang_entry": lv.fang != null and lv.fang.entry_started,
		"fang_fight": lv.fang != null and lv.fang.fight_on,
	}
	sc.free()
	return out


## 1a) Reproducción: con Fang presente y la columna infinita actual, Sonic entra
## en el sacacorchos id 170 (x ≈ 5840, y ≈ 1457) y pierde el control en la cima.
func test_a_reproduce_sacacorchos_con_fang_pierde_control() -> Variant:
	var sc: Node2D = ACT1.instantiate()
	var inp := ReplayInput.new().add(InputState.make(false, true), 300)
	sc.setup(SCREEN, false, inp)
	var p: Player = sc.player
	var lv: Level = sc.level
	var cam: PixelCamera = lv.camera
	p.set_pixel_position(5750, 1457)
	p.grounded = true
	p.gsp = 6 * 256
	cam.reset_to_target()
	var lost_on_ramp := false
	for _t in 200:
		lv.tick()
		if p.ramp != null and p.control_locked:
			lost_on_ramp = true
	var got := [lost_on_ramp, lv.fang.entry_started, lv.fang.fight_on, cam.min_x == cam.max_x]
	sc.free()
	if got != [true, true, true, true]:
		return "no reprodujo el fallo en sacacorchos: %s" % str(got)
	return true


## 1b) Reproducción: recorriendo el Acto 1 hasta la meta, la cámara queda
## bloqueada por Fang en x ≈ 6228, y ≈ 1553 y nunca se libera ni llega a ActEnd.
func test_b_reproduce_recorrido_acto1_bloqueo_camara() -> Variant:
	var r := _traverse_act1()
	var locks: Array = r["locks"]
	if locks.size() != 1:
		return "esperaba 1 bloqueo (Fang), hubo %d: %s" % [locks.size(), str(locks)]
	var lk: Dictionary = locks[0]
	if not lk["locked"] or not lk["fang_fight"] or r["reached_goal"]:
		return "bloqueo inesperado: %s, final=%s" % [str(lk), str(r["final_cam"])]
	return true
