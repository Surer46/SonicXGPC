extends RefCounted
## A640: Desert Dash — interruptor con puerta (`switch 2` + `switchdoor 2`),
## bloques que caen (`Active 13`, `Active 17`, tope `Active 15`, `Trigger`),
## bloques explosivos (`Active 14`) y pilares aplastantes (`Active 63`).

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/desert_dash/act_1/desert_dash_1.tscn"
const ACT_2 := "res://levels/desert_dash/act_2/desert_dash_2.tscn"
const SWITCH_DOOR := preload("res://levels/desert_dash/common/objects/switch_door.gd")
const FALLING_BLOCK := preload("res://levels/desert_dash/common/objects/falling_block.gd")
const EXPLODING_BLOCK := preload("res://levels/desert_dash/common/objects/exploding_block.gd")
const CRUSHING_PILLAR := preload("res://levels/desert_dash/common/objects/crushing_pillar.gd")
const VIEW := Vector2i(427, 240)
const CHARACTERS: Array[int] = [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]


class _FixedInput:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		return state.duplicate_state()


class _TestFloor:
	extends LevelObject
	var half_w := 200
	var half_h := 16

	func step(level: Node) -> void:
		for p: Player in (level as Level).players:
			SolidObject.solid_always(self, p, half_w + C.PLATFORM_SOLID_EXTRA_W,
				half_h, half_h + C.PLATFORM_SOLID_EXTRA_D3)


static func _open(path: String, decor := false) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, decor, _FixedInput.new())
	MenuRoutes.launched_character_id = prev
	if ok and scene.level != null:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _place(lv: Level, p: Player, pos: Vector2i,
		grounded := true, xsp := 0, ysp := 0) -> void:
	if lv.is_captured(p):
		lv.release_captured_player(p)
	for o: LevelObject in lv.platforms + lv.zone_objects + lv.spikes:
		o.set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.dead = false
	p.gone = false
	p.hurt = false
	p.drowning = false
	p.invulnerable_time = 0
	p.invincible = false
	p.invincibility_time = 0
	p.super_form.active = false
	p.shield = PlayerHealth.SHIELD_NONE
	p.visible = true
	p.control_locked = false
	p.rolling = false
	p.jumping = false
	p.rolljumping = false
	p.spindash = false
	p.set_stand_radii()
	p.character.reset(p)
	p.grounded = grounded
	p.ground_angle = 0
	p.x_sub = pos.x << C.SUBPIXEL_SHIFT
	p.y_sub = pos.y << C.SUBPIXEL_SHIFT
	p.xsp = xsp
	p.gsp = xsp if grounded else 0
	p.ysp = ysp
	p.sync_position()
	lv.camera.reset_to_target()
	for o: ZoneObject in lv.zone_objects:
		o.mark_obj_gone(lv.camera.cam_x, VIEW.x)


static func _of_type(lv: Level, script_ref: Script) -> Array:
	var out: Array = []
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == script_ref:
			out.append(o)
	return out


static func _count_inert(lv: Level, obj_name: String) -> int:
	var n := 0
	for e: Dictionary in lv.inert_objects:
		if str(e.get("object", "")) == obj_name:
			n += 1
	return n


func test_todas_las_instancias_reclamadas_y_separacion_de_actos() -> Variant:
	var errors := ""
	var s1 := _open(ACT_1)
	var lv1: Level = s1.level
	var sd1 := _of_type(lv1, SWITCH_DOOR)
	var fb1 := _of_type(lv1, FALLING_BLOCK)
	var eb1 := _of_type(lv1, EXPLODING_BLOCK)
	var cp1 := _of_type(lv1, CRUSHING_PILLAR)
	if sd1.size() != 1 or fb1.size() != 0 or eb1.size() != 14 or cp1.size() != 4:
		errors += "A1 conteos sd=%d fb=%d eb=%d cp=%d; " % [sd1.size(), fb1.size(), eb1.size(), cp1.size()]
	for nm: String in ["switch 2", "switchdoor 2", "Active 14", "Active 63"]:
		if _count_inert(lv1, nm) != 0:
			errors += "A1 %s sin reclamar=%d; " % [nm, _count_inert(lv1, nm)]
	_close(s1)

	var s2 := _open(ACT_2)
	var lv2: Level = s2.level
	var sd2 := _of_type(lv2, SWITCH_DOOR)
	var fb2 := _of_type(lv2, FALLING_BLOCK)
	var eb2 := _of_type(lv2, EXPLODING_BLOCK)
	var cp2 := _of_type(lv2, CRUSHING_PILLAR)
	if sd2.size() != 0 or fb2.size() != 8 or eb2.size() != 35 or cp2.size() != 4:
		errors += "A2 conteos sd=%d fb=%d eb=%d cp=%d; " % [sd2.size(), fb2.size(), eb2.size(), cp2.size()]
	var alt_count := 0
	for b: ZoneObject in fb2:
		if not bool(b.get("has_stop")):
			errors += "A2 bloque %s sin tope Active 15; " % b.object_name
		if bool(b.get("is_alt")):
			alt_count += 1
			if not bool(b.get("has_trigger")):
				errors += "A2 Active 17 sin Trigger; "
	if alt_count != 1:
		errors += "A2 Active 17=%d != 1; " % alt_count
	for nm: String in ["Active 13", "Active 15", "Active 17", "Trigger", "Active 14", "Active 63"]:
		if _count_inert(lv2, nm) != 0:
			errors += "A2 %s sin reclamar=%d; " % [nm, _count_inert(lv2, nm)]
	if _count_inert(lv2, "switch 2") != 14:
		errors += "A2 switch 2 debe quedar para luces (hay %d); " % _count_inert(lv2, "switch 2")
	_close(s2)
	return true if errors == "" else errors


func test_interruptor_puerta_abrir_soltar_cerrar_y_cruzar() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	var lv: Level = scene.level
	var p: Player = scene.player
	var inp: _FixedInput = p.input_source
	var sd: ZoneObject = _of_type(lv, SWITCH_DOOR)[0]
	var sounds: Array[String] = []
	lv.sound_requested.connect(func(n: String) -> void: sounds.append(n))

	# Suelo auxiliar en la prueba (en el .mfa original switch 2/switchdoor 2 flotan sin tiles debajo).
	var sw_x: int = sd.get("switch_x")
	var sw_y: int = sd.get("switch_y")
	var floor_y := sw_y + 1
	var fl := _TestFloor.new()
	fl.x = sd.x
	fl.y = floor_y + fl.half_h
	fl.spawn_x = fl.x
	fl.spawn_y = fl.y
	fl.width_pixels = fl.half_w
	lv.platforms.append(fl)

	# Puerta cerrada bloquea el paso hacia la derecha.
	_place(lv, p, Vector2i(sd.x - C.SWITCH_DOOR_HALF_W - p.width_radius - 6, floor_y - p.height_radius), false)
	lv.tick()
	inp.state.right = true
	for _i in 30:
		lv.tick()
	if p.pixel_x() >= sd.x:
		errors += "puerta cerrada dejo pasar (x=%d >= %d); " % [p.pixel_x(), sd.x]
	inp.state.right = false

	# Pisar switch 2: animacion 1, Blip una vez, sube 2 px/tick hasta 120 px.
	sounds.clear()
	_place(lv, p, Vector2i(sw_x, sw_y - 15 - p.height_radius), false)
	lv.tick()
	if not bool(sd.get("pressed")) or int(sd.visible_parts()[1]["anim"]) != 1:
		errors += "switch no quedo pulsado con anim 1; "
	if sounds.count(C.SWITCH_DOOR_SOUND) != 1:
		errors += "Blip inicial=%d != 1; " % sounds.count(C.SWITCH_DOOR_SOUND)
	for _i in 59:
		lv.tick()
	if sd.y != sd.spawn_y - 120 or int(sd.get("open_ticks")) != 60:
		errors += "puerta no abrio 120 px (y=%d, spawn=%d, open=%d); " % [sd.y, sd.spawn_y, int(sd.get("open_ticks"))]
	if sounds.count(C.SWITCH_DOOR_SOUND) != 1:
		errors += "Blip se repitio mientras estaba pulsado (%d); " % sounds.count(C.SWITCH_DOOR_SOUND)

	# Defecto A1 #326 corregido: saltar suelta el interruptor aunque siga encima.
	inp.state.jump_pressed = true
	inp.state.jump_held = true
	lv.tick()
	inp.state.jump_pressed = false
	lv.tick()
	if bool(sd.get("pressed")) or int(sd.visible_parts()[1]["anim"]) != 0:
		errors += "saltar sobre switch 2 no lo solto; "
	inp.state.jump_held = false

	# Cruzar la puerta abierta antes de que cierre.
	_place(lv, p, Vector2i(sd.x - 28, floor_y - p.height_radius), false, 4 * 256, 0)
	inp.state.right = true
	for _i in 20:
		lv.tick()
	if p.pixel_x() <= sd.x + C.SWITCH_DOOR_HALF_W:
		errors += "no pudo cruzar la puerta abierta (x=%d); " % p.pixel_x()
	inp.state.right = false

	# Al bajar no aplasta: se detiene sobre quien este debajo y cierra al salir.
	sd.set("open_ticks", 60)
	sd.y = sd.spawn_y - 120
	sd.set("pressed", false)
	_place(lv, p, Vector2i(sd.x, floor_y - p.height_radius), false)
	lv.tick()
	for _i in 70:
		lv.tick()
	if p.dead:
		errors += "puerta aplasto al jugador al bajar; "
	if sd.y + C.SWITCH_DOOR_HALF_H > p.pixel_y() - p.height_radius:
		errors += "puerta penetro cabeza del jugador (%d > %d); " % [
				sd.y + C.SWITCH_DOOR_HALF_H, p.pixel_y() - p.height_radius]
	_place(lv, p, Vector2i(sd.x + 80, floor_y - p.height_radius), false)
	for _i in 70:
		lv.tick()
	if sd.y != sd.spawn_y or int(sd.get("open_ticks")) != 0:
		errors += "puerta no termino de cerrar al apartarse (y=%d != %d); " % [sd.y, sd.spawn_y]

	# Reaparicion restaura estado.
	sd.set("pressed", true)
	sd.set("open_ticks", 30)
	sd.y = sd.spawn_y - 60
	sd.reset_spawn()
	if sd.y != sd.spawn_y or bool(sd.get("pressed")) or int(sd.get("open_ticks")) != 0:
		errors += "reset_spawn no restauro switch_door; "
	lv.platforms.erase(fl)
	_close(scene)
	return true if errors == "" else errors


func test_bloques_que_caen_tope_aplastamiento_y_aire() -> Variant:
	var errors := ""
	var scene := _open(ACT_2)
	var lv: Level = scene.level
	var p: Player = scene.player
	var blocks := _of_type(lv, FALLING_BLOCK)
	var b13: ZoneObject = null
	var b17: ZoneObject = null
	for b: ZoneObject in blocks:
		if bool(b.get("is_alt")):
			b17 = b
		elif b13 == null:
			b13 = b

	# Active 13: cae a 1 px/tick cuando player.x > left_x hasta su Active 15.
	var left13 := b13.spawn_x - C.FALLING_BLOCK_HALF_W
	_place(lv, p, Vector2i(left13 - 20, b13.spawn_y + 100), false)
	lv.tick()
	if bool(b13.get("falling")) or b13.y != b13.spawn_y:
		errors += "Active 13 cayo antes de cruzarlo; "
	_place(lv, p, Vector2i(left13 + 10, b13.spawn_y + 100), false)
	p.invincible = true
	lv.tick()
	if not bool(b13.get("falling")) or b13.y != b13.spawn_y + 1:
		errors += "Active 13 no cayo 1 px/tick (falling=%s y=%d); " % [str(b13.get("falling")), b13.y]
	var ticks := 0
	while not bool(b13.get("stopped")) and ticks < 1500:
		p.invincible = true
		p.y_sub = (b13.y - 120) << C.SUBPIXEL_SHIFT
		p.ysp = 0
		lv.tick()
		ticks += 1
	if not bool(b13.get("stopped")):
		errors += "Active 13 no alcanzo su tope Active 15; "
	var stop_y := b13.y
	lv.tick()
	if b13.y != stop_y:
		errors += "Active 13 siguio cayendo tras tope; "

	# Active 17: activacion por Trigger (A2 #149) y por proximidad (A2 #147).
	var trig: Rect2i = b17.get("trigger_rect")
	_place(lv, p, trig.get_center(), false)
	p.invincible = true
	lv.tick()
	if not bool(b17.get("falling")) or not bool(b17.get("trigger_used")):
		errors += "Active 17 no activo con Trigger; "
	b17.reset_spawn()
	if bool(b17.get("falling")) or bool(b17.get("trigger_used")) or b17.y != b17.spawn_y:
		errors += "Active 17 reset_spawn fallo; "
	var left17 := b17.spawn_x - C.FALLING_BLOCK_HALF_W
	_place(lv, p, Vector2i(left17 + 5, b17.spawn_y + 60), false)
	p.invincible = true
	lv.tick()
	if not bool(b17.get("falling")):
		errors += "Active 17 no activo por proximidad (A2 #147); "

	# Aplastamiento apoyado mata incluso a Super e invencible; en el aire solo dana.
	b13.reset_spawn()
	var fl := _TestFloor.new()
	fl.x = b13.spawn_x
	fl.y = b13.spawn_y + C.FALLING_BLOCK_HALF_H + p.height_radius * 2 + fl.half_h
	fl.spawn_x = fl.x
	fl.spawn_y = fl.y
	fl.width_pixels = fl.half_w
	lv.platforms.append(fl)
	for mode: String in ["normal", "super", "invincible"]:
		b13.reset_spawn()
		_place(lv, p, Vector2i(b13.spawn_x, fl.y - fl.half_h - p.height_radius), false)
		p.rings = 20
		if mode == "super":
			p.super_form.active = true
		elif mode == "invincible":
			p.invincible = true
		for _t in 10:
			lv.tick()
			if p.dead:
				break
		if not p.dead:
			errors += "aplastamiento apoyado no mato en modo %s; " % mode
	lv.platforms.erase(fl)
	b13.reset_spawn()
	_place(lv, p, Vector2i(b13.x, b13.y + C.FALLING_BLOCK_HALF_H + p.height_radius - 2), false)
	p.rings = 20
	lv.tick()
	if not p.hurt or p.dead:
		errors += "contacto aereo debe danar sin matar (hurt=%s dead=%s); " % [p.hurt, p.dead]
	_close(scene)
	return true if errors == "" else errors


func test_bloque_explosivo_60_ticks_dano_y_reset() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	var lv: Level = scene.level
	var p: Player = scene.player
	var eb: ZoneObject = _of_type(lv, EXPLODING_BLOCK)[0]
	var sounds: Array[String] = []
	var effects: Array[String] = []
	lv.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	eb.effect_requested.connect(func(n: String, _at: Vector2i) -> void: effects.append(n))

	# Pisarlo apoyado: arma el bloque (anim 1) y explota a los 60 ticks.
	_place(lv, p, Vector2i(eb.x, eb.y - C.EXPLODING_BLOCK_HALF_H - p.height_radius), true)
	p.rings = 10
	lv.tick()
	if not bool(eb.get("armed")) or int(eb.visible_parts()[0]["anim"]) != 1:
		errors += "Active 14 no se armo al pisarlo; "
	for _i in 59:
		lv.tick()
	if not eb.active or sounds.has(C.EXPLODING_BLOCK_SOUND):
		errors += "Active 14 exploto antes de los 60 ticks (timer=%d); " % int(eb.get("timer"))
	lv.tick()
	if eb.active:
		errors += "Active 14 no exploto al pasar 60 ticks; "
	if sounds.count(C.EXPLODING_BLOCK_SOUND) != 1 or effects.count(C.EXPLODING_BLOCK_EFFECT) != 1:
		errors += "explosion sonido=%d efecto=%d; " % [
				sounds.count(C.EXPLODING_BLOCK_SOUND), effects.count(C.EXPLODING_BLOCK_EFFECT)]
	if not p.hurt:
		errors += "onda Active 60 no dano al jugador encima; "

	# Reaparicion restaura el bloque.
	eb.reset_spawn()
	if not eb.active or bool(eb.get("armed")) or int(eb.get("timer")) != 0:
		errors += "reset_spawn no restauro Active 14; "
	_close(scene)
	return true if errors == "" else errors


func test_pilar_aplastante_ciclo_sonido_y_aplastamiento() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	var lv: Level = scene.level
	var p: Player = scene.player
	var cp: ZoneObject = _of_type(lv, CRUSHING_PILLAR)[0]
	var sounds: Array[String] = []
	lv.sound_requested.connect(func(n: String) -> void: sounds.append(n))

	# Lejos de la camara no gasta calculo ni dibujo.
	_place(lv, p, Vector2i(300, 800), true)
	lv.tick()
	if int(cp.get("phase")) != 0 or not cp.visible_parts().is_empty():
		errors += "pilar lejano gasto calculo o dibujo (phase=%d parts=%d); " % [
				int(cp.get("phase")), cp.visible_parts().size()]

	# Cerca: sube 0,5 px/tick (121 ticks -> -60,5 px), pausa, cae 4 px/tick, suena 45 y vuelve.
	_place(lv, p, Vector2i(cp.x - 100, cp.y), false)
	for _i in 121:
		p.y_sub = cp.spawn_y << C.SUBPIXEL_SHIFT
		p.ysp = 0
		lv.tick()
	if cp.y != cp.spawn_y - 61:
		errors += "pilar tras subir 121 ticks y=%d != %d; " % [cp.y, cp.spawn_y - 61]
	for _i in 60:
		p.y_sub = cp.spawn_y << C.SUBPIXEL_SHIFT
		p.ysp = 0
		lv.tick()
	if cp.y != cp.spawn_y - 61:
		errors += "pilar no mantuvo pausa arriba (y=%d); " % cp.y
	for _i in 14:
		p.y_sub = cp.spawn_y << C.SUBPIXEL_SHIFT
		p.ysp = 0
		lv.tick()
	if sounds.count(C.CRUSHING_PILLAR_SOUND) != 1:
		errors += "pilar no emitio sonido 45 una vez al golpear (%d); " % sounds.count(C.CRUSHING_PILLAR_SOUND)
	for _i in 57:
		p.y_sub = cp.spawn_y << C.SUBPIXEL_SHIFT
		p.ysp = 0
		lv.tick()
	if cp.y != cp.spawn_y or int(cp.get("phase")) != 1:
		errors += "pilar no cerro el ciclo en spawn_y (y=%d phase=%d); " % [cp.y, int(cp.get("phase"))]

	# Aplastamiento apoyado mata incluso en Super; en aire dana sin matar.
	cp.reset_spawn()
	_place(lv, p, Vector2i(cp.x, cp.y + C.CRUSHING_PILLAR_HALF_H + p.height_radius - 2), true)
	p.super_form.active = true
	lv.tick()
	if not p.dead:
		errors += "pilar no mato a Super apoyado; "
	cp.reset_spawn()
	_place(lv, p, Vector2i(cp.x, cp.y + C.CRUSHING_PILLAR_HALF_H + p.height_radius - 2), false)
	p.rings = 15
	lv.tick()
	if not p.hurt or p.dead:
		errors += "pilar en aire debe danar sin matar (hurt=%s dead=%s); " % [p.hurt, p.dead]
	_close(scene)
	return true if errors == "" else errors


func test_tres_personajes_y_sin_sonido_repetido_con_salto_y_direccion() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	var lv: Level = scene.level
	var p: Player = scene.player
	var inp: _FixedInput = p.input_source
	var sd: ZoneObject = _of_type(lv, SWITCH_DOOR)[0]
	var eb: ZoneObject = _of_type(lv, EXPLODING_BLOCK)[0]
	var sw_x: int = sd.get("switch_x")
	var sw_y: int = sd.get("switch_y")

	for cid: int in CHARACTERS:
		p.character = CharacterFactory.create(cid)
		sd.reset_spawn()
		_place(lv, p, Vector2i(sw_x, sw_y - 15 - p.height_radius), false)
		p.shield = PlayerHealth.SHIELD_FIRE
		lv.tick()
		if not bool(sd.get("pressed")):
			errors += "personaje %d no pulso switch 2; " % cid
		eb.reset_spawn()
		_place(lv, p, Vector2i(eb.x, eb.y - C.EXPLODING_BLOCK_HALF_H - p.height_radius), false)
		lv.tick()
		if not bool(eb.get("armed")):
			errors += "personaje %d no armo Active 14; " % cid

	# Con salto y direccion mantenidos, ningun sonido de mecanismo se repite cada tick.
	var mech_sounds := {C.SWITCH_DOOR_SOUND: -10, C.EXPLODING_BLOCK_SOUND: -10, C.CRUSHING_PILLAR_SOUND: -10}
	var tick_idx := [0]
	var repeated := [""]
	lv.sound_requested.connect(func(n: String) -> void:
		if mech_sounds.has(n):
			if int(mech_sounds[n]) == tick_idx[0] - 1:
				repeated[0] += "%s en tick %d; " % [n, tick_idx[0]]
			mech_sounds[n] = tick_idx[0]
	)
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	sd.reset_spawn()
	_place(lv, p, Vector2i(sw_x, sw_y + 1 - p.height_radius), true)
	inp.state.jump_pressed = true
	inp.state.jump_held = true
	inp.state.right = true
	for t in 30:
		tick_idx[0] = t
		lv.tick()
		inp.state.jump_pressed = false
	if repeated[0] != "":
		errors += "sonido repetido en ticks consecutivos: %s" % repeated[0]
	_close(scene)
	return true if errors == "" else errors
