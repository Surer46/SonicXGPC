extends RefCounted
## Cierre de la Demo 1 (A344): Fang sale de la vista, cámara de Sonic CD,
## cámara de Eggman al retroceder, plataformas con sonido y escudo entre actos.

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const ACT_1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FLOOR_Y := 141


static func _level(limits := true) -> Level:
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	var tr := []
	if limits:
		tr = [
			LevelTriggers.Trigger.create(3, "Fang limit [Left]", C.FANG_TRIGGER_LIMIT_LEFT, Rect2i(400, 0, 16, 208)),
			LevelTriggers.Trigger.create(4, "Fang limit [Right]", C.FANG_TRIGGER_LIMIT_RIGHT, Rect2i(1300, 0, 16, 208)),
		]
	lv.set_objects([], [], [], [], [], [], [], [], [], [], tr)
	return lv


## Con el jugador parado, Fang no se voltea a media arena: solo en los límites.
func test_fang_solo_se_voltea_en_los_limites() -> Variant:
	var lv := _level()
	var p := lv.add_player(ReplayInput.new(), 800, FLOOR_Y)
	lv.camera.lock_x(640)
	var f := FangBoss.create(10, "Active 8", 900, 40)
	lv.fang = f
	f.entry_started = true
	f.stop_reached = true
	f.fight_on = true
	f.lead = p
	var turns := []
	var before := true
	for t in 1500:
		lv.tick()
		if f.patrol_on and f.facing_left != before:
			turns.append(f.x)
			before = f.facing_left
	lv.free()
	if turns.size() < 3:
		return "apenas se voltea: %s" % str(turns)
	for i in turns.size():
		var ok: bool = turns[i] <= 416 + C.FANG_BODY_HOT_X_LEFT if i % 2 == 0 \
				else turns[i] > 1300 - C.FANG_BODY_W + C.FANG_BODY_HOT_X_RIGHT - 4
		if not ok:
			return "se voltea en %s" % str(turns)
	return true


static func _run_camera(lead: bool, speed: int, ticks: int) -> Array:
	var cam := PixelCamera.new()
	cam.screen_size_override = Vector2i(427, 240)
	cam.set_limits_from_map(20000, 1000)
	var p := Player.new()
	p.set_pixel_position(5000, 500)
	p.grounded = true
	cam.target = p
	cam.speed_lead = lead
	cam.reset_to_target()
	for t in ticks:
		p.gsp = speed
		p.set_pixel_position(p.pixel_x() + speed / 256, 500)
		cam.tick()
	return [cam, p]


static func _free_camera(a: Array) -> void:
	a[0].free()
	a[1].free()


## En la vista más ancha, al voltearse ya no se ve nada de su máquina.
func test_fang_sale_entero_de_la_vista() -> Variant:
	var lv := _level()
	lv.screen_size_override = Vector2i(576, 240)
	lv.camera.screen_size_override = Vector2i(576, 240)
	var p := lv.add_player(ReplayInput.new(), 850, FLOOR_Y)
	var f := FangBoss.create(10, "Active 8", 900, 40)
	lv.fang = f
	f.entry_started = true
	f.stop_reached = true
	f.fight_on = true
	f.lead = p
	lv.camera.lock_x(560)
	var turns := 0
	var err := ""
	var before := true
	for t in 1500:
		lv.tick()
		if f.patrol_on and f.facing_left != before:
			before = f.facing_left
			turns += 1
			var body := f.body_rect()
			if body.end.x > lv.camera.cam_x and body.position.x < lv.camera.cam_x + 576:
				err += "se voltea a la vista en %s; " % body
	lv.free()
	if turns < 2:
		err += "se voltea %d veces" % turns
	return true if err == "" else err


## Rápido, el jugador queda más atrás en pantalla; al parar, vuelve al centro.
func test_camara_cd_se_adelanta_y_vuelve() -> Variant:
	var err := ""
	for dir: int in [1, -1]:
		var at := []
		for lead: bool in [false, true]:
			var a := _run_camera(lead, 0x800 * dir, 120)
			at.append(a[1].pixel_x() - a[0].cam_x)
			if lead:
				for t in 90:
					a[1].gsp = 0
					a[0].tick()
				at.append(a[1].pixel_x() - a[0].cam_x)
			_free_camera(a)
		var ahead: int = (at[0] - at[1]) * dir
		if ahead < C.CAMERA_LEAD_FAST_MAX - 4 or ahead > C.CAMERA_LEAD_FAST_MAX + 6:
			err += "sentido %d: adelanto %d; " % [dir, ahead]
		if at[2] < 197 or at[2] > 230:
			err += "sentido %d: parado en %d; " % [dir, at[2]]
	var slow := _run_camera(true, 0x300, 120)
	if slow[1].pixel_x() - slow[0].cam_x < 197:
		err += "se adelanta despacio; "
	_free_camera(slow)
	return true if err == "" else err


## De fábrica, cámara de Sonic CD y animación clásica; lo guardado sin cámara
## (versiones anteriores) no conserva su SMOOTH.
func test_ajustes_de_fabrica() -> Variant:
	var s := UserSettings.new()
	if OptionValues.label(s, "camera") != "SONIC CD" or OptionValues.label(s, "animation") != "CLASSIC":
		return "de fábrica: %s / %s" % [OptionValues.label(s, "camera"), OptionValues.label(s, "animation")]
	var path := "user://test_a344.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("game", "animation", "smooth")
	cfg.save(path)
	s.load_from(path)
	if s.animation != UserSettings.AnimationStyle.CLASSIC:
		return "un archivo viejo trae SMOOTH"
	OptionValues.change(s, "camera", 1, true)
	OptionValues.change(s, "animation", 1, true)
	s.save_to(path)
	var other := UserSettings.new()
	other.load_from(path)
	DirAccess.remove_absolute(path)
	if other.camera != UserSettings.CameraStyle.STATIC or other.animation != UserSettings.AnimationStyle.SMOOTH:
		return "no guarda STATIC y SMOOTH"
	return true


## La vista sube al acercarse a Eggman y baja si el jugador da la vuelta.
func test_camara_de_eggman_al_retroceder() -> Variant:
	var act: Node = load(ACT_1).instantiate()
	act.setup(Vector2i(427, 240), true, ReplayInput.new())
	var lv: Level = act.level
	var y := lv.act_end.arena_stand_y(lv)
	var offsets := []
	for x: int in [lv.act_end.boss_lock_x + 40, lv.act_end.boss_lock_x - 200]:
		act.player.set_pixel_position(x, y)
		lv.camera.reset_to_target()
		for t in 140:
			lv.tick()
		offsets.append(lv.camera.boss_offset_y)
	var err := ""
	if offsets[0] <= 0 or offsets[1] != 0 or lv.act_end.boss_lock_active:
		err = "vista de la arena y al volver: %s" % str(offsets)
	act.free()
	return true if err == "" else err


## En el acto de verdad: el trampolín tras el árbol, y el sonido de las
## plataformas al empezar la pelea.
func test_trampolin_y_plataformas_en_el_acto_1() -> Variant:
	var act: Node = load(ACT_1).instantiate()
	act.setup(Vector2i(427, 240), true, ReplayInput.new())
	var err := ""
	var lv: Level = act.level
	if lv.camera.speed_lead:
		err += "un replay usa la cámara de Sonic CD; "
	var spring: Spring = null
	for o in lv.springs:
		if o.id == FinalFallRules.ACT_1_TREE_SPRING:
			spring = o
	if spring == null:
		err += "sin trampolín; "
	else:
		act.objects_view.tick()
		var entry: LevelSpriteLayer.Entry = act.objects_view._entries.get(spring.get_instance_id())
		if entry == null or entry.sprite.z_index != LevelSpriteLayer.BEHIND_SCENERY_Z:
			err += "el trampolín no va detrás; "
	var heard: Array[String] = []
	lv.act_end.sound_requested.connect(func(n: String) -> void: heard.append(n))
	act.player.set_pixel_position(lv.act_end.boss_min_x + 40, lv.act_end.arena_stand_y(lv))
	lv.camera.reset_to_target()
	for t in 5:
		lv.tick()
	if heard.count(C.BOSS_PLATFORMS_SOUND) != 1:
		err += "plataformas: %s; " % str(heard)
	act.free()
	return true if err == "" else err


## El escudo con que se supera un acto llega al siguiente, y solo a ese.
func test_escudo_al_siguiente_acto() -> Variant:
	var next := ActCatalog.next_act_scene(ACT_1)
	var err := ""
	var act: Node = load(ACT_1).instantiate()
	act.setup(Vector2i(320, 224), false, ReplayInput.new())
	var session := LevelSession.attach(act)
	session.auto_change_scene = false
	act.player.shield = PlayerHealth.SHIELD_LIGHTNING
	session._on_act_finished(0)
	act.free()
	for wanted: int in [PlayerHealth.SHIELD_LIGHTNING, 0]:
		var other: Node = load(next).instantiate()
		other.setup(Vector2i(320, 224), false, ReplayInput.new())
		LevelSession.attach(other)
		if other.player.shield != wanted:
			err += "escudo %d, esperado %d; " % [other.player.shield, wanted]
		other.free()
	return true if err == "" else err
