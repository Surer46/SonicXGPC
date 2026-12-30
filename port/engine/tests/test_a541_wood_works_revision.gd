extends RefCounted
## A541: pendientes de la revisión de Wood Works (A538).
## - Active 106 / Active 108 oscilan en X dentro de blades.gd (A2 #180-#181, #187-#188).
## - liftchamber genera polvo Effects_Dust01 al solapar Q98 sobre el agua (A2 #190-#191).
## - eggman_conveyor expone speed de la cinta y anim=1 en la cápsula (A2 #2346-#2347).
## - LevelSpriteLayer._advance respeta speed_override (0 pausa, >0 fija velocidad, -1 usa d.speed).

const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const BLADES := preload("res://levels/wood_works/common/objects/blades.gd")
const LIFT := preload("res://levels/wood_works/act_2/objects/lift_chamber.gd")
const BOSS := preload("res://levels/wood_works/act_2/boss/eggman_conveyor.gd")
const VIEW := Vector2i(427, 240)


static func _open_act2() -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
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


static func _find(level: Level, script: Script, obj_name: String) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script and o.object_name == obj_name:
			return o
	return null


static func _boss(level: Level) -> BossActor:
	for b: BossActor in level.bosses:
		if b.get_script() == BOSS:
			return b
	return null


func test_active_106_y_108_oscilan_horizontal_y_danan() -> Variant:
	var scene := _open_act2()
	if scene == null:
		return "no carga %s" % ACT_2
	var level: Level = scene.level
	var p: Player = scene.player
	var errors: Array[String] = []
	var b106 := _find(level, BLADES, "Active 106")
	var b108 := _find(level, BLADES, "Active 108")
	if b106 == null or b108 == null:
		_close(scene)
		return "faltan Active 106 o Active 108 en blades.gd"
	for e: Dictionary in level.inert_objects:
		if str(e["object"]) in ["Active 106", "Active 108"]:
			errors.append("%s sigue inerte" % e["object"])
	# Movimiento horizontal x = x0 ± cos(B) * 64, B = (B + 1) % 360.
	for t: int in range(1, 181):
		b106.step(level)
		b108.step(level)
		if t == 1:
			var want1 := roundi(cos(deg_to_rad(1.0)) * 64)
			if b106.x != b106.spawn_x + want1 or b106.y != b106.spawn_y:
				errors.append("106 t=1: (%d,%d) vs (%d,%d)" % [b106.x, b106.y, b106.spawn_x + want1, b106.spawn_y])
			if b108.x != b108.spawn_x - want1 or b108.y != b108.spawn_y:
				errors.append("108 t=1: (%d,%d) vs (%d,%d)" % [b108.x, b108.y, b108.spawn_x - want1, b108.spawn_y])
		elif t == 90:
			if b106.x != b106.spawn_x or b108.x != b108.spawn_x:
				errors.append("t=90 no cruza centro: %d / %d" % [b106.x - b106.spawn_x, b108.x - b108.spawn_x])
		elif t == 180:
			if b106.x != b106.spawn_x - 64 or b108.x != b108.spawn_x + 64:
				errors.append("t=180 extremo: %d / %d" % [b106.x - b106.spawn_x, b108.x - b108.spawn_x])
	# Lejos de la cámara no entrega dibujo.
	b106.mark_obj_gone(b106.spawn_x + 3000)
	if not b106.visible_parts().is_empty():
		errors.append("Active 106 lejos devolvió visible_parts()")
	# Cerca y cargada daña al jugador.
	b106.mark_obj_gone(b106.spawn_x)
	p.set_pixel_position(b106.x, b106.y)
	p.hurt = false
	p.dead = false
	p.invincible = false
	p.invulnerable_time = 0
	p.rings = 5
	p.shield = PlayerHealth.SHIELD_NONE
	b106.step(level)
	if not p.hurt:
		errors.append("Active 106 cargada no dañó al jugador")
	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_liftchamber_emite_polvo_sobre_agua_y_no_lejos() -> Variant:
	var scene := _open_act2()
	if scene == null:
		return "no carga %s" % ACT_2
	var level: Level = scene.level
	var errors: Array[String] = []
	var lift := _find(level, LIFT, "liftchamber")
	var b106 := _find(level, BLADES, "Active 106")
	if lift == null or b106 == null:
		_close(scene)
		return "falta liftchamber o Active 106"
	# Posicionamos la barra sobre el ascensor, por encima del agua.
	level.water_level.level_y = lift.y + 100
	b106.x = lift.x
	b106.y = lift.y
	# Lejos de la cámara: no crea polvo ni incluye piezas de polvo.
	lift.mark_obj_gone(lift.spawn_x + 3000)
	lift.step(level)
	var far_dust := lift.visible_parts().any(func(pt: Dictionary) -> bool: return pt.get("handle", -1) == 462)
	if not lift.dust.is_empty() or far_dust:
		errors.append("liftchamber lejos generó polvo o dibujo")
	# Cerca y sobre el agua: crea polvo Effects_Dust01.
	lift.mark_obj_gone(lift.spawn_x)
	lift.step(level)
	if lift.dust.is_empty():
		errors.append("liftchamber sobre el agua no generó polvo")
	var parts := lift.visible_parts()
	var has_dust := false
	for part: Dictionary in parts:
		if part.get("handle", -1) == 462 and part.get("anim", -1) == 4:
			has_dust = true
	if not has_dust:
		errors.append("visible_parts no incluyó polvo handle 462 anim 4")
	# Bajo el agua: el polvo desaparece.
	level.water_level.level_y = lift.y - 100
	lift.step(level)
	if not lift.dust.is_empty():
		errors.append("polvo siguió vivo bajo el agua")
	# reset_spawn limpia polvo.
	level.water_level.level_y = lift.y + 100
	lift.step(level)
	lift.reset_spawn()
	if not lift.dust.is_empty():
		errors.append("reset_spawn no limpió polvo")
	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_eggman_conveyor_speed_y_escape_anim() -> Variant:
	var scene := _open_act2()
	if scene == null:
		return "no carga %s" % ACT_2
	var level: Level = scene.level
	var boss := _boss(level)
	var errors: Array[String] = []
	boss.belt_speed = 0
	var belt_part := {}
	for part: Dictionary in boss.visible_parts():
		if str(part.get("key", "")) == "belt_egg_belt":
			belt_part = part
	if int(belt_part.get("speed", -1)) != 0:
		errors.append("cinta parada: speed=%s" % str(belt_part.get("speed", -1)))
	boss.belt_speed = -200
	for part: Dictionary in boss.visible_parts():
		if str(part.get("key", "")) == "belt_egg_belt":
			belt_part = part
	if int(belt_part.get("speed", -1)) != 20 or int(belt_part.get("direction", -1)) != ZoneObject.DIR_LEFT:
		errors.append("cinta izquierda: speed=%s dir=%s" % [str(belt_part.get("speed", -1)), str(belt_part.get("direction", -1))])
	boss.belt_speed = 150
	for part: Dictionary in boss.visible_parts():
		if str(part.get("key", "")) == "belt_egg_belt":
			belt_part = part
	if int(belt_part.get("speed", -1)) != 15 or int(belt_part.get("direction", -1)) != ZoneObject.DIR_RIGHT:
		errors.append("cinta derecha: speed=%s dir=%s" % [str(belt_part.get("speed", -1)), str(belt_part.get("direction", -1))])
	boss.escape_active = true
	var esc_found := false
	for m: Dictionary in boss.effect_mirrors():
		if int(m.get("handle", -1)) == BOSS.ESCAPE_POD:
			esc_found = int(m.get("anim", -1)) == 1
	if not esc_found:
		errors.append("cápsula sin anim=1 explícito")
	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_level_sprite_layer_speed_override() -> Variant:
	var layer := LevelSpriteLayer.new()
	var e := LevelSpriteLayer.Entry.new()
	var d := PlayerAnimationData.Direction.new()
	d.speed = 50
	d.repeat = 0
	d.repeat_frame = 0
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	d.textures = [tex, tex, tex, tex]
	d.hotspots = [Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO]
	d.images = [1, 2, 3, 4]
	var errors: Array[String] = []
	# speed_override == 0 pausa la animación.
	layer._advance(e, d, 20, 0)
	if e.frame != 0 or e.accumulator != 0:
		errors.append("speed 0 avanzó: frame=%d acc=%d" % [e.frame, e.accumulator])
	# speed_override == 20 avanza más lento que d.speed (50).
	layer._advance(e, d, 5, 20)
	if e.frame != 1:
		errors.append("speed 20 x5 ticks: frame=%d (esperado 1)" % e.frame)
	# speed_override == -1 usa d.speed (50).
	e.frame = 0
	e.accumulator = 0
	layer._advance(e, d, 4, -1)
	if e.frame != 2:
		errors.append("speed -1 x4 ticks: frame=%d (esperado 2)" % e.frame)
	layer.free()
	return true if errors.is_empty() else "; ".join(errors)
