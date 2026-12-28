extends RefCounted
## A452: Fang del Acto 2 de Wood Works (torreta eléctrica, solo Knuckles).
## Guía: docs/eventos/wood-works-jefes.md §8.

const C := preload("res://engine/physics_constants.gd")
const A429 := preload("res://engine/tests/test_a429_wood_works.gd")
const BOSS := preload("res://levels/wood_works/act_2/boss/fang_turret.gd")
const BODY := Vector2i(10712, 679)
const CORE := Vector2i(10601, 562)
const PIECES := ["Active 98", "Active 99", "Active 61", "Active 100", "Active 101",
	"Active 103", "Active object 30", "Active object 32", "Active object 33",
	"Active object 34", "Active object 35", "fangescape"]


static func _boss_of(lv: Level) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == BOSS:
			return b
	return null


## Acto 2 con Knuckles y el jugador lejos de todas las cajas: {scene, lv, boss, p,
## sounds, music}. Con `fighting`, ya pasada la entrada y la cámara en la arena.
static func _open(fighting := true, decor := false) -> Dictionary:
	var scene: Node2D
	if decor:
		var previous := MenuRoutes.launched_character_id
		MenuRoutes.launched_character_id = "knuckles"
		scene = (load(A429.ACT_2) as PackedScene).instantiate()
		scene.setup(A429.VIEW, true, InputSource.new())
		MenuRoutes.launched_character_id = previous
	else:
		scene = A429._open(A429.ACT_2, "knuckles")
	var lv: Level = scene.level
	var boss := _boss_of(lv)
	var p: Player = scene.player
	var sounds: Array = []
	var music: Array = []
	boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	boss.music_requested.connect(
		func(a: String, n: String, v: int) -> void: music.append([a, n, v]))
	# La vista de la arena: ahí se fija la cámara al empezar la pelea.
	_place(p, 10560, 700)
	lv.camera.reset_to_target()
	if fighting:
		boss.set("entry_started", true)
		boss.set("stop_reached", true)
		boss.set("fight_on", true)
		boss.set("lead", p)
		boss.step(lv)
		boss.set("phase_extra", 0)
		boss.set("phase_ticks", 0)
		boss.set("orbit2", 0)
		boss.set("core_goal", CORE.x)
	return {"scene": scene, "lv": lv, "boss": boss, "p": p, "sounds": sounds, "music": music}


static func _place(p: Player, px: int, py: int) -> void:
	p.set_pixel_position(px, py)
	p.grounded = false
	p.rolling = false
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 20
	p.shield = PlayerHealth.SHIELD_NONE
	p.xsp = 0
	p.ysp = 0x200
	p.gsp = 0


func test_solo_knuckles_tiene_jefe_y_nadie_ve_piezas_sueltas() -> Variant:
	var errors := ""
	for character: String in ["sonic", "tails", "knuckles"]:
		var scene := A429._open(A429.ACT_2, character)
		if scene == null:
			return "no carga con %s" % character
		var lv: Level = scene.level
		var count := lv.bosses.filter(
			func(b: BossActor) -> bool: return b.get_script() == BOSS).size()
		var loose := lv.inert_objects.filter(func(e: Dictionary) -> bool:
			return str(e["object"]) in PIECES and int(e["y"]) > 0).size()
		var floor_kept := lv.inert_objects.any(
			func(e: Dictionary) -> bool: return str(e["object"]) == "Active 102")
		var want := 1 if character == "knuckles" else 0
		if count != want or loose != 0 or not floor_kept:
			errors += "%s: jefes %d, piezas sueltas %d, Active 102 %s; " % [
				character, count, loose, floor_kept]
		if count == 1:
			var boss := _boss_of(lv)
			var got := [Vector2i(boss.x, boss.y), boss.get("hits_left"),
				Vector2i(boss.get("core_x"), boss.get("core_y"))]
			if got != [BODY, 8, CORE]:
				errors += "cuerpo, golpes, torreta = %s; " % [got]
		A429._close(scene)
	return true if errors == "" else errors


func test_entrada_quita_el_control_camina_a_008_y_funde_la_musica() -> Variant:
	var s := _open(false)
	var lv: Level = s["lv"]
	var boss: BossActor = s["boss"]
	var p: Player = s["p"]
	var start: Rect2i = lv.triggers.rect_of(C.FANG_TRIGGER_START)
	_place(p, start.position.x + 4, start.end.y - 40)
	p.grounded = true
	p.ysp = 0
	boss.step(lv)
	var locked := p.control_locked
	var speeds: Array = [p.gsp]
	for i in 2:
		boss.step(lv)
		speeds.append(p.gsp)
	# Sigue hasta `fangboss` y se frena.
	for i in 400:
		if boss.get("fight_on"):
			break
		p.set_pixel_position(mini(p.pixel_x() + 2, 10625), p.pixel_y())
		boss.step(lv)
	var fighting: bool = boss.get("fight_on")
	var freed := not p.control_locked
	for i in 80:
		boss.step(lv)
	var music: Array = s["music"]
	var played := music.has(["play", "Fang Boss 1", 64])
	var faded := music.has(["channel_volume", "Wood Works Act 2", 0])
	A429._close(s["scene"])
	if not locked or speeds != [20, 40, 60]:
		return "control quitado %s, velocidades %s" % [locked, speeds]
	if not (fighting and freed and played and faded):
		return "pelea %s, control devuelto %s, música del jefe %s, fundido %s" % [
			fighting, freed, played, faded]
	return true


func test_torreta_rayos_y_satelites_tick_a_tick() -> Variant:
	var s := _open()
	var lv: Level = s["lv"]
	var boss: BossActor = s["boss"]
	var p: Player = s["p"]
	var sounds: Array = s["sounds"]
	_place(p, CORE.x + 100, 100)
	var errors := ""
	var on_at: Array = []
	var was_on := false
	var restart := -1
	for tick in range(1, 380):
		boss.step(lv)
		if tick == 1:
			var got := [boss.call("orbiter_position", 0), boss.call("orbiter_position", 1),
				boss.get("core_x"), boss.get("core_goal")]
			if got != [Vector2i(10739, 693), Vector2i(10702, 693), 10601, 10602]:
				errors += "tick 1 %s; " % [got]
		if tick == 10 and [boss.get("core_x"), boss.get("core_goal")] != [10610, 10611]:
			errors += "tick 10 torreta %s/%s; " % [boss.get("core_x"), boss.get("core_goal")]
		if tick == 119 and boss.get("core_goal") != CORE.x + 84:
			errors += "banda muerta: %s; " % boss.get("core_goal")
		if boss.get("rays_on") != was_on:
			was_on = boss.get("rays_on")
			on_at.append(tick)
		if restart < 0 and boss.get("phase_ticks") == 0:
			restart = tick
	if on_at != [202, 251]:
		errors += "rayos cambian en %s; " % [on_at]
	if restart != 371 or sounds.count("20lightning") != 1:
		errors += "reinicio %d, sonidos %d; " % [restart, sounds.count("20lightning")]
	A429._close(s["scene"])
	return true if errors == "" else errors


func test_contactos_y_golpes() -> Variant:
	var s := _open()
	var lv: Level = s["lv"]
	var boss: BossActor = s["boss"]
	var p: Player = s["p"]
	var errors := ""
	# Rayo de suelo: hiere salvo con escudo eléctrico, y solo encendido.
	for case: Array in [[true, PlayerHealth.SHIELD_NONE, true],
			[true, PlayerHealth.SHIELD_LIGHTNING, false], [false, PlayerHealth.SHIELD_NONE, false]]:
		_place(p, 10450, 732)
		p.shield = case[1]
		boss.set("phase_ticks", 210 if case[0] else 0)
		boss.set("spin2", C.FANG_TURRET_SPIN_MAX_2 if case[0] else C.FANG_TURRET_SPIN_MIN_2)
		boss.step(lv)
		if p.hurt != case[2]:
			errors += "rayo %s: herido=%s; " % [case, p.hurt]
	boss.set("spin2", C.FANG_TURRET_SPIN_MIN_2)
	boss.set("phase_ticks", 0)
	# `Active 61` hiere también rodando.
	_place(p, 10713, 725)
	p.rolling = true
	boss.step(lv)
	if not p.hurt or boss.get("hits_left") != 8:
		errors += "Active 61 rodando: herido=%s golpes=%s; " % [p.hurt, boss.get("hits_left")]
	# Tocar el cuerpo sin atacar hiere.
	_place(p, 10735, 620)
	boss.step(lv)
	if not p.hurt:
		errors += "el cuerpo no hiere; "
	# Atacando desde arriba: un golpe, rebote y 40 ticks sin otro.
	_place(p, BODY.x + 3, 606 - p.height_radius + 4)
	p.rolling = true
	boss.step(lv)
	var got := [boss.get("hits_left"), boss.get("invuln"), boss.get("anim"), p.ysp, p.hurt]
	if got != [7, 39, 1, -0x500, false]:
		errors += "golpe: golpes, espera, anim, vy, herido = %s; " % [got]
	# Antes de la pelea (A439) rebota sin quitar vida.
	boss.set("fight_on", false)
	boss.set("stop_reached", false)
	boss.set("invuln", 0)
	_place(p, BODY.x + 3, 606 - p.height_radius + 4)
	p.rolling = true
	boss.step(lv)
	if boss.get("hits_left") != 7 or p.ysp >= 0 or p.hurt:
		errors += "presentación: golpes %s vy %d; " % [boss.get("hits_left"), p.ysp]
	A429._close(s["scene"])
	return true if errors == "" else errors


func test_derrota_restos_huida_y_reaparicion() -> Variant:
	var s := _open()
	var lv: Level = s["lv"]
	var boss: BossActor = s["boss"]
	var p: Player = s["p"]
	var sounds: Array = s["sounds"]
	var effects: Array = []
	boss.effect_requested.connect(func(n: String, at: Vector2i) -> void: effects.append([n, at]))
	boss.set("hits_left", 0)
	var errors := ""
	for i in 79:
		boss.step(lv)
	if boss.get("flash_on") or not sounds.has("2c") or not p.control_locked:
		errors += "antes de J=80; "
	if not effects.has(["Effects_Explosion01", Vector2i(BODY.x, BODY.y - 25)]):
		errors += "explosión fuera de (0,-25); "
	boss.step(lv)
	if not boss.get("flash_on") or not s["music"].has(["stop", "Fang Boss 1", 0]):
		errors += "J=80 sin destello o sin parar la música; "
	for i in 40:
		boss.step(lv)
	var made: Array = boss.get("debris").map(func(d: Dictionary) -> int: return d["object"])
	if made != [9, 9, 9, 9, 9, 6, 10, 13, 13]:
		errors += "restos %s; " % [made]
	if boss.get("visible") or Vector2i(boss.escape_x, boss.escape_y) != Vector2i(BODY.x, 649):
		errors += "J=120: visible %s, huida %s; " % [
			boss.get("visible"), Vector2i(boss.escape_x, boss.escape_y)]
	var seen := {}
	for i in 600:
		boss.step(lv)
		for d: Dictionary in boss.get("debris"):
			seen[d["object"]] = true
			if d["object"] == 10 and d["vy_5"] < -10:
				errors = "bossmash 10 sube a %d/5; " % d["vy_5"]
	for object: int in [7, 8, 11, 12]:
		if not seen.has(object):
			errors += "no salió bossmash %d; " % object
	if not boss.get("consumed") or boss.escape_active or p.control_locked:
		errors += "fin: consumido %s, control %s; " % [boss.get("consumed"), p.control_locked]
	# Reaparición en plena pelea: todo como al cargar.
	boss.call("reset_fight", lv.camera)
	s["music"].clear()
	boss.set("entry_started", true)
	boss.set("level_volume", 10)
	boss.set("hits_left", 3)
	boss.set("core_goal", 10700)
	boss.set("rays_on", true)
	boss.on_player_respawn(p, lv)
	var got := [boss.get("hits_left"), boss.get("core_goal"), boss.get("rays_on"),
		boss.get("entry_started"), boss.get("visible"), boss.get("debris").size()]
	if got != [8, CORE.x, false, false, true, 0] \
			or not s["music"].has(["channel_volume", "Wood Works Act 2", 70]):
		errors += "reaparición %s, música %s; " % [got, s["music"]]
	A429._close(s["scene"])
	return true if errors == "" else errors


func test_la_escena_dibuja_la_maquina_los_rayos_y_la_huida() -> Variant:
	var s := _open(true, true)
	var scene: Node2D = s["scene"]
	var lv: Level = s["lv"]
	var boss: BossActor = s["boss"]
	boss.set("phase_ticks", 210)
	boss.set("spin2", C.FANG_TURRET_SPIN_MAX_2)
	boss.step(lv)
	scene.objects_view.tick()
	var errors := ""
	var drawn := ["body", "core", "spike", "ray0", "ray1", "ray2", "ray3", "ray4"]
	for key: String in drawn:
		var e: Variant = scene.objects_view._entries.get("fang_turret_" + key)
		if e == null or not e.shown or e.sprite.texture == null:
			errors += "no se ve %s; " % key
	_place(s["p"], 200, 1700)
	lv.camera.unlock()
	lv.camera.reset_to_target()
	boss.step(lv)
	if not boss.visible_parts().is_empty():
		errors += "lejos de la arena sigue entregando piezas; "
	A429._close(scene)
	return true if errors == "" else errors
