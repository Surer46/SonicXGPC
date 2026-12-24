extends RefCounted
## Pruebas del bloque A73:
## - Estela del boost con tres clones a 2, 4 y 6 ticks de retraso, alfas
##   decrecientes, orden de dibujo detrás de Sonic y sin clones apilados al inicio.
## - Estela en suelo, aire y bola; limpieza al acabar el boost o recibir daño sin fugas.
## - Contacto con badniks en boost de pie (Crabmeat, ShooterBot, Motobug en marcha
##   y parado) vs sin boost.
## - Pinchos, bala de badnik y flecha de Asteron siguen dañando en boost y terminan
##   el boost; el cuerpo del Asteron no daña ni se destruye.
## - Fang y Eggman responden igual con boost que sin él.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const PE := preload("res://engine/presentation/player/player_effects.gd")


class ScriptedInput:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var s := state
		state = InputState.make(s.left, s.right, s.up, s.down, false, s.jump_held)
		return s


static func _fx_scene() -> Array:
	var level: Level = LEVEL_SCENE.instantiate()
	level.collision_map = H.flat_floor_map()
	level.loaded = true
	var inp := ScriptedInput.new()
	var p: Player = H.PLAYER_SCENE.instantiate()
	p.collision_map = level.collision_map
	p.input_source = inp
	p.driven_by_level = true
	p.set_pixel_position(64, 140)
	level.add_child(p)
	level.players.append(p)
	var animator := p.get_node("Animator") as PlayerAnimator
	var fx_node: PE = PE.new()
	level.add_child(fx_node)
	fx_node.setup(level)
	return [level, p, inp, animator, fx_node]


static func _flat_level(badniks: Array = [], spikes: Array = []) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, null, 9)
	lv.set_objects([], [], [], spikes, [], badniks)
	return lv


static func _standing(lv: Level, x: int, boost: bool, y := 780) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = true
	p.ground_angle = 0
	p.rolling = false
	p.spindash = false
	p.invincible = false
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 10
	p.ysp = 0
	if boost:
		p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS + 1
		p.character.chaos_dash.fired = true
		p.gsp = C.CHAOS_DASH_SPEED
		p.xsp = C.CHAOS_DASH_SPEED
	else:
		p.character.chaos_dash.counter = 0
		p.character.chaos_dash.fired = false
		p.gsp = 0
		p.xsp = 0
	return p


# --- a) Tres clones: retrasos 2, 4, 6; alfas decrecientes; orden; sin apilar --

func test_a_tres_clones_retrasos_alfas_orden_y_sin_apilar() -> Variant:
	var s := _fx_scene()
	var level: Level = s[0]
	var p: Player = s[1]
	var inp: ScriptedInput = s[2]
	var animator: PlayerAnimator = s[3]
	var fx_node: PE = s[4]
	var view := Rect2i(0, 0, 2048, 256)

	# Activa boost desde el primer tick sin historial previo.
	p.gsp = C.CHAOS_DASH_SPEED
	p.xsp = C.CHAOS_DASH_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS + 1
	p.character.chaos_dash.fired = true
	inp.state = InputState.make(false, true)

	var pos_hist: Array[Vector2] = []
	var expected_counts := [0, 0, 1, 1, 2, 2, 3]
	for t in range(expected_counts.size()):
		p.step()
		animator.tick()
		pos_hist.append(Vector2(p.pixel_x(), p.pixel_y()) + animator.sprite.position)
		fx_node.tick(view, false)
		var clones := fx_node.boost_trail_of(p)
		if clones.size() != expected_counts[t]:
			var msg := "tick %d: clones=%d != %d" % [t + 1, clones.size(), expected_counts[t]]
			level.free()
			return msg
		# Nunca dos clones en la misma posición (sin apilamiento).
		for i in range(clones.size()):
			for j in range(i + 1, clones.size()):
				if clones[i].sprite.position == clones[j].sprite.position:
					var msg := "tick %d: clones %d y %d apilados en %s" % [
						t + 1, i, j, str(clones[i].sprite.position)
					]
					level.free()
					return msg

	# En el tick 7 hay 3 clones exactos a 2, 4 y 6 ticks.
	var clones := fx_node.boost_trail_of(p)
	var expected_delays := [2, 4, 6]
	for i in range(3):
		var c: PE.Fx = clones[i]
		var want_pos := pos_hist[pos_hist.size() - 1 - expected_delays[i]]
		if c.sprite.position != want_pos:
			var msg := "clon %d pos=%s != esperada %s (delay %d)" % [
				i, str(c.sprite.position), str(want_pos), expected_delays[i]
			]
			level.free()
			return msg
		if c.sprite.z_index != PE.Z_BACK:
			var msg := "clon %d z_index=%d != Z_BACK (%d)" % [i, c.sprite.z_index, PE.Z_BACK]
			level.free()
			return msg
		var mod := c.sprite.modulate
		if not is_equal_approx(mod.r, PE.BOOST_TRAIL_COLOR.r) \
				or not is_equal_approx(mod.g, PE.BOOST_TRAIL_COLOR.g) \
				or not is_equal_approx(mod.b, PE.BOOST_TRAIL_COLOR.b):
			var msg := "clon %d rgb=%s != cian %s" % [i, str(mod), str(PE.BOOST_TRAIL_COLOR)]
			level.free()
			return msg

	# Alfas estrictamente decrecientes (más cercano más opaco).
	var c0: PE.Fx = clones[0]
	var c1: PE.Fx = clones[1]
	var c2: PE.Fx = clones[2]
	var a0: float = c0.sprite.modulate.a
	var a1: float = c1.sprite.modulate.a
	var a2: float = c2.sprite.modulate.a
	if not (a0 > a1 and a1 > a2 and a2 > 0.0):
		var msg := "alfas no decrecen: [%.3f, %.3f, %.3f]" % [a0, a1, a2]
		level.free()
		return msg

	# Orden de dibujo: mismo z_index (Z_BACK), más cercano con índice mayor en el árbol.
	var i0: int = c0.sprite.get_index()
	var i1: int = c1.sprite.get_index()
	var i2: int = c2.sprite.get_index()
	if not (i2 < i1 and i1 < i0):
		var msg := "orden de dibujo incorrecto (lejano->cercano): indices [%d, %d, %d]" % [i2, i1, i0]
		level.free()
		return msg

	level.free()
	return true


# --- b) Suelo, aire, bola; fin del boost y daño sin fugas de nodos ------------

func test_b_suelo_aire_bola_fin_dano_y_sin_fugas() -> Variant:
	var s := _fx_scene()
	var level: Level = s[0]
	var p: Player = s[1]
	var inp: ScriptedInput = s[2]
	var animator: PlayerAnimator = s[3]
	var fx_node: PE = s[4]
	var view := Rect2i(0, 0, 2048, 256)
	var base_children := fx_node.get_child_count()

	p.rings = 5
	p.gsp = C.CHAOS_DASH_SPEED
	p.xsp = C.CHAOS_DASH_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS + 1
	p.character.chaos_dash.fired = true
	inp.state = InputState.make(false, true)
	for _i in range(8):
		p.step()
		animator.tick()
		fx_node.tick(view, false)

	var ground_clones := fx_node.boost_trail_of(p)
	if ground_clones.size() != 3 or not p.grounded:
		var msg := "suelo: clones=%d grounded=%s" % [ground_clones.size(), str(p.grounded)]
		level.free()
		return msg

	# Bola (rodando): tras 6 ticks los 3 clones muestran ANIM_ROLL.
	inp.state = InputState.make(false, false, false, true)
	p.step()
	animator.tick()
	fx_node.tick(view, false)
	inp.state = InputState.make(false, true)
	for _i in range(6):
		p.step()
		animator.tick()
		fx_node.tick(view, false)
	var roll_clones := fx_node.boost_trail_of(p)
	if roll_clones.size() != 3 \
			or roll_clones[0].anim != PlayerAnimator.ANIM_ROLL \
			or roll_clones[1].anim != PlayerAnimator.ANIM_ROLL \
			or roll_clones[2].anim != PlayerAnimator.ANIM_ROLL:
		var msg := "bola: clones=%d anims=%s" % [
			roll_clones.size(),
			str(roll_clones.map(func(fx: PE.Fx) -> int: return fx.anim))
		]
		level.free()
		return msg

	# Aire (salto): los 3 clones siguen detrás de Sonic.
	inp.state = InputState.make(false, true, false, false, true, true)
	p.step()
	animator.tick()
	fx_node.tick(view, false)
	for _i in range(6):
		p.step()
		animator.tick()
		fx_node.tick(view, false)
	var air_clones := fx_node.boost_trail_of(p)
	if p.grounded or air_clones.size() != 3 \
			or not (air_clones[2].sprite.position.x < air_clones[1].sprite.position.x
				and air_clones[1].sprite.position.x < air_clones[0].sprite.position.x
				and air_clones[0].sprite.position.x < float(p.pixel_x())):
		var msg := "aire: gnd=%s clones=%d xs=%s px=%d" % [
			str(p.grounded), air_clones.size(),
			str(air_clones.map(func(fx: PE.Fx) -> float: return fx.sprite.position.x)),
			p.pixel_x()
		]
		level.free()
		return msg

	# Daño durante el boost: is_boosting() pasa a false y desaparecen los 3 clones.
	PlayerHealth.touch_chk_hurt(p, p.pixel_x() + 16, level)
	fx_node.tick(view, false)
	if p.is_boosting() or not fx_node.boost_trail_of(p).is_empty():
		var msg := "tras daño: boosting=%s clones=%d" % [
			str(p.is_boosting()), fx_node.boost_trail_of(p).size()
		]
		level.free()
		return msg

	# Volver a activar boost y terminarlo por velocidad: desaparecen los 3 clones.
	p.hurt = false
	p.invulnerable_time = 0
	p.grounded = true
	p.rolling = false
	p.gsp = C.CHAOS_DASH_SPEED
	p.xsp = C.CHAOS_DASH_SPEED
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS + 1
	p.character.chaos_dash.fired = true
	inp.state = InputState.make(false, true)
	for _i in range(7):
		p.step()
		animator.tick()
		fx_node.tick(view, false)
	if fx_node.boost_trail_of(p).size() != 3:
		var msg := "segundo boost no restauró 3 clones: %d" % fx_node.boost_trail_of(p).size()
		level.free()
		return msg
	p.xsp = 0
	p.gsp = 0
	p.step()
	animator.tick()
	fx_node.tick(view, false)
	if p.is_boosting() or not fx_node.boost_trail_of(p).is_empty():
		var msg := "al acabar boost quedaron clones: boosting=%s clones=%d" % [
			str(p.is_boosting()), fx_node.boost_trail_of(p).size()
		]
		level.free()
		return msg

	# Esperar a que expiren las estrellitas starl 4: sin fugas de nodos.
	for _i in range(40):
		fx_node.tick(view, false)
	var after_children := fx_node.get_child_count()
	level.free()
	if after_children != base_children:
		return "fuga de nodos en PlayerEffects: %d != %d" % [after_children, base_children]
	return true


# --- c) Contacto con badniks de pie con boost vs sin boost --------------------

func test_c_contacto_badniks_con_y_sin_boost() -> Variant:
	var cases := [
		["crabmeat", false],
		["shooter", false],
		["motobug_moving", false],
		["motobug_stopped", true],
	]
	for spec: Array in cases:
		var label: String = spec[0]
		var stop_moto: bool = spec[1]
		for with_boost: bool in [true, false]:
			var b: Badnik = null
			match label:
				"crabmeat":
					b = Crabmeat.create(1, "Badnik_Crabmeat", 400, 780)
				"shooter":
					b = ShooterBot.create(1, "ShooterBot", 400, 780)
				_:
					var m := Motobug.create(1, "HazardEnemy_Test 2", 400, 787)
					if stop_moto:
						m.near_count = C.MOTOBUG_STOP_COUNT
					b = m
			var lv := _flat_level([b])
			var p := _standing(lv, 400, with_boost)
			var killed := b.touch(p, lv)
			var pts_after := p.score
			if b.uses_chain_score():
				for _i in range(C.BADNIK_SCORE_DELAY):
					lv.tick()
				pts_after = p.score
			var got := [killed, b.dead, p.hurt, pts_after]
			lv.free()
			if with_boost:
				if got != [true, true, false, 100]:
					return "%s con boost fallo: %s" % [label, str(got)]
			else:
				if got != [false, false, true, 0]:
					return "%s sin boost fallo: %s" % [label, str(got)]
	return true


# --- d) Pinchos, balas y flechas dañan; cuerpo del Asteron no ----------------

func test_d_pinchos_balas_flechas_danan_y_cuerpo_asteron_no() -> Variant:
	# 1. Pinchos dañan en boost y terminan el boost.
	var sp := Spikes.create(1, "Hazard_Spikes_Up", 400, 784, "up")
	var lv_sp := _flat_level([], [sp])
	var p_sp := _standing(lv_sp, 400, true, 750)
	p_sp.grounded = false
	p_sp.ysp = 0x200
	var sp_hurt := false
	for _i in range(20):
		lv_sp.tick()
		if p_sp.hurt:
			sp_hurt = true
			break
	var sp_boosting := p_sp.is_boosting()
	lv_sp.free()
	if not sp_hurt or sp_boosting:
		return "pinchos con boost: hurt=%s boosting=%s" % [str(sp_hurt), str(sp_boosting)]

	# 2. Bala de ShooterBot (destroy_on_invincible = true) daña en boost.
	var lv_bl := _flat_level()
	var p_bl := _standing(lv_bl, 400, true)
	var bullet := BadnikProjectile.create("shooter_bullet", 400, 780, 0, 0, 0, 4, 4)
	bullet.destroy_on_invincible = true
	bullet.touch(p_bl, lv_bl)
	var bl_res := [p_bl.hurt, p_bl.is_boosting()]
	lv_bl.free()
	if bl_res != [true, false]:
		return "bala de badnik con boost: %s" % str(bl_res)

	# 3. Flecha de Asteron daña en boost.
	var lv_ar := _flat_level()
	var p_ar := _standing(lv_ar, 400, true)
	var arrow := BadnikProjectile.create("asteron_arrow", 400, 780, 0, 0, 0, 4, 4)
	arrow.touch(p_ar, lv_ar)
	var ar_res := [p_ar.hurt, p_ar.is_boosting()]
	lv_ar.free()
	if ar_res != [true, false]:
		return "flecha de Asteron con boost: %s" % str(ar_res)

	# 4. Cuerpo del Asteron no daña en boost ni se destruye; sin boost sí daña.
	var a_boost := Asteron.create(1, "Asteron 2", 400, 780)
	var lv_ab := _flat_level([a_boost])
	var p_ab := _standing(lv_ab, 400, true)
	var ab_killed := a_boost.touch(p_ab, lv_ab)
	var ab_res := [ab_killed, a_boost.dead, p_ab.hurt, p_ab.is_boosting()]
	lv_ab.free()
	if ab_res != [false, false, false, true]:
		return "cuerpo de Asteron con boost: %s" % str(ab_res)

	var a_norm := Asteron.create(1, "Asteron 2", 400, 780)
	var lv_an := _flat_level([a_norm])
	var p_an := _standing(lv_an, 400, false)
	var an_killed := a_norm.touch(p_an, lv_an)
	var an_res := [an_killed, a_norm.dead, p_an.hurt]
	lv_an.free()
	if an_res != [false, false, true]:
		return "cuerpo de Asteron sin boost: %s" % str(an_res)

	return true


# --- e) Fang y Eggman responden igual con boost que sin él --------------------

static func _fang_touch(with_boost: bool) -> Array:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	var tr := [
		LevelTriggers.Trigger.create(1, "fangstart", "fang_boss_start", Rect2i(300, 0, 16, 208)),
		LevelTriggers.Trigger.create(2, "fangboss", "fang_boss_stop", Rect2i(500, 0, 16, 208)),
		LevelTriggers.Trigger.create(3, "Fang limit [Left]", "fang_limit_left", Rect2i(0, 0, 16, 208)),
		LevelTriggers.Trigger.create(4, "Fang limit [Right]", "fang_limit_right", Rect2i(1900, 0, 16, 208)),
		LevelTriggers.Trigger.create(5, "fangboss 2", "fang_boss_floor", Rect2i(0, 160, 2048, 38)),
	]
	lv.set_objects([], [], [], [], [], [], [], [], [], [], tr)
	var f := FangBoss.create(10, "Active 8", 800, 119)
	lv.fang = f
	var p := _standing(lv, 800, with_boost, 140)
	f.entry_started = true
	f.stop_reached = true
	f.fight_on = true
	f.lead = p
	f._step_contacts(lv)
	var res := [f.hits_left, p.hurt, p.is_boosting()]
	lv.free()
	return res


static func _eggman_touch(with_boost: bool) -> Array:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, null, 9)
	lv.set_objects([], [], [], [], [], [], [])
	lv.act_end = ActEnd.create(9)
	lv.act_end.set_boss_camera(500, 700)
	var e := EggmanBoss.create(84, "Active 64", 900, 591)
	lv.eggman = e
	var p := _standing(lv, 800, false, 780)
	# Hasta fight_on Eggman es inmune (A270).
	for _i in range(290):
		p.set_pixel_position(800, 780)
		p.grounded = true
		p.hurt = false
		p.invulnerable_time = 0
		p.xsp = 0
		p.gsp = 0
		p.ysp = 0
		lv.tick()

	# Contacto con el cuerpo (cañones abiertos a ±38 px).
	e.spin_angle = 900
	p.set_pixel_position(e.x, e.y)
	p.grounded = false
	p.rolling = false
	p.spindash = false
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 10
	p.ysp = 0
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS + 1 if with_boost else 0
	p.character.chaos_dash.fired = with_boost
	p.xsp = C.CHAOS_DASH_SPEED if with_boost else 0
	lv.tick()
	var body_res := [e.hits_left, p.hurt]

	# Contacto con el cañón.
	p.set_pixel_position(e.cannon_r.x, e.cannon_r.y + 20)
	p.grounded = false
	p.rolling = false
	p.spindash = false
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 10
	p.ysp = 0
	p.character.chaos_dash.counter = C.CHAOS_DASH_TICKS + 1 if with_boost else 0
	p.character.chaos_dash.fired = with_boost
	p.xsp = C.CHAOS_DASH_SPEED if with_boost else 0
	lv.tick()
	var cannon_res := [e.hits_left, p.hurt, p.is_boosting()]

	lv.free()
	return [body_res, cannon_res]


func test_e_fang_y_eggman_sin_cambio_con_boost() -> Variant:
	var fang_off := _fang_touch(false)
	var fang_on := _fang_touch(true)
	if fang_off != [8, true, false] or fang_on != [8, true, false]:
		return "Fang distinto con boost: sin=%s con=%s" % [str(fang_off), str(fang_on)]

	var egg_off := _eggman_touch(false)
	var egg_on := _eggman_touch(true)
	if egg_off != [[6, false], [6, true, false]] or egg_on != [[6, false], [6, true, false]]:
		return "Eggman distinto con boost: sin=%s con=%s" % [str(egg_off), str(egg_on)]

	return true
