extends RefCounted
## A410: la vista sigue al jugador por los tres pisos de la arena de Eggman
## (Acto 2) y la embestida de Metal Sonic lo tira de la tabla.

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PENDULUM := preload("res://levels/peak_panic/act_2/boss/eggman_pendulum.gd")
const METAL := preload("res://levels/peak_panic/act_2/boss/metal_sonic.gd")
const WATER := "res://assets/water/water.json"
## Alturas de los tres pisos de puentes, con el jugador encima.
const FLOORS: Array[int] = [4400, 4720, 4980]


func _level() -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position, rules.layout_path())
	level.camera.resize(Vector2i(428, 240))
	return level


func _find(level: Level, script: Script) -> BossActor:
	for b: BossActor in level.bosses:
		if b.get_script() == script:
			return b
	return null


func test_la_vista_sigue_al_jugador_de_piso_en_piso() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var boss := _find(level, PENDULUM)
	if boss == null or not boss.camera_follows_player():
		level.free()
		return "Eggman no pide seguir al jugador"
	level.act_end.boss_min_active = true
	level.act_end.boss_b = C.BOSS_CAM_B_MAX
	var bad: Array = []
	for y: int in FLOORS:
		# La vista viene desde la salida del acto a paso limitado.
		for i in 400 if y == FLOORS[0] else 90:
			p.set_pixel_position(level.act_end.boss_min_x, y)
			p.xsp = 0
			p.ysp = 0
			p.invulnerable_time = 60
			level.tick()
		var top := level.camera.view_y()
		if y < top + 40 or y > top + level.camera.screen_size().y - 20:
			bad.append("jugador en %d, vista desde %d" % [y, top])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_la_embestida_tira_de_la_tabla() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var metal := _find(level, METAL)
	if metal == null:
		level.free()
		return "no sale Metal Sonic"
	p.set_pixel_position(metal.charge_rects[0].get_center().x, metal.charge_rects[0].get_center().y)
	p.board.mount(p)
	p.grounded = false
	p.invulnerable_time = 0
	p.xsp = 0x300
	metal.step(level)
	for i in 40:
		if p.board.fell:
			break
		p.set_pixel_position(p.pixel_x(), level.camera.view_y() + 100)
		metal.step(level)
	var got := [p.board.riding, p.board.fell, p.xsp, p.ysp]
	level.free()
	return true if got == [false, true, C.PP_SNOW_FALL_XSP, C.PP_SNOW_FALL_YSP] else "tras la embestida: %s" % [got]
