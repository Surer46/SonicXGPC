extends RefCounted
## A491: respiraderos de burbujas (Active 48 -> AirBubbler) y contador de ahogo
## (Drown Timer -> AirCountdownView).

const C := preload("res://engine/physics_constants.gd")
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(427, 240)
const EXPECTED_POS := [
	Vector2i(16075, 5846),
	Vector2i(19160, 5841),
	Vector2i(20405, 5428),
	Vector2i(24195, 5794),
]


static func _make_level(water_y := 100) -> Level:
	var lv := Level.new()
	lv.collision_map = LevelCollisionMap.create(64, 64)
	lv.water_level = WaterLevel.create(water_y)
	lv.camera = PixelCamera.new()
	lv.camera.screen_size_override = VIEW
	lv.rng_seed = 42
	lv.loaded = true
	var p := lv.add_player(InputSource.new(), 300, 300)
	p.underwater = true
	p.invulnerable_time = 9999
	lv.camera.target = p
	lv.camera.reset_to_target()
	return lv


static func _free_level(lv: Level) -> void:
	if lv.camera != null:
		lv.camera.free()
	lv.free()


static func _make_bubbler(lv: Level, px := 300, py := 300) -> AirBubbler:
	var b := AirBubbler.new()
	b.id = 9001
	b.object_name = "Active 48"
	b.kind = "scenery"
	b.x = px
	b.y = py
	b.spawn_x = px
	b.spawn_y = py
	b.layer = 1
	b.loaded = true
	b.active = true
	lv.zone_objects.append(b)
	return b


func test_cuatro_respiraderos_en_peak_panic_2() -> Variant:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if not ok:
		scene.free()
		return "no cargó Peak Panic 2"
	var found: Array[Vector2i] = []
	for o: ZoneObject in scene.level.zone_objects:
		if o is AirBubbler:
			found.append(Vector2i(o.x, o.y))
	scene.free()
	AudioCatalog.set_zone("")
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y)
	if found != EXPECTED_POS:
		return "esperados %s, encontrados %s" % [EXPECTED_POS, found]
	return true


func test_no_sopla_lejos_ni_fuera_del_agua() -> Variant:
	var lv := _make_level(400)
	var p: Player = lv.players[0]
	var b := _make_bubbler(lv, 300, 450)
	# Lejos en X.
	p.set_pixel_position(700, 450)
	p.underwater = true
	for i in 300:
		b.step(lv)
	if b.active_large_count() != 0 or b.active_small_count() != 0:
		return "sopló con el jugador lejos"
	# Cerca pero fuera del agua.
	p.set_pixel_position(300, 350)
	p.underwater = false
	for i in 300:
		b.step(lv)
	if b.active_large_count() != 0 or b.active_small_count() != 0:
		_free_level(lv)
		return "sopló con el jugador fuera del agua"
	_free_level(lv)
	return true


func test_ritmo_240_ticks() -> Variant:
	var lv := _make_level(50)
	var p: Player = lv.players[0]
	var b := _make_bubbler(lv, 300, 300)
	p.set_pixel_position(450, 300) # en rango pero sin tocar la burbuja
	p.underwater = true
	for i in 239:
		b.step(lv)
	if b.active_large_count() != 0:
		return "salió burbuja grande antes del tick 240: %d" % b.active_large_count()
	b.step(lv)
	if b.active_large_count() != 1:
		return "no salió burbuja grande en el tick 240"
	if b.active_small_count() < 1:
		_free_level(lv)
		return "no salió ninguna burbuja chica en 240 ticks"
	_free_level(lv)
	return true


func test_tomar_aire_repone_y_quita_numero() -> Variant:
	var lv := _make_level(50)
	var p: Player = lv.players[0]
	var b := _make_bubbler(lv, 300, 300)
	var hud := LevelHud.new()
	if not hud.setup(lv, p):
		hud.free()
		return "no armó LevelHud"
	var sounds: Array[String] = []
	p.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	# Fuerza el número 3 en pantalla.
	p.air_left = 7
	p.air_countdown.emit(3)
	hud.tick()
	if not hud.air_countdown_view.visible or hud.air_countdown_view.current_digit != 3:
		hud.free()
		return "no se mostró el número 3 en el HUD"
	# Posición centrada en X, Y = 84.
	var expected_x := int((VIEW.x - int(hud.air_countdown_view.texture.get_size().x)) / 2)
	if int(hud.air_countdown_view.position.x) != expected_x \
			or int(hud.air_countdown_view.position.y) != AirCountdownView.DISPLAY_Y:
		hud.free()
		return "posición incorrecta del número: %s" % hud.air_countdown_view.position
	# El jugador espera lejos 239 ticks y luego se acerca a tomar la burbuja.
	p.set_pixel_position(450, 300)
	p.underwater = true
	for i in 239:
		b.step(lv)
	p.xsp = 1000
	p.rolling = true
	p.jumping = true
	p.set_pixel_position(300, 299)
	b.step(lv)
	hud.tick()
	var err := ""
	if p.air_left != C.AIR_START:
		err += "aire %d != %d; " % [p.air_left, C.AIR_START]
	if p.breathing_ticks != C.BREATHE_POSE_TICKS:
		err += "breathing_ticks %d != %d; " % [p.breathing_ticks, C.BREATHE_POSE_TICKS]
	if p.xsp != 300 or p.ysp != C.BREATHE_YSP:
		err += "vel (%d,%d) inesperada; " % [p.xsp, p.ysp]
	if p.rolling or p.jumping:
		err += "siguió rodando/saltando; "
	if not sounds.has("Breathe"):
		err += "no sonó Breathe; "
	if hud.air_countdown_view.visible:
		err += "el número siguió visible tras tomar aire; "
	if b.active_large_count() != 0:
		err += "la burbuja no se borró; "
	hud.free()
	_free_level(lv)
	return true if err.is_empty() else err


func test_con_escudo_burbuja_no_la_toma() -> Variant:
	var lv := _make_level(50)
	var p: Player = lv.players[0]
	var b := _make_bubbler(lv, 300, 300)
	p.set_pixel_position(450, 300)
	p.underwater = true
	for i in 239:
		b.step(lv)
	p.shield = PlayerHealth.SHIELD_AQUA
	p.set_pixel_position(300, 299)
	b.step(lv)
	if b.active_large_count() != 1 or p.breathing_ticks != 0:
		_free_level(lv)
		return "tomó la burbuja llevando escudo de burbuja"
	_free_level(lv)
	return true


func test_en_suelo_y_en_aire() -> Variant:
	for grounded: bool in [true, false]:
		var lv := _make_level(50)
		var p: Player = lv.players[0]
		var b := _make_bubbler(lv, 300, 300)
		p.set_pixel_position(450, 300)
		p.underwater = true
		for i in 239:
			b.step(lv)
		p.air_left = 10
		p.grounded = grounded
		p.set_pixel_position(300, 299)
		b.step(lv)
		if p.air_left != C.AIR_START or p.breathing_ticks != C.BREATHE_POSE_TICKS:
			_free_level(lv)
			return "no tomó aire con grounded=%s" % grounded
		_free_level(lv)
	return true


func test_dos_jugadores_no_toman_la_misma() -> Variant:
	var lv := _make_level(50)
	var p1: Player = lv.players[0]
	var p2 := lv.add_player(InputSource.new(), 450, 300)
	p2.water_level = lv.water_level
	p2.underwater = true
	p2.invulnerable_time = 9999
	var b := _make_bubbler(lv, 300, 300)
	p1.set_pixel_position(450, 300)
	for i in 239:
		b.step(lv)
	p1.air_left = 8
	p2.air_left = 8
	p1.set_pixel_position(300, 299)
	p2.set_pixel_position(300, 299)
	b.step(lv)
	var took := int(p1.breathing_ticks > 0) + int(p2.breathing_ticks > 0)
	if took != 1:
		_free_level(lv)
		return "tomaron la misma burbuja: %d jugadores" % took
	_free_level(lv)
	return true


func test_seis_pieles_pose_respirar() -> Variant:
	var cases := [
		[C.CHARACTER_SONIC, false, 27],
		[C.CHARACTER_SONIC, true, 31],
		[C.CHARACTER_TAILS, false, 36],
		[C.CHARACTER_TAILS, true, 35],
		[C.CHARACTER_KNUCKLES, false, 33],
		[C.CHARACTER_KNUCKLES, true, 32],
	]
	for row: Array in cases:
		var cid: int = row[0]
		var is_super: bool = row[1]
		var expected_anim: int = row[2]
		var p := Player.new()
		p.character = CharacterFactory.create(cid)
		p.breathing_ticks = C.BREATHE_POSE_TICKS
		var state := PlayerAnimator.anim_for(p)
		if state != PlayerAnimator.ANIM_BREATHE:
			p.free()
			return "anim_for devolvió %d en vez de ANIM_BREATHE" % state
		var skin: PlayerSkin = SuperSkin.for_character(cid) if is_super else PlayerArt.skin_for(cid)
		var actual := skin.body_anim(state)
		if actual != expected_anim:
			p.free()
			return "cid=%d super=%s: anim %d != %d" % [cid, is_super, actual, expected_anim]
		if cid == C.CHARACTER_TAILS and skin.tail_anim(state) != PlayerSkin.NO_ANIM:
			p.free()
			return "la cola de Tails no quedó oculta (super=%s)" % is_super
		p.free()
	return true
