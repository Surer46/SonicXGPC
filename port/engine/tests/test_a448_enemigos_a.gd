extends RefCounted
## A448: enemigos sawfly, flybot y worm de Wood Works
## (docs/eventos/wood-works-jefes.md §1, §2 y §3), con los actos reales.

const C = preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const SAWFLY := preload("res://levels/wood_works/common/objects/sawfly.gd")
const FLYBOT := preload("res://levels/wood_works/common/objects/flybot.gd")
const WORM := preload("res://levels/wood_works/common/objects/worm.gd")
const CLAIMED_NAMES := [
	"sawfly", "tinysaw", "flybot", "worm", "wheelbotR 2", "wheelbotR 3", "wormglownew",
]


static func _open(path: String, character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _of(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == script)


static func _place(p: Player, at: Vector2i, ysp := 0, rolling := false) -> void:
	p.set_pixel_position(at.x, at.y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = rolling
	p.spindash = false
	p.invincible = false
	p.hurt = false
	p.invulnerable_time = 0
	p.dead = false
	p.underwater = false
	p.xsp = 0
	p.gsp = 0
	p.ysp = ysp
	p.rings = 10


func test_cada_archivo_toma_sus_objetos() -> Variant:
	var errors := ""
	var want := {
		ACT_1: {SAWFLY: 4, FLYBOT: 7, WORM: 7},
		ACT_2: {SAWFLY: 6, FLYBOT: 8, WORM: 6},
	}
	for path: String in want:
		var scene := _open(path)
		if scene == null:
			return "%s no carga" % path
		var level: Level = scene.level
		for script: Script in want[path]:
			var got := _of(level, script).size()
			if got != want[path][script]:
				errors += "%s %s: %d (esperado %d); " % [path.get_file(),
					script.resource_path.get_file(), got, want[path][script]]
		for e: Dictionary in level.inert_objects:
			if str(e["object"]) in CLAIMED_NAMES:
				errors += "%s: %s sigue inerte; " % [path.get_file(), e["object"]]
		for w: ZoneObject in _of(level, WORM):
			if not w.has_left_stop or not w.has_right_stop:
				errors += "%s worm %d sin topes; " % [path.get_file(), w.id]
		var sf: ZoneObject = _of(level, SAWFLY)[0]
		var parts: Array = sf.visible_parts()
		if parts.size() != 2 or int(parts[0].get("handle", -1)) != C.SAWFLY_TINYSAW_HANDLE \
				or int(parts[1].get("id", -1)) != sf.id:
			errors += "%s sawfly parts=%s; " % [path.get_file(), str(parts)]
		_close(scene)
	return true if errors == "" else errors


func test_sawfly_movimiento_picado_y_reinicio() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var sf: ZoneObject = _of(level, SAWFLY)[0]
	var errors := ""
	sf.loaded = true
	# Lejos: no persigue, oscila en Y con cos(E) * 3 y E += 3.
	_place(p, Vector2i(sf.spawn_x + 400, sf.spawn_y))
	sf.step(level)
	if sf.chasing or sf.vel_x != 0.0 or sf.sway_angle != 3 or sf.y != sf.spawn_y + 3:
		errors += "lejos: chasing=%s vx=%s E=%d y=%d; " % [sf.chasing, sf.vel_x, sf.sway_angle, sf.y]
	# Dentro de +-230 X / +-130 Y a la derecha: acelera +0,05 hasta 1,5.
	_place(p, Vector2i(sf.spawn_x + 150, sf.spawn_y))
	sf.step(level)
	if not sf.chasing or not is_equal_approx(sf.vel_x, 0.05) or sf.facing_left:
		errors += "persigue der: chasing=%s vx=%s left=%s; " % [sf.chasing, sf.vel_x, sf.facing_left]
	for i in 35:
		_place(p, Vector2i(sf.x + 150, sf.y))
		sf.step(level)
	if not is_equal_approx(sf.vel_x, 1.5):
		errors += "tope vx=%s; " % sf.vel_x
	# A la izquierda: frena y pasa a negativo hasta -1,5 mirando a la izquierda.
	for i in 65:
		_place(p, Vector2i(sf.x - 150, sf.y))
		sf.step(level)
	if not is_equal_approx(sf.vel_x, -1.5) or not sf.facing_left:
		errors += "tope izq vx=%s left=%s; " % [sf.vel_x, sf.facing_left]
	# Picado: jugador vivo debajo (y < py - 32) y |dx| < 48 -> G += 0,5.
	_place(p, Vector2i(sf.x, sf.y + 60))
	sf.step(level)
	sf.step(level)
	if not is_equal_approx(sf.dive_y, 1.0):
		errors += "picado G=%s; " % sf.dive_y
	# Jugador muerto: G -= 0,5.
	p.dead = true
	sf.step(level)
	if not is_equal_approx(sf.dive_y, 0.5):
		errors += "repliegue G=%s; " % sf.dive_y
	# Reinicio al reaparecer.
	sf.reset_spawn()
	if sf.x != sf.spawn_x or sf.y != sf.spawn_y or sf.vel_x != 0.0 or sf.dive_y != 0.0 or sf.sway_angle != 0:
		errors += "reset: pos=(%d,%d) vx=%s G=%s E=%d; " % [sf.x, sf.y, sf.vel_x, sf.dive_y, sf.sway_angle]
	_close(scene)
	return true if errors == "" else errors


func test_sawfly_contacto_sierra_y_personajes() -> Variant:
	var errors := ""
	# Sonic: cuerpo sin ataque daña; sierra daña aunque ataque; ataque arriba mata con rebote (+2 bajo agua).
	var scene := _open(ACT_1, "sonic")
	var level: Level = scene.level
	var p: Player = scene.player
	var sf: ZoneObject = _of(level, SAWFLY)[0]
	var sounds: Array = []
	var effects: Array = []
	level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	sf.effect_requested.connect(func(n: String, _pos: Vector2i) -> void: effects.append(n))
	sf.loaded = true
	# Sin ataque en parte superior -> daña.
	_place(p, Vector2i(sf.x, sf.y - 25), 0, false)
	sf.step(level)
	if not p.hurt or sf.dead:
		errors += "sonic sin ataque: hurt=%s dead=%s; " % [p.hurt, sf.dead]
	# Atacando contra tinysaw (abajo) -> daña y no mata.
	sf.reset_spawn()
	sf.loaded = true
	_place(p, Vector2i(sf.x, sf.y + 20), -0x200, true)
	sf.step(level)
	if not p.hurt or sf.dead:
		errors += "sonic contra sierra: hurt=%s dead=%s; " % [p.hurt, sf.dead]
	# Atacando arriba (sin tocar tinysaw) -> mata y rebota min(-vy, -5).
	sf.reset_spawn()
	sf.loaded = true
	_place(p, Vector2i(sf.x, sf.y - 28), 0x200, true)
	sf.step(level)
	if not sf.dead or p.ysp != C.BADNIK_BOUNCE_MIN_Y or p.chain_bonus != 1 \
			or not (ObjectSampleNames.BADNIK_DESTROY in sounds) or not ("Effects_Explosion01" in effects):
		errors += "sonic mata arriba: dead=%s ysp=%d chain=%d sounds=%s fx=%s; " % [
			sf.dead, p.ysp, p.chain_bonus, str(sounds), str(effects)]
	# Muerto no revive con mark_obj_gone, sí con reset_spawn.
	sf.mark_obj_gone(sf.spawn_x + 2000)
	sf.mark_obj_gone(sf.spawn_x)
	if not sf.dead or sf.loaded:
		errors += "revive en mark_obj_gone; "
	sf.reset_spawn()
	sf.loaded = true
	# Bajo el agua: rebote +2 px/tick (-$300).
	_place(p, Vector2i(sf.x, sf.y - 28), 0x200, true)
	p.underwater = true
	sf.step(level)
	if not sf.dead or p.ysp != C.BADNIK_BOUNCE_MIN_Y + C.BADNIK_UW_BOUNCE_ADD:
		errors += "rebote agua: dead=%s ysp=%d; " % [sf.dead, p.ysp]
	_close(scene)
	# Tails volando desde abajo: no tiene evento de hélices -> no mata, sierra lo daña.
	var scene_t := _open(ACT_1, "tails")
	var pt: Player = scene_t.player
	var sft: ZoneObject = _of(scene_t.level, SAWFLY)[0]
	sft.loaded = true
	_place(pt, Vector2i(sft.x, sft.y + 20), -0x100, false)
	pt.character.flight.active = true
	sft.step(scene_t.level)
	if sft.dead or not pt.hurt:
		errors += "tails helices en sawfly: dead=%s hurt=%s; " % [sft.dead, pt.hurt]
	_close(scene_t)
	# Knuckles planeando contra la parte alta: mata.
	var scene_k := _open(ACT_1, "knuckles")
	var pk: Player = scene_k.player
	var sfk: ZoneObject = _of(scene_k.level, SAWFLY)[0]
	sfk.loaded = true
	_place(pk, Vector2i(sfk.x, sfk.y - 28), 0, false)
	pk.character.glide.state = KnucklesGlide.State.GLIDE
	sfk.step(scene_k.level)
	if not sfk.dead or pk.hurt:
		errors += "knuckles planeo sawfly: dead=%s hurt=%s; " % [sfk.dead, pk.hurt]
	_close(scene_k)
	return true if errors == "" else errors


func test_flybot_movimiento_capas_agua_y_reinicio() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var fb: ZoneObject = _of(level, FLYBOT)[0]
	var errors := ""
	fb.loaded = true
	# Lejos: parado en capa 2 (capa 3 de Fusion).
	_place(p, Vector2i(fb.spawn_x + 400, fb.spawn_y))
	fb.step(level)
	if fb.moving or fb.speed_level != 0 or fb.layer != C.FLYBOT_LAYER_FRONT:
		errors += "lejos: moving=%s spd=%d layer=%d; " % [fb.moving, fb.speed_level, fb.layer]
	var parts: Array = fb.visible_parts()
	if int(parts[0].get("handle", -1)) != C.FLYBOT_HANDLE_ACT_1 or int(parts[0].get("layer", -1)) != 2:
		errors += "parts A1=%s; " % str(parts)
	# Despierta en +-170 X / +-130 Y y acelera cada 2 ticks hasta 13.
	_place(p, Vector2i(fb.spawn_x + 120, fb.spawn_y))
	fb.step(level)
	if not fb.moving or fb.speed_level != 1:
		errors += "despierta: moving=%s spd=%d; " % [fb.moving, fb.speed_level]
	fb.step(level)
	if fb.speed_level != 2:
		errors += "acelera tick 2: spd=%d; " % fb.speed_level
	for i in 30:
		_place(p, Vector2i(fb.x + 120, fb.y))
		fb.step(level)
	if fb.speed_level != C.FLYBOT_SPEED_MAX:
		errors += "tope aire: spd=%d; " % fb.speed_level
	# Reapuntado: tras avanzar hasta superar 40 + L, reinicia K y apunta a la izquierda.
	var prev_k: int = fb.retarget_k
	var retargeted := false
	for i in 80:
		_place(p, Vector2i(fb.x - 100, fb.y))
		fb.step(level)
		if fb.retarget_k == 0:
			retargeted = true
			break
	if not retargeted or not fb.facing_left or prev_k < 0:
		errors += "reapunta: ok=%s left=%s; " % [retargeted, fb.facing_left]
	# Bajo el agua: tope de velocidad 6.
	level.water_level.level_y = fb.y - 10
	_place(p, Vector2i(fb.x - 100, fb.y))
	fb.step(level)
	if fb.speed_level != C.FLYBOT_UW_SPEED_MAX:
		errors += "tope agua: spd=%d; " % fb.speed_level
	# Capa dinámica: dentro de +-32 pasa a capa 1; fuera vuelve a 2.
	_place(p, Vector2i(fb.x + 10, fb.y + 10))
	fb.step(level)
	if fb.layer != C.FLYBOT_LAYER_NEAR:
		errors += "capa cerca=%d; " % fb.layer
	_place(p, Vector2i(fb.x + 60, fb.y))
	fb.step(level)
	if fb.layer != C.FLYBOT_LAYER_FRONT:
		errors += "capa lejos=%d; " % fb.layer
	# Sale de +-180 X -> se detiene.
	_place(p, Vector2i(fb.x + 200, fb.y))
	fb.step(level)
	if fb.moving or fb.speed_level != 0:
		errors += "duerme: moving=%s spd=%d; " % [fb.moving, fb.speed_level]
	# Reinicio.
	fb.reset_spawn()
	if fb.x != fb.spawn_x or fb.y != fb.spawn_y or fb.moving or fb.retarget_k != 0:
		errors += "reset flybot; "
	_close(scene)
	return true if errors == "" else errors


func test_flybot_contacto_con_sonic_tails_y_knuckles() -> Variant:
	var errors := ""
	# Sonic: sin ataque daña; atacando mata con rebote.
	var scene := _open(ACT_1, "sonic")
	var p: Player = scene.player
	var fb: ZoneObject = _of(scene.level, FLYBOT)[0]
	fb.loaded = true
	_place(p, Vector2i(fb.x, fb.y), 0, false)
	fb.step(scene.level)
	if not p.hurt or fb.dead:
		errors += "sonic sin ataque: hurt=%s dead=%s; " % [p.hurt, fb.dead]
	fb.reset_spawn()
	fb.loaded = true
	_place(p, Vector2i(fb.x, fb.y), 0x100, true)
	fb.step(scene.level)
	if not fb.dead or p.ysp != C.BADNIK_BOUNCE_MIN_Y or p.chain_bonus != 1:
		errors += "sonic mata: dead=%s ysp=%d chain=%d; " % [fb.dead, p.ysp, p.chain_bonus]
	_close(scene)
	# Tails volando debajo: hélices matan y fijan vy = 3 ($300).
	var scene_t := _open(ACT_1, "tails")
	var pt: Player = scene_t.player
	var fbt: ZoneObject = _of(scene_t.level, FLYBOT)[0]
	fbt.loaded = true
	_place(pt, Vector2i(fbt.x, fbt.y + 18), -0x200, false)
	pt.character.flight.active = true
	fbt.step(scene_t.level)
	if not fbt.dead or pt.ysp != C.FLYBOT_PROPELLER_YSP or pt.hurt:
		errors += "tails helices flybot: dead=%s ysp=%d hurt=%s; " % [fbt.dead, pt.ysp, pt.hurt]
	_close(scene_t)
	# Knuckles planeando: mata.
	var scene_k := _open(ACT_1, "knuckles")
	var pk: Player = scene_k.player
	var fbk: ZoneObject = _of(scene_k.level, FLYBOT)[0]
	fbk.loaded = true
	_place(pk, Vector2i(fbk.x, fbk.y), 0, false)
	pk.character.glide.state = KnucklesGlide.State.GLIDE
	fbk.step(scene_k.level)
	if not fbk.dead or pk.hurt:
		errors += "knuckles flybot: dead=%s hurt=%s; " % [fbk.dead, pk.hurt]
	_close(scene_k)
	return true if errors == "" else errors


func test_worm_patrulla_chispas_y_contacto() -> Variant:
	var scene := _open(ACT_1, "sonic")
	var level: Level = scene.level
	var p: Player = scene.player
	var w: ZoneObject = _of(level, WORM)[0]
	var errors := ""
	w.loaded = true
	# Patrulla: quieto con frame <= 10, avanza +0,75 con frame > 10.
	_place(p, Vector2i(w.spawn_x + 500, w.spawn_y))
	w.step(level)
	if w.pos_x != float(w.spawn_x):
		errors += "mueve en frame %d; " % w.anim_frame
	var moved := false
	for i in 60:
		w.step(level)
		if w.pos_x > float(w.spawn_x):
			moved = true
			break
	if not moved:
		errors += "no avanza al pasar frame 10; "
	# Giro en topes derecho e izquierdo.
	w.pos_x = float(w.right_stop.position.x - 10)
	w.x = int(w.pos_x)
	w.dir_b = 0
	w.step(level)
	if w.dir_b != 1:
		errors += "no gira en tope derecho; "
	w.pos_x = float(w.left_stop.end.x + 10)
	w.x = int(w.pos_x)
	w.step(level)
	if w.dir_b != 0:
		errors += "no gira en tope izquierdo; "
	# Ataque de chispas: carga C > 160 y frame >= 16 -> sparking, 2 pasadas, chispas suben y dañan.
	w.reset_spawn()
	w.loaded = true
	w.charge_c = 160
	w.anim_frame = 16
	_place(p, Vector2i(w.x + 100, w.y))
	w.step(level)
	if not w.sparking or w.anim != C.WORM_ANIM_SPARK or w.attack_d != 1:
		errors += "inicio chispas: spark=%s anim=%d D=%d; " % [w.sparking, w.anim, w.attack_d]
	var saw_glow := false
	var saw_second_pass := false
	for i in 160:
		w.step(level)
		if not w.glows.is_empty():
			saw_glow = true
		if w.pass_e == 1:
			saw_second_pass = true
		if saw_second_pass and not w.sparking:
			break
	if not saw_glow or not saw_second_pass or w.sparking or w.anim != C.WORM_ANIM_CRAWL or w.charge_c != 0:
		errors += "ciclo chispas: glow=%s pass2=%s spark=%s anim=%d C=%d; " % [
			saw_glow, saw_second_pass, w.sparking, w.anim, w.charge_c]
	# Chispa daña incluso atacando (rolling).
	w.glows.append({"key": "test_g", "x": w.x, "y": w.y - 20, "frame": 0, "acc": 0})
	_place(p, Vector2i(w.x, w.y - 20), 0, true)
	w.step(level)
	if not p.hurt or w.dead:
		errors += "chispa no dana atacando: hurt=%s dead=%s; " % [p.hurt, w.dead]
	# Cuerpo bajo el agua: mata sin ajuste +2 px/tick (-$500 exacto).
	w.reset_spawn()
	w.loaded = true
	_place(p, Vector2i(w.x, w.y), 0x200, true)
	p.underwater = true
	w.step(level)
	if not w.dead or p.ysp != C.BADNIK_BOUNCE_MIN_Y:
		errors += "worm mata bajo agua: dead=%s ysp=%d; " % [w.dead, p.ysp]
	# Reinicio al reaparecer.
	w.reset_spawn()
	if w.dead or not w.active or not w.glows.is_empty() or w.x != w.spawn_x:
		errors += "reset worm; "
	_close(scene)
	return true if errors == "" else errors
