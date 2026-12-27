extends RefCounted
## A301: las colas en vuelo golpean como en Sonic 3, y el vuelo, la cámara, la
## cápsula, el HUD y los resultados usan al personaje del nivel. Las cifras van
## escritas a mano.

const H := preload("res://engine/tests/helpers.gd")
const C = preload("res://engine/physics_constants.gd")
const A7 := preload("res://engine/tests/test_a7_objetos.gd")
const A202 :=preload("res://engine/tests/test_a202_capsula.gd")
const A298 := preload("res://engine/tests/test_a298_tails_nivel.gd")
const A299 := preload("res://engine/tests/test_a299_vuelo_tails.gd")

## Centro del jugador de A299._jumping().
const AT := Vector2i(1000, 1000)


static func _result(got: Array, want: Array) -> Variant:
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


## Jugador en el aire en AT: Tails volando, o Sonic sin ir en bola.
static func _airborne(tails: bool, ysp := -300) -> Player:
	var p: Player
	if tails:
		p = A299._flying()
	else:
		p = A299._jumping(SonicMoves.new())
		p.rolling = false
		p.set_stand_radii()
	p.set_pixel_position(AT.x, AT.y)
	p.ysp = ysp
	p.xsp = 0x100
	p.shield = PlayerHealth.SHIELD_NORMAL
	return p


## Toca un badnik colocado en AT + offset: [destruido, herido].
static func _touch(badnik: Badnik, p: Player) -> Array:
	var lv := Level.new()
	badnik.touch(p, lv)
	var got := [badnik.dead, p.hurt]
	p.free()
	lv.free()
	return got


static func _plain(offset: Vector2i) -> Badnik:
	var b := Badnik.new()
	b.setup(1, "x", AT.x + offset.x, AT.y + offset.y, 16, 16)
	return b


func test_colas_solo_con_el_enemigo_encima_y_fuera_del_agua() -> Variant:
	var got := []
	# Encima, en diagonal dentro del sector, de lado y debajo.
	for offset: Vector2i in [Vector2i(0, -20), Vector2i(15, -20), Vector2i(20, -4), Vector2i(0, 20)]:
		got.append(_touch(_plain(offset), _airborne(true)))
	var wet := _airborne(true)
	wet.underwater = true
	got.append(_touch(_plain(Vector2i(0, -20)), wet))
	# Cansado golpea igual.
	var tired := _airborne(true)
	A299._flight(tired).ticks_left = 0
	got.append(_touch(_plain(Vector2i(0, -20)), tired))
	got.append(_touch(_plain(Vector2i(0, -20)), _airborne(false)))
	var hit := [true, false]
	var hurt := [false, true]
	return _result(got, [hit, hit, hurt, hurt, hurt, hit, hurt])


func test_colas_en_los_badniks_con_toque_propio() -> Variant:
	var got := []
	for tails: bool in [true, false]:
		var p := _airborne(tails)
		got.append(_touch(Motobug.create(1, "m", AT.x, AT.y - 20), p))
		got.append(_touch(ShooterBot.create(2, "s", AT.x, AT.y - 20), _airborne(tails)))
		# El Asteron no se destruye atacándolo: tampoco con las colas.
		got.append(_touch(Asteron.create(3, "a", AT.x, AT.y - 20), _airborne(tails)))
	var hit := [true, false]
	var hurt := [false, true]
	var nothing := [false, false]
	return _result(got, [hit, hit, hurt, nothing, nothing, hurt])


## Touch_EnemyNormal: subiendo pierde $100 de impulso; cayendo se invierte o resta.
func test_rebote_de_las_colas() -> Variant:
	var got := []
	for ysp: int in [-300, 200]:
		var p := _airborne(true, ysp)
		var lv := Level.new()
		_plain(Vector2i(0, -20)).touch(p, lv)
		got.append(p.ysp)
		p.free()
		lv.free()
	return _result(got, [-44, -56])


func test_colas_danan_a_eggman() -> Variant:
	var got := []
	for c: Array in [[true, Vector2i(0, -30)], [true, Vector2i(45, -4)], [false, Vector2i(0, -30)]]:
		var p := _airborne(c[0])
		var boss := EggmanBoss.new()
		boss.x = AT.x + (c[1] as Vector2i).x
		boss.y = AT.y + (c[1] as Vector2i).y
		boss.hits_left = 6
		boss.fight_on = true
		boss._check_hit(p)
		got.append([boss.hits_left, p.xsp, p.ysp])
		p.free()
	return _result(got, [[5, -256, 300], [6, 256, -300], [6, 256, -300]])


## El cañón del jefe del Acto 2 cubre la parte baja del cuerpo: el golpe desde
## abajo no hiere a quien lo da.
func test_colas_danan_al_jefe_del_acto_2() -> Variant:
	var got := []
	for tails: bool in [true, false]:
		var p := _airborne(tails)
		var lv := Level.new()
		lv.players.append(p)
		var boss := FinalFallAct2Boss.new()
		boss.x = AT.x
		boss.y = AT.y - 45
		boss.hits_left = 6
		boss.armed = true
		boss._step_hits(lv)
		boss._step_damage(lv)
		got.append([boss.hits_left, p.ysp, p.hurt])
		p.free()
		lv.free()
	var want_sonic: Array = [6, got[1][1], true]
	return _result(got, [[5, 300, false], want_sonic])


## Level._step_player pone el borde superior de la cámara antes de mover.
func test_vuelo_respeta_la_camara_fija() -> Variant:
	var lv := Level.new()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level("res://assets/final_fall/collision/act1.json", "res://assets/water/water.json",
			C.FRAME_FINAL_FALL_1, Vector2i.ZERO)
	var pad := A299.Pad.new()
	var p := lv.add_player(pad, 1000, 300, C.CHARACTER_TAILS)
	p.collision_map = LevelCollisionMap.create(128, 2000)
	p.set_pixel_position(1000, 300)
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()
	lv.camera.hold_y(200, 200)
	var highest := 100000
	for i in 300:
		pad.press = i % 20 == 0
		lv._step_player(p)
		highest = mini(highest, p.pixel_y())
	var got := [p.camera_top, highest >= 214, highest <= 218]
	lv.free()
	return _result(got, [200, true, true])


## ScrollVerti resta lo que baja el centro al rodar: 5 con Sonic y 1 con Tails.
func test_camara_rodando_segun_la_ficha() -> Variant:
	var got := []
	for c: Array in [[SonicMoves.new(), 5], [TailsMoves.new(), 1]]:
		var p := H.make_player(LevelCollisionMap.create(128, 256), ReplayInput.new())
		p.character = c[0]
		p.set_pixel_position(500, 1000)
		p.grounded = true
		p.rolling = true
		var cam := PixelCamera.new()
		cam.screen_size_override = Vector2i(320, 224)
		cam.set_limits_from_map(2048, 4096)
		cam.set_target(p)
		# Bias de S2 con 224 de alto: 224 / 2 - 16.
		var rest: int = 1000 - 96 - int(c[1])
		cam.cam_y = rest
		cam.tick()
		got.append(cam.cam_y - rest)
		cam.free()
		p.free()
	return _result(got, [0, 0])


## Cae sin ir en bola sobre un monitor o un resorte: [pies sobre el centro del
## objeto, ysp al acabar].
static func _fall_on(character: int, monitors: Array, springs: Array) -> Array:
	var lv := A7._lv()
	lv.set_objects([], [], springs, [], monitors)
	var p := lv.add_player(ReplayInput.new(), 200, 740, character)
	p.grounded = false
	var target: LevelObject = monitors[0] if springs.is_empty() else springs[0]
	var highest_ysp := 0
	for i in 60:
		lv.tick()
		highest_ysp = mini(highest_ysp, p.ysp)
	var got := [p.pixel_y() + p.height_radius - target.y, highest_ysp]
	lv.free()
	return got


## Mismo sitio de apoyo y mismo impulso: cada uno con sus radios.
func test_monitor_y_resorte_con_las_medidas_de_cada_uno() -> Variant:
	var got := []
	for character: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS]:
		got.append(_fall_on(character, [Monitor.create(1, "m", 200, 784, "1up")], []))
		got.append(_fall_on(character, [], [Spring.create(2, "s", 200, 792, "red", "up")]))
	# Pies en la tapa del monitor (16 px sobre su centro) y el impulso del resorte rojo.
	return _result([got[0], got[2], got[1][1], got[3][1]], [[-16, 0], [-16, 0], -3584, -3584])


## Fang y las Knux Rocks siguen siendo de Knuckles; el jefe final sale para todos
## (test_a39 lo recorre entero).
func test_rocas_de_knuckles_y_jefe_final() -> Variant:
	var got := []
	for character: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		var p := H.make_player(LevelCollisionMap.create(16, 16), ReplayInput.new())
		p.character = CharacterFactory.create(character)
		var zone := H.ff_rules(1)
		var bosses := zone.create_bosses([{"id": 1, "object": "e", "x": 0, "y": 0}],
				{1: {"enemy_type": C.EGGMAN_ENEMY_TYPE}})
		got.append([KnuxRock.is_knuckles(p), bosses.size()])
		p.free()
	return _result(got, [[false, 1], [false, 1], [true, 1]])


## Escena real del Acto 2 con el jefe vencido: cápsula, letrero, icono y cartel.
static func _act2(character_id: String) -> Array:
	A298._launch(A298.FF2, character_id)
	var s: Node = A202._scene()
	var lv: Level = s.level
	var p: Player = s.player
	var cap: Capsule = lv.act_end.capsule
	cap.animal_l = 1   # el acto no termina al pisarla
	var pad := A202._place(s, cap.x - 70)
	var landed := false
	for i in 300:
		var over := p.pixel_x() - cap.x >= -4
		var jump := not landed and i < 40
		pad.state = InputState.make(false, not over, false, false, jump and i == 1, jump and i >= 1)
		if landed or (over and p.on_object):
			pad.state = InputState.new()
		lv.tick()
		if not landed and p.on_object and p.standing_on == cap.knob:
			landed = true
			p.gsp = 0
			p.xsp = 0
	var feet := p.pixel_y() + p.height_radius - (cap.y + C.CAPSULE_KNOB_TOP + C.CAPSULE_KNOB_SINK - 1)
	s.hud.tick()
	var end := lv.act_end
	end.finished = 1
	s.hud.results.update(end, Vector2i(426, 240))
	var panel: String = s.hud.results.panels[0].texture.resource_path.get_file()
	var got := [p.character_id, cap.pressed, feet, end.character, s.hud.character,
			Signpost.anim_for(end.character, false), panel]
	var icon: Image = s.hud.icon.texture.get_image()
	s.free()
	A298._clean()
	return [got, icon.get_data()]


func test_capsula_hud_y_resultados_segun_el_personaje() -> Variant:
	var sonic := _act2("")
	var tails := _act2(CharacterCatalog.ID_TAILS)
	return _result([sonic[0], tails[0], sonic[1] != tails[1]],
			[[0, true, 0, 0, 0, C.SIGNPOST_ANIMS[0][1], "got_sonic.png"],
			[1, true, 0, 1, 1, 7, "got_tails.png"], true])
