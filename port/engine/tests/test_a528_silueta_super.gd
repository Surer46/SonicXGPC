extends RefCounted
## A528: silueta de Super Sonic ('Super Sonic 2', handle 1060, anim 4) al soltar
## el Peel Out o el boost (Peak Panic 1, G5 #90, #95, #96).

const C = preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const PE := preload("res://engine/presentation/player/player_effects.gd")
const SCREEN := Vector2i(400, 240)

const SUPER_BOOM := 1060
const SUPER_BOOM_ANIM := 4
const BOOM_ACT1 := 546
const BOOM_ACT2 := 1336
const BOOM_ANIM := 0
const SUPER_BOOM_TICKS := 14
const NORMAL_BOOM_TICKS := 12


func _make_scene(act2 := false) -> Array:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var sc: Node2D = (SCENE_2 if act2 else SCENE_1).instantiate()
	var ok: bool = sc.setup(SCREEN, false, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if not ok:
		sc.free()
		AudioCatalog.set_zone("")
		return []
	var lv: Level = sc.level
	var p: Player = lv.players[0]
	p.grounded = true
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.setup(lv)
	return [sc, lv, p, v]


func _cleanup(sc: Node2D, v: LevelObjectsView) -> void:
	v.free()
	sc.free()
	AudioCatalog.set_zone("")


func _set_super(p: Player, on: bool) -> void:
	p.super_form.active = on
	p.super_form.transform_ticks = 0


func _is_add_blend(sprite: Sprite2D) -> bool:
	var mat := sprite.material as CanvasItemMaterial
	return mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD \
		and is_equal_approx(sprite.modulate.a, 1.0)


func test_super_sonic_silueta_1060_ambas_direcciones() -> Variant:
	if BlendTable.HANDLE_BLENDS.get(SUPER_BOOM, 0) != BlendTable.BLEND_ADD:
		return "BlendTable no marca 1060 como BLEND_ADD"
	var parts := _make_scene(false)
	if parts.is_empty():
		return "no cargó Final Fall 1"
	var sc: Node2D = parts[0]
	var lv: Level = parts[1]
	var p: Player = parts[2]
	var v: LevelObjectsView = parts[3]
	var pe: PlayerEffects = v.player_effects
	var pre := EffectsPreload.handles_for(lv)
	if not (SUPER_BOOM in pre) or not (BOOM_ACT1 in pre):
		var msg := "EffectsPreload no incluye 1060 y 546 en Final Fall 1: %s" % str(pre)
		_cleanup(sc, v)
		return msg
	_set_super(p, true)
	p.gsp = C.TOP_SPEED
	p.xsp = C.TOP_SPEED
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, true)
	v.tick()
	var list := pe.of_handle(SUPER_BOOM)
	var err := ""
	if list.size() != 2:
		err = "Super Sonic debía crear 2 siluetas 1060, creó %d" % list.size()
	else:
		var r: PlayerEffects.Fx = list[0]
		var l: PlayerEffects.Fx = list[1]
		if r.anim != SUPER_BOOM_ANIM or l.anim != SUPER_BOOM_ANIM:
			err = "anim esperada 4, obtenidas %d y %d" % [r.anim, l.anim]
		elif r.direction != PE.DIR_RIGHT or l.direction != PE.DIR_LEFT:
			err = "direcciones esperadas 0 y 16, obtenidas %d y %d" % [r.direction, l.direction]
		elif not _is_add_blend(r.sprite) or not _is_add_blend(l.sprite):
			err = "las siluetas 1060 deben usar mezcla aditiva"
	if err == "" and not pe.of_handle(BOOM_ACT1).is_empty():
		err = "Super Sonic no debía crear silueta normal 546"
	_cleanup(sc, v)
	return true if err == "" else err


func test_normal_sonic_silueta_546_y_1336() -> Variant:
	var err := ""
	for spec: Array in [[false, BOOM_ACT1], [true, BOOM_ACT2]]:
		var act2: bool = spec[0]
		var expected_h: int = spec[1]
		var parts := _make_scene(act2)
		if parts.is_empty():
			return "no cargó Final Fall %d" % (2 if act2 else 1)
		var sc: Node2D = parts[0]
		var lv: Level = parts[1]
		var p: Player = parts[2]
		var v: LevelObjectsView = parts[3]
		var pe: PlayerEffects = v.player_effects
		var pre := EffectsPreload.handles_for(lv)
		if not (expected_h in pre) or not (SUPER_BOOM in pre):
			err = "EffectsPreload Acto %d no incluye %d y 1060: %s" % [2 if act2 else 1, expected_h, str(pre)]
		_set_super(p, false)
		p.gsp = C.TOP_SPEED
		p.xsp = C.TOP_SPEED
		p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
		v.tick()
		var list := pe.of_handle(expected_h)
		if err == "" and (list.size() != 1 or (list[0] as PlayerEffects.Fx).anim != BOOM_ANIM):
			err = "Sonic normal Acto %d debía crear handle %d anim 0, obtuvo %d" % [
				2 if act2 else 1, expected_h, list.size()]
		if err == "" and not pe.of_handle(SUPER_BOOM).is_empty():
			err = "Sonic normal Acto %d no debía crear handle 1060" % (2 if act2 else 1)
		_cleanup(sc, v)
		if err != "":
			return err
	return true


func test_silueta_super_gira_dura_y_conserva_al_destransformar() -> Variant:
	var parts := _make_scene(false)
	if parts.is_empty():
		return "no cargó Final Fall 1"
	var sc: Node2D = parts[0]
	var p: Player = parts[2]
	var v: LevelObjectsView = parts[3]
	var pe: PlayerEffects = v.player_effects
	var err := ""
	# Super Sonic corriendo en pendiente (ángulo 32 = 45 grados).
	_set_super(p, true)
	p.gsp = C.TOP_SPEED
	p.xsp = C.TOP_SPEED
	p.ground_angle = 32
	p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	v.tick()
	var list := pe.of_handle(SUPER_BOOM)
	if list.size() != 1:
		err = "no nació silueta 1060 al iniciar"
	else:
		var fx: PlayerEffects.Fx = list[0]
		if is_equal_approx(fx.sprite.rotation, 0.0):
			err = "silueta 1060 no giró con la pendiente (rotation = 0)"
	# Cambiar a normal a mitad de la silueta: debe terminar como 1060 / anim 4.
	var ticks_alive := 1
	for i in SUPER_BOOM_TICKS + 4:
		if i == 2:
			_set_super(p, false)
		v.tick()
		var cur := pe.of_handle(SUPER_BOOM)
		if not cur.is_empty():
			ticks_alive += 1
			if (cur[0] as PlayerEffects.Fx).anim != SUPER_BOOM_ANIM:
				err = "la silueta cambió de animación al destransformarse"
				break
	if err == "" and ticks_alive != SUPER_BOOM_TICKS:
		err = "silueta 1060 duró %d ticks, se esperaban %d" % [ticks_alive, SUPER_BOOM_TICKS]
	# Sonic normal corriendo: su silueta 546 también dura toda su animación.
	if err == "":
		_set_super(p, false)
		p.ground_angle = 0
		p.effect_requested.emit(C.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
		var normal_alive := 0
		for _i in NORMAL_BOOM_TICKS + 4:
			v.tick()
			if not pe.of_handle(BOOM_ACT1).is_empty():
				normal_alive += 1
		if normal_alive != NORMAL_BOOM_TICKS:
			err = "silueta 546 duró %d ticks, se esperaban %d" % [normal_alive, NORMAL_BOOM_TICKS]
	_cleanup(sc, v)
	return true if err == "" else err
