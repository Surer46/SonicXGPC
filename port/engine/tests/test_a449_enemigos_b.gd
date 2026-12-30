extends RefCounted
## A449: badniks de Wood Works: mono (`monkeypos`), pez saltarín (`FishSpawn` /
## `Active object 28`) y pez nadador (`Active object 29`), en los actos reales.

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const MONKEY := preload("res://levels/wood_works/common/objects/monkey.gd")
const JFISH := preload("res://levels/wood_works/common/objects/jumping_fish.gd")
const SFISH := preload("res://levels/wood_works/common/objects/swimming_fish.gd")
const C = preload("res://engine/physics_constants.gd")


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


static func _place_and_focus(level: Level, p: Player, at: Vector2i) -> void:
	p.set_pixel_position(at.x, at.y)
	p.xsp = 0
	p.ysp = 0
	p.grounded = false
	p.rolling = false
	p.spindash = false
	p.invincible = false
	p.hurt = false
	p.invulnerable_time = 0
	p.dead = false
	p.gone = false
	p.rings = 10
	level.camera.reset_to_target()


static func test_reclamo_actos_reales() -> Variant:
	var s1 := _open(ACT_1)
	if s1 == null:
		return "no abrió Acto 1"
	var lv1: Level = s1.level
	var mk1 := _of(lv1, MONKEY).size()
	var jf1 := _of(lv1, JFISH).size()
	var sf1 := _of(lv1, SFISH).size()
	_close(s1)
	if mk1 != 9 or jf1 != 4 or sf1 != 5:
		return "Acto 1 conteo inesperado: monkey=%d jfish=%d sfish=%d (esperado 9/4/5)" % [mk1, jf1, sf1]

	var s2 := _open(ACT_2)
	if s2 == null:
		return "no abrió Acto 2"
	var lv2: Level = s2.level
	var mk2 := _of(lv2, MONKEY).size()
	var jf2 := _of(lv2, JFISH).size()
	var sf2 := _of(lv2, SFISH).size()
	_close(s2)
	if mk2 != 6 or jf2 != 2 or sf2 != 0:
		return "Acto 2 conteo inesperado: monkey=%d jfish=%d sfish=%d (esperado 6/2/0)" % [mk2, jf2, sf2]
	return true


static func test_mono_movimiento_y_estiramiento() -> Variant:
	var s := _open(ACT_1)
	if s == null:
		return "no abrió Acto 1"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var mk: ZoneObject = _of(lv, MONKEY)[0]
	mk.loaded = true
	mk.reset_spawn()
	# Sobre el agua: fase +2/tick.
	_place_and_focus(lv, p, Vector2i(mk.x, mk.y))
	mk.step(lv)
	var err := ""
	if mk.phase_deg != 2:
		err = "fase en aire=%d (esperado 2)" % mk.phase_deg
	elif mk.facing != ZoneObject.DIR_LEFT:
		err = "orientación con fase=2 debe ser izq."
	var theta := cos(deg_to_rad(2.0)) * C.MONKEY_SWING_MAX_DEG
	var want_bx := roundi(float(mk.x) + sin(deg_to_rad(theta)) * C.MONKEY_BODY_RADIUS)
	var want_by := roundi(float(mk.y) + cos(deg_to_rad(theta)) * C.MONKEY_BODY_RADIUS)
	if err == "" and (mk.body_x != want_bx or mk.body_y != want_by):
		err = "cuerpo=(%d,%d) esperado=(%d,%d)" % [mk.body_x, mk.body_y, want_bx, want_by]
	if err == "" and mk.visible_parts().size() != 8:
		err = "piezas visibles=%d (esperado 8: pivote+6 brazos+cuerpo)" % mk.visible_parts().size()
	# Estiramiento tras 80 ticks cerca.
	for _i in 80:
		mk.step(lv)
	if err == "" and not is_equal_approx(mk.stretch, 1.05):
		err = "stretch=%f tras 81 ticks cerca (esperado 1.05)" % mk.stretch
	# Al salir de +-90 X, retrae.
	_place_and_focus(lv, p, Vector2i(mk.x + 150, mk.y))
	mk.step(lv)
	if err == "" and not is_equal_approx(mk.stretch, 1.0):
		err = "stretch=%f al alejarse (esperado 1.0)" % mk.stretch
	# Bajo el agua: fase +1/tick.
	var saved_water := lv.water_level.level_y
	lv.water_level.level_y = mk.y - 10
	var prev_phase: int = mk.phase_deg
	mk.step(lv)
	lv.water_level.level_y = saved_water
	if err == "" and mk.phase_deg != (prev_phase + 1) % 360:
		err = "fase bajo agua=%d previo=%d" % [mk.phase_deg, prev_phase]
	_close(s)
	return true if err == "" else err


static func test_mono_contacto_y_reinicio() -> Variant:
	var s := _open(ACT_1)
	if s == null:
		return "no abrió Acto 1"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var mk: ZoneObject = _of(lv, MONKEY)[0]
	mk.loaded = true
	mk.reset_spawn()
	var effects: Array = []
	mk.effect_requested.connect(func(n: String, _at: Vector2i) -> void: effects.append(n))

	# Sin ataque: daña.
	_place_and_focus(lv, p, Vector2i(mk.x, mk.y))
	mk.step(lv)
	_place_and_focus(lv, p, Vector2i(mk.body_x, mk.body_y))
	mk.step(lv)
	var err := ""
	if not p.hurt:
		err = "mono no dañó al jugador sin atacar"

	# Atacando (rodando): destruye, rebota, 6 restos, efecto y cadena.
	mk.reset_spawn()
	_place_and_focus(lv, p, Vector2i(mk.x, mk.y))
	mk.step(lv)
	_place_and_focus(lv, p, Vector2i(mk.body_x, mk.body_y))
	p.rolling = true
	p.ysp = 0x200
	p.chain_bonus = 0
	effects.clear()
	mk.step(lv)
	if err == "" and not mk.dead:
		err = "mono no murió al atacarlo rodando"
	elif err == "" and p.ysp != C.BADNIK_BOUNCE_MIN_Y:
		err = "rebote=%d esperado=%d" % [p.ysp, C.BADNIK_BOUNCE_MIN_Y]
	elif err == "" and p.chain_bonus != 1:
		err = "chain_bonus=%d esperado=1" % p.chain_bonus
	elif err == "" and effects.size() != 1:
		err = "efectos=%s esperado 1 explosión" % str(effects)
	elif err == "" and mk.visible_parts().filter(func(pt: Dictionary) -> bool: return str(pt["key"]).begins_with("mk_deb_")).size() != 6:
		err = "restos=%d esperado=6" % mk.visible_parts().filter(func(pt: Dictionary) -> bool: return str(pt["key"]).begins_with("mk_deb_")).size()
	elif err == "" and mk.visible_parts().filter(func(pt: Dictionary) -> bool: return str(pt["key"]).begins_with("mk_body_") and bool(pt["shown"])).size() != 0:
		err = "cuerpo del mono debe ocultarse al morir"

	# Reinicio.
	mk.reset_spawn()
	if err == "" and (mk.dead or mk.phase_deg != 0 or mk.stretch != 1.0):
		err = "reset_spawn no restauró mono"
	_close(s)
	return true if err == "" else err


static func test_mono_tails_helices() -> Variant:
	var s := _open(ACT_1, "tails")
	if s == null:
		return "no abrió Acto 1 con Tails"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var mk: ZoneObject = _of(lv, MONKEY)[0]
	mk.loaded = true
	mk.reset_spawn()
	_place_and_focus(lv, p, Vector2i(mk.x, mk.y))
	mk.step(lv)
	_place_and_focus(lv, p, Vector2i(mk.body_x, mk.body_y + 18))
	var tm: TailsMoves = p.character as TailsMoves
	tm.flight.active = true
	p.underwater = false
	mk.step(lv)
	var err := ""
	if not mk.dead:
		err = "hélices de Tails no mataron al mono"
	elif p.ysp != C.BADNIK_TAILS_BOUNCE_Y:
		err = "rebote Tails=%d esperado=%d" % [p.ysp, C.BADNIK_TAILS_BOUNCE_Y]
	_close(s)
	return true if err == "" else err


static func test_pez_saltarin_ciclo_y_contacto() -> Variant:
	var s := _open(ACT_1)
	if s == null:
		return "no abrió Acto 1"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var jf: ZoneObject = _of(lv, JFISH)[0]
	jf.loaded = true
	jf.reset_spawn()
	var err := ""
	if bool(jf.visible_parts()[0]["shown"]):
		err = "FishSpawn debe estar oculto"
	# 99 ticks no crea pez; tick 100 sí.
	_place_and_focus(lv, p, Vector2i(jf.x, jf.y))
	for _i in 99:
		jf.step(lv)
	if err == "" and not jf.fishes.is_empty():
		err = "creó pez antes del tick 100"
	jf.step(lv)
	if err == "" and jf.fishes.size() != 1:
		err = "no creó pez en tick 100"
	elif err == "" and not is_equal_approx(float(jf.fishes[0]["vy"]), -8.8):
		err = "vy en tick 100=%f esperado=-8.8" % float(jf.fishes[0]["vy"])
	# Tick siguiente: vy = -8.6.
	_place_and_focus(lv, p, Vector2i(jf.x + 150, jf.y))
	jf.step(lv)
	if err == "" and not is_equal_approx(float(jf.fishes[0]["vy"]), -8.6):
		err = "vy en tick 101=%f esperado=-8.6" % float(jf.fishes[0]["vy"])
	# Esperar hasta que empiece a girar (vy >= -2).
	for _i in 40:
		if jf.fishes.is_empty():
			break
		jf.step(lv)
	if err == "" and (jf.fishes.is_empty() or float(jf.fishes[0]["angle"]) >= 0.0):
		err = "pez saltarín no giró en el ápice"
	# Contacto rodando: mata el pez y desactiva el generador.
	var fx := int(jf.fishes[0]["x"])
	var fy := int(jf.fishes[0]["y"])
	_place_and_focus(lv, p, Vector2i(fx, fy))
	p.rolling = true
	p.ysp = 0x100
	jf.step(lv)
	if err == "" and jf.spawner_alive:
		err = "matar pez no desactivó FishSpawn"
	elif err == "" and p.ysp != C.BADNIK_BOUNCE_MIN_Y:
		err = "rebote pez saltarín=%d esperado=%d" % [p.ysp, C.BADNIK_BOUNCE_MIN_Y]
	# Reinicio.
	jf.reset_spawn()
	if err == "" and (not jf.spawner_alive or jf.spawn_timer != 0 or not jf.fishes.is_empty()):
		err = "reset_spawn no restauró FishSpawn"
	_close(s)
	return true if err == "" else err


static func test_pez_saltarin_tails_detiene_generador_a2() -> Variant:
	var s := _open(ACT_2, "tails")
	if s == null:
		return "no abrió Acto 2 con Tails"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var spawners := _of(lv, JFISH)
	if spawners.size() != 2:
		_close(s)
		return "A2 FishSpawn=%d esperado=2 (sin plantilla y < 0)" % spawners.size()
	for sp: ZoneObject in spawners:
		if sp.spawn_y < 0:
			_close(s)
			return "A2 FishSpawn incluyó plantilla fuera del mapa en y=%d" % sp.spawn_y
	var jf: ZoneObject = spawners[1]
	jf.loaded = true
	jf.reset_spawn()
	_place_and_focus(lv, p, Vector2i(jf.x, jf.y))
	for _i in 100:
		jf.step(lv)
	var err := ""
	if jf.fishes.size() != 1:
		err = "A2 FishSpawn no creó pez"
	else:
		var fx := int(jf.fishes[0]["x"])
		var fy := int(jf.fishes[0]["y"])
		_place_and_focus(lv, p, Vector2i(fx, fy + 18))
		(p.character as TailsMoves).flight.active = true
		p.underwater = false
		jf.step(lv)
		if jf.spawner_alive:
			err = "A2: hélices de Tails debían detener FishSpawn"
		elif p.ysp != C.BADNIK_TAILS_BOUNCE_Y:
			err = "A2: rebote Tails=%d esperado=%d" % [p.ysp, C.BADNIK_TAILS_BOUNCE_Y]
	_close(s)
	return true if err == "" else err


static func test_pez_nadador_patrulla_alerta_y_burbujas() -> Variant:
	var s := _open(ACT_1)
	if s == null:
		return "no abrió Acto 1"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var sf: ZoneObject = _of(lv, SFISH)[0]
	sf.loaded = true
	sf.reset_spawn()
	# Lejos del jugador: patrulla sin alerta.
	_place_and_focus(lv, p, Vector2i(sf.x + 500, sf.y))
	sf.step(lv)
	var err := ""
	if sf.alert:
		err = "pez nadador no debe alertarse lejos"
	elif sf.facing != ZoneObject.DIR_LEFT:
		err = "orientación con orbit_deg=1 debe ser izq."
	# Cerca (+-60 X, +-80 Y): activa alerta, acelera, aumenta amplitud y saca burbujas.
	_place_and_focus(lv, p, Vector2i(sf.x + 10, sf.y + 20))
	for _i in 10:
		sf.step(lv)
	if err == "" and not sf.alert:
		err = "pez nadador no se alertó cerca"
	elif err == "" and sf.amp_x <= C.SWIMMING_FISH_AMP_INIT:
		err = "amp_x no subió en alerta"
	elif err == "" and sf.speed_deg <= C.SWIMMING_FISH_SPEED_INIT:
		err = "speed_deg no subió en alerta"
	elif err == "" and sf.bubbles.is_empty():
		err = "no creó burbujas en alerta"
	# Sin ataque: daña.
	_place_and_focus(lv, p, Vector2i(sf.x, sf.y))
	sf.step(lv)
	if err == "" and not p.hurt:
		err = "pez nadador no dañó al jugador"
	# Atacando bajo agua: rebote incluye + H * 2.
	_place_and_focus(lv, p, Vector2i(sf.x, sf.y))
	p.rolling = true
	p.ysp = 0
	p.underwater = true
	sf.step(lv)
	if err == "" and not sf.dead:
		err = "pez nadador no murió rodando"
	elif err == "" and p.ysp != C.BADNIK_BOUNCE_MIN_Y + C.BADNIK_WATER_BOUNCE_ADD:
		err = "rebote bajo agua=%d esperado=%d" % [p.ysp, C.BADNIK_BOUNCE_MIN_Y + C.BADNIK_WATER_BOUNCE_ADD]
	# Reinicio.
	sf.reset_spawn()
	if err == "" and (sf.dead or sf.alert or not sf.bubbles.is_empty() or sf.amp_x != C.SWIMMING_FISH_AMP_INIT):
		err = "reset_spawn no restauró pez nadador"
	_close(s)
	return true if err == "" else err
