extends RefCounted
## A394: Peak Panic Acto 1 — jefe Fang en arena (Active 25, G9-G11 #109-#225).

const C := preload("res://engine/physics_constants.gd")
const FANG_ARENA := preload("res://levels/peak_panic/act_1/boss/fang_arena.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const LAYOUT := "res://assets/peak_panic/layout/act1.json"
const VIEW := Vector2i(427, 240)


static func _open_act1(character := "knuckles") -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if ok:
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss_of(lv: Level) -> FangBoss:
	for b: BossActor in lv.bosses:
		if b.get_script() == FANG_ARENA:
			return b as FangBoss
	return null


static func _start_fight(lv: Level, p: Player, fang: FangBoss) -> String:
	var start: Rect2i = lv.triggers.rect_of(C.FANG_TRIGGER_START)
	p.set_pixel_position(start.position.x + 2, start.end.y - 24)
	p.grounded = true
	p.gsp = 0x200
	for _i in 300:
		lv.tick()
		if fang.fight_on:
			return ""
	return "no entró en fight_on (entry=%s stop=%s x=%d)" % [
		fang.entry_started, fang.stop_reached, p.pixel_x()]


func test_claim_toma_objetos_del_acto_real() -> Variant:
	var rules := PEAK_PANIC.new(1)
	var res := ObjectLoader.load_layout(LAYOUT, C.CHARACTER_KNUCKLES, rules.trigger_types)
	if not res.ok:
		return "falló ObjectLoader en act1.json"
	var before := res.inert.size()
	var claimed := FANG_ARENA.claim(res.inert, res.inert_params, C.CHARACTER_KNUCKLES)
	var taken := before - res.inert.size()
	if claimed.size() != 1:
		return "claim devolvió %d jefes (se espera 1)" % claimed.size()
	if taken != 4:
		return "claim quitó %d entradas de inert (se esperan 4)" % taken
	var f: FangBoss = claimed[0]
	if f.id != 69 or f.object_name != "Active 25" or f.hits_left != C.FANG_ARENA_HITS:
		return "datos de Fang: id=%d name=%s hits=%d" % [f.id, f.object_name, f.hits_left]
	if f.spawn_x != 1334 or f.spawn_y != 270:
		return "spawn=(%d,%d)" % [f.spawn_x, f.spawn_y]
	var scene := _open_act1()
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var in_scene := _boss_of(lv)
	var has_triggers := lv.triggers.rect_of(C.FANG_TRIGGER_START).has_area() \
		and lv.triggers.rect_of(C.FANG_TRIGGER_STOP).has_area() \
		and lv.triggers.rect_of(C.FANG_TRIGGER_FLOOR).has_area()
	_close(scene)
	if in_scene == null or not has_triggers:
		return "jefe=%s triggers=%s" % [in_scene != null, has_triggers]
	return true


func test_arena_vuelo_y_orientacion_tick_a_tick() -> Variant:
	var scene := _open_act1()
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var f: FangBoss = _boss_of(lv)
	var err := _start_fight(lv, p, f)
	if err != "":
		_close(scene)
		return err
	if not f.confines_players():
		_close(scene)
		return "la cámara no queda bloqueada en fight_on"
	var stop_x: int = lv.triggers.rect_of(C.FANG_TRIGGER_STOP).position.x
	var base_y: int = f.get("base_y")
	# Fuerza espera larga para medir 200 ticks seguidos de órbita sin pausa de bomba.
	f.set("bomb_delay", 999)
	f.set("bomb_timer", 0)
	f.set("pause_ticks", 0)
	var saw_left := false
	var saw_right := false
	for _i in 210:
		var prev_a: int = f.get("orbit_angle")
		var prev_c: int = f.get("bob_angle")
		lv.tick()
		var want_x := stop_x + int(cos(deg_to_rad(float(prev_a))) * C.FANG_ARENA_ORBIT_RADIUS)
		var next_c := (prev_c + C.FANG_ARENA_BOB_STEP) % C.FANG_ARENA_ANGLE_MOD
		var want_y := base_y + int(sin(deg_to_rad(float(next_c))) * C.FANG_ARENA_BOB_AMP)
		var cur_a: int = f.get("orbit_angle")
		if f.x != want_x or f.y != want_y or cur_a != (prev_a + 1) % 360:
			var msg := "vuelo tick: pos=(%d,%d) esp=(%d,%d) a=%d->%d" % [
				f.x, f.y, want_x, want_y, prev_a, cur_a]
			_close(scene)
			return msg
		if cur_a > 0 and cur_a < 180:
			if not f.facing_left:
				_close(scene)
				return "en a=%d debe mirar a la izquierda" % cur_a
			saw_left = true
		elif cur_a > 180:
			if f.facing_left:
				_close(scene)
				return "en a=%d debe mirar a la derecha" % cur_a
			saw_right = true
	_close(scene)
	if not saw_left or not saw_right:
		return "no recorrió ambos sentidos (left=%s right=%s)" % [saw_left, saw_right]
	return true


func test_bomba_caida_patada_explosion_y_estela() -> Variant:
	var scene := _open_act1()
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var f: FangBoss = _boss_of(lv)
	var sounds: Array = []
	var effects: Array = []
	f.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	f.effect_requested.connect(func(n: String, pos: Vector2i) -> void: effects.append([n, pos]))
	var err := _start_fight(lv, p, f)
	if err != "":
		_close(scene)
		return err
	# Soltar bomba al siguiente tick y comprobar pausa de 40 ticks.
	f.set("bomb_delay", 10)
	f.set("bomb_timer", 10)
	var a_before: int = f.get("orbit_angle")
	lv.tick()
	var bombs: Array = f.get("bombs")
	if bombs.size() != 1:
		_close(scene)
		return "no soltó bomba (count=%d)" % bombs.size()
	var pause_after: int = f.get("pause_ticks")
	if pause_after != C.FANG_ARENA_BOMB_PAUSE - 1 or int(f.get("orbit_angle")) != a_before:
		var msg := "pausa tras bomba: pause=%d a=%d (antes %d)" % [pause_after, int(f.get("orbit_angle")), a_before]
		_close(scene)
		return msg
	# Verificar caída con gravedad +0.1/tick hasta Impact1.
	var saw_gravity := false
	var landed := false
	for _i in 120:
		var b: Dictionary = (f.get("bombs") as Array)[0]
		var vy0: int = b["vy_10"]
		lv.tick()
		var cur_bombs: Array = f.get("bombs")
		if cur_bombs.is_empty():
			break
		var b1: Dictionary = cur_bombs[0]
		if not b1["grounded"] and int(b1["vy_10"]) == vy0 + C.FANG_ARENA_BOMB_GRAVITY_10:
			saw_gravity = true
		if b1["grounded"]:
			landed = true
			break
	if not saw_gravity or not landed or not (C.FANG_ARENA_SOUND_IMPACT in sounds):
		var msg := "caída bomba: grav=%s landed=%s sounds=%s" % [saw_gravity, landed, str(sounds)]
		_close(scene)
		return msg
	# Golpear bomba rodando hacia la derecha: jugador * -0.8, bomba +4, frena 0.1/tick.
	var b_ground: Dictionary = (f.get("bombs") as Array)[0]
	p.set_pixel_position(int(b_ground["x"]) - 18, int(b_ground["y"]))
	p.grounded = true
	p.rolling = true
	p.gsp = 0x500
	lv.tick()
	var kicked_vx: int = (f.get("bombs") as Array)[0]["vx_10"]
	# En el tick de la patada #180 pone +40 y #183 frena a +39.
	if kicked_vx != C.FANG_ARENA_BOMB_ROLL_SPEED_10 - C.FANG_ARENA_BOMB_FRICTION_10:
		_close(scene)
		return "velocidad bomba tras patada=%d (esp 39)" % kicked_vx
	if p.gsp >= 0:
		_close(scene)
		return "jugador no rebotó hacia atrás al patear bomba (gsp=%d)" % p.gsp
	# Esperar hasta la detonación (fuse == 120).
	effects.clear()
	sounds.clear()
	p.set_pixel_position(int(b_ground["x"]) - 150, int(b_ground["y"]))
	p.rolling = false
	p.gsp = 0
	for _i in 130:
		lv.tick()
		if (f.get("bombs") as Array).is_empty():
			break
	var blasts: Array = f.get("blasts")
	var waves: Array = f.get("waves")
	var exp_count := 0
	for e: Array in effects:
		if e[0] == "Effects_Explosion01":
			exp_count += 1
	if exp_count != 4 or blasts.size() != 1 or waves.size() != 2 \
			or not (C.FANG_ARENA_SOUND_BOMB in sounds) or f.shake_ticks < C.FANG_ARENA_BOMB_SHAKE - 1:
		var msg := "detonación: exp=%d blasts=%d waves=%d shake=%d sounds=%s" % [
			exp_count, blasts.size(), waves.size(), f.shake_ticks, str(sounds)]
		_close(scene)
		return msg
	# La explosión fangbomb daña al jugador y dura 10 ticks.
	var bl: Dictionary = blasts[0]
	p.rings = 10
	p.invulnerable_time = 0
	p.hurt = false
	p.set_pixel_position(int(bl["x"]), int(bl["y"]))
	lv.tick()
	var blast_hurt := p.hurt
	p.set_pixel_position(int(bl["x"]) - 180, int(bl["y"]))
	for _i in 12:
		lv.tick()
	var blasts_after := (f.get("blasts") as Array).size()
	# Comprobar estela: daña con alfa < 64 y no daña con alfa >= 64.
	var trails: Array = f.get("trails")
	if trails.is_empty():
		_close(scene)
		return "las olas no crearon estela"
	var t_hot: Dictionary = trails[trails.size() - 1]
	t_hot["alpha"] = 20
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 10
	p.set_pixel_position(int(t_hot["x"]), int(t_hot["y"]) - 8)
	lv.tick()
	var trail_hurt_low := p.hurt
	# Estela casi transparente (>= 64) no daña.
	(f.get("waves") as Array).clear()
	(f.get("trails") as Array).clear()
	var t_cold := {"x": 1100, "y": 300, "dir": -1, "alpha": 64}
	(f.get("trails") as Array).append(t_cold)
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 10
	p.set_pixel_position(1100, 292)
	lv.tick()
	var trail_hurt_high := p.hurt
	_close(scene)
	if not blast_hurt or blasts_after != 0 or not trail_hurt_low or trail_hurt_high:
		return "daño explosión/estela: blast=%s after=%d low=%s high=%s" % [
			blast_hurt, blasts_after, trail_hurt_low, trail_hurt_high]
	return true


func test_contacto_golpes_invulnerabilidad_y_llama() -> Variant:
	var scene := _open_act1()
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var f: FangBoss = _boss_of(lv)
	var sounds: Array = []
	f.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var err := _start_fight(lv, p, f)
	if err != "":
		_close(scene)
		return err
	# Golpe atacando: vy = min(-5, -vy), invuln = 40, anim = 1, sonido 2c.
	p.set_pixel_position(f.x, f.y - 20)
	p.grounded = false
	p.rolling = true
	p.ysp = 0x200
	p.xsp = 0
	lv.tick()
	if f.hits_left != C.FANG_ARENA_HITS - 1 or f.invuln != C.FANG_HIT_INVULN - 1 \
			or f.anim != C.FANG_ARENA_ANIM_HURT or p.ysp != C.FANG_BOUNCE \
			or not (C.FANG_SOUND_HIT in sounds):
		var msg := "golpe normal: hits=%d inv=%d anim=%d ysp=%d sounds=%s" % [
			f.hits_left, f.invuln, f.anim, p.ysp, str(sounds)]
		_close(scene)
		return msg
	# Tras 40 ticks vuelve a anim 0.
	p.set_pixel_position(f.x - 160, f.y)
	for _i in C.FANG_HIT_INVULN:
		lv.tick()
	if f.invuln != 0 or f.anim != C.FANG_ARENA_ANIM_NORMAL:
		var msg := "tras invuln: inv=%d anim=%d" % [f.invuln, f.anim]
		_close(scene)
		return msg
	# Golpe siendo invencible: vy = min(-6, -vy).
	p.invincible = true
	p.rolling = false
	p.grounded = false
	p.ysp = 0x100
	p.set_pixel_position(f.x, f.y)
	lv.tick()
	if f.hits_left != C.FANG_ARENA_HITS - 2 or p.ysp != C.FANG_BOUNCE_INVINCIBLE:
		var msg := "golpe invencible: hits=%d ysp=%d" % [f.hits_left, p.ysp]
		_close(scene)
		return msg
	# Llama inferior (rightattack 2) daña al jugador no invencible.
	p.invincible = false
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 10
	p.set_pixel_position(f.x, f.y + C.FANG_ARENA_FLAME_DY)
	lv.tick()
	var flame_hurt := p.hurt
	# Bomba explotando sobre Fang también le resta un golpe (#188).
	f.invuln = 0
	var hits_before_blast := f.hits_left
	(f.get("blasts") as Array).append({"x": f.x, "y": f.y, "age": 0})
	p.set_pixel_position(f.x - 160, f.y)
	lv.tick()
	var hits_after_blast := f.hits_left
	_close(scene)
	if not flame_hurt or hits_after_blast != hits_before_blast - 1:
		return "llama=%s blast_hits=%d->%d" % [flame_hurt, hits_before_blast, hits_after_blast]
	return true


func test_derrota_huida_y_reinicio_al_reaparecer() -> Variant:
	var scene := _open_act1()
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var f: FangBoss = _boss_of(lv)
	var err := _start_fight(lv, p, f)
	if err != "":
		_close(scene)
		return err
	# Reinicio al reaparecer a mitad de pelea.
	f.hits_left = 3
	f.set("bombs", [{"x": f.x, "y": f.y, "x_10": f.x * 10, "y_10": f.y * 10,
		"vx_10": 0, "vy_10": 0, "grounded": false, "fuse": 0, "age": 0}])
	lv._respawn(p)
	if f.hits_left != C.FANG_ARENA_HITS or f.entry_started or f.fight_on \
			or not (f.get("bombs") as Array).is_empty() or f.confines_players():
		var msg := "respawn no reinició: hits=%d entry=%s fight=%s bombs=%d lock=%s" % [
			f.hits_left, f.entry_started, f.fight_on, (f.get("bombs") as Array).size(),
			f.confines_players()]
		_close(scene)
		return msg
	# Volver a entrar y derrotarlo.
	err = _start_fight(lv, p, f)
	if err != "":
		_close(scene)
		return err
	var sounds: Array = []
	var effects: Array = []
	f.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	f.effect_requested.connect(func(n: String, _pos: Vector2i) -> void: effects.append(n))
	f.hits_left = 0
	var flash_at_80 := false
	var boom_at_80 := false
	var escape_at_120 := false
	for tick_i in range(1, 121):
		lv.tick()
		if tick_i == 80:
			flash_at_80 = f.flash_on
			boom_at_80 = C.FANG_SOUND_BOOM in sounds
		elif tick_i == 120:
			escape_at_120 = not f.flash_on and not f.visible and f.escape_active
	# Huida acelera 0.2 hasta 3 px/tick y termina la arena al salir de la vista.
	var x0 := f.escape_x
	for _i in 20:
		lv.tick()
	var x1 := f.escape_x
	for _i in 300:
		lv.tick()
		if f.consumed and not f.returning:
			break
	var finished := f.consumed and not f.fight_on and not f.escape_active
	_close(scene)
	if not flash_at_80 or not boom_at_80 or not escape_at_120 or x1 <= x0 or not finished:
		return "derrota: flash80=%s boom80=%s esc120=%s x=%d->%d fin=%s" % [
			flash_at_80, boom_at_80, escape_at_120, x0, x1, finished]
	if not ("crabexplode1" in effects) or not ("Effects_Explosion01" in effects):
		return "faltaron explosiones de derrota: %s" % str(effects)
	return true


## A405: la estela pierde opacidad con su alfa (#172).
func test_la_estela_se_desvanece() -> Variant:
	var fang := FANG_ARENA.new()
	fang.trails = [{"x": 0, "y": 0, "dir": 1, "alpha": 0}, {"x": 0, "y": 0, "dir": 1, "alpha": 64}]
	var alphas: Array = fang.effect_mirrors().map(func(m: Dictionary) -> float: return m["alpha"])
	return true if alphas == [1.0, 0.5] else str(alphas)
