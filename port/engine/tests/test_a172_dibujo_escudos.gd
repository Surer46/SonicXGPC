extends RefCounted
## A172: dibujo de las habilidades de los escudos (F10 #931-#963).
## Comprueba handle, animación, dirección y z de fuego/rayo/burbuja, las 4
## chispas del escudo eléctrico (posición exacta tras 10 ticks, opacidad y
## borrado), el destello 'Shield Flash' (duración, color, anchos 320/427/576)
## y limpieza tras reiniciar.

const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const PLAYER_FX := preload("res://engine/presentation/player/player_effects.gd")
const LEVEL_FX := preload("res://engine/presentation/level/level_effects.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")

const SCREEN_BASE := Vector2i(400, 240)
const EPS := 0.002

const HANDLE_FLAME_BACK := 471
const HANDLE_FLAME_FRONT := 1003
const HANDLE_AQUATIC := 1012
const STAR_SPECS := [
	[542, 28],
	[362, 0],
	[301, 16],
	[179, 20],
]


func _scene(screen: Vector2i = SCREEN_BASE) -> Node2D:
	var sc: Node2D = SCENE_1.instantiate()
	sc.setup(screen, false, ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.setup(level)
	return v


func _result(bad: Array) -> Variant:
	return true if bad.is_empty() else str(bad)


func _put_player_air(p: Player, shield: int, facing_left: bool) -> void:
	p.dead = false
	p.invincible = false
	p.visible = true
	p.grounded = false
	p.jumping = true
	p.facing_left = facing_left
	p.ysp = 0
	p.xsp = 0
	p.shield = shield


## 1. Fuego: handle 1003 anim 1 (4 imágenes, dir 0 der / 16 izq), 471 oculto;
## vuelve a anim 0 con las dos capas al aterrizar, tras > 10 ticks con ysp <= 0
## o al perder el escudo.
func test_fire_dash_anim_dir_and_end() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = level.players[0]
	var v := _view(level)
	var bad: Array = []

	for facing_left in [false, true]:
		_put_player_air(p, PlayerHealth.SHIELD_FIRE, facing_left)
		var want_dir := 16 if facing_left else 0
		p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, facing_left)
		v.tick()
		var fronts := v.player_effects.of_handle(HANDLE_FLAME_FRONT)
		var backs := v.player_effects.of_handle(HANDLE_FLAME_BACK)
		if fronts.size() != 1:
			bad.append("fuego dir %d: %d sprites 1003 (esperado 1)" % [want_dir, fronts.size()])
		else:
			var fx = fronts[0]
			if fx.anim != 1 or fx.direction != want_dir or fx.data.frame_count() != 4:
				bad.append("fuego dir %d: anim=%d dir=%d frames=%d" % [want_dir, fx.anim, fx.direction, fx.data.frame_count()])
			if fx.sprite.z_index != PLAYER_FX.Z_FRONT:
				bad.append("fuego dir %d: z_index=%d (esperado %d)" % [want_dir, fx.sprite.z_index, PLAYER_FX.Z_FRONT])
		if not backs.is_empty():
			bad.append("fuego dir %d: 471 sigue visible durante el impulso" % want_dir)

		# A través del tick 10 sigue en anim 1 incluso con ysp <= 0.
		p.ysp = 0
		for tick_n in range(2, 11):
			v.tick()
			fronts = v.player_effects.of_handle(HANDLE_FLAME_FRONT)
			if fronts.size() != 1 or fronts[0].anim != 1:
				bad.append("fuego dir %d tick %d: dejó anim 1 antes de tiempo" % [want_dir, tick_n])
				break

		# Pasados 10 ticks, mientras ysp > 0 sigue en anim 1.
		p.ysp = 100
		v.tick()
		fronts = v.player_effects.of_handle(HANDLE_FLAME_FRONT)
		backs = v.player_effects.of_handle(HANDLE_FLAME_BACK)
		if fronts.size() != 1 or fronts[0].anim != 1 or not backs.is_empty():
			bad.append("fuego dir %d tick 11 con ysp>0: no mantuvo anim 1 sin 471" % want_dir)

		# En cuanto ysp <= 0 vuelve a anim 0 con las dos capas y sus z.
		p.ysp = 0
		v.tick()
		fronts = v.player_effects.of_handle(HANDLE_FLAME_FRONT)
		backs = v.player_effects.of_handle(HANDLE_FLAME_BACK)
		if fronts.size() != 1 or fronts[0].anim != 0 or backs.size() != 1 or backs[0].anim != 0:
			bad.append("fuego dir %d con ysp<=0: no volvió a anim 0 con 2 capas" % want_dir)
		elif backs[0].sprite.z_index != PLAYER_FX.Z_BACK or fronts[0].sprite.z_index != PLAYER_FX.Z_FRONT:
			bad.append("fuego dir %d: orden z incorrecto tras volver" % want_dir)

	# Aterrizar cancela inmediatamente el impulso.
	_put_player_air(p, PlayerHealth.SHIELD_FIRE, false)
	p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, false)
	v.tick()
	p.grounded = true
	v.tick()
	var f_land := v.player_effects.of_handle(HANDLE_FLAME_FRONT)
	var b_land := v.player_effects.of_handle(HANDLE_FLAME_BACK)
	if f_land.size() != 1 or f_land[0].anim != 0 or b_land.size() != 1:
		bad.append("fuego al aterrizar: no volvió a anim 0 con 2 capas")

	# Perder el escudo borra las capas y limpia el estado.
	_put_player_air(p, PlayerHealth.SHIELD_FIRE, false)
	p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, false)
	v.tick()
	p.shield = PlayerHealth.SHIELD_NONE
	v.tick()
	if not v.player_effects.of_handle(HANDLE_FLAME_FRONT).is_empty() \
			or not v.player_effects.of_handle(HANDLE_FLAME_BACK).is_empty():
		bad.append("fuego sin escudo: siguen visibles capas de fuego")

	v.free()
	sc.free()
	return _result(bad)


## 2. Rayo: 4 chispas (542/28, 362/0, 301/16, 179/20) desde el centro del
## jugador, 2,5 px/tick en línea recta sin seguir al jugador, transparencia
## +3/tick desde 0 hasta 128 y borrado al pasar de 128.
func test_lightning_stars_motion_and_fade() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = level.players[0]
	var v := _view(level)
	var bad: Array = []

	_put_player_air(p, PlayerHealth.SHIELD_LIGHTNING, false)
	var origin := Vector2i(p.pixel_x(), p.pixel_y())
	p.effect_requested.emit(PlayerShieldMoves.LIGHTNING_EFFECT, Vector2i.ZERO, false)

	# Primer tick: age=1 en el origen, transp=0 -> alpha=1.
	v.tick()
	for spec: Array in STAR_SPECS:
		var list := v.player_effects.of_handle(spec[0])
		if list.size() != 1:
			bad.append("chispa %d: %d vivas en tick 1 (esperado 1)" % [spec[0], list.size()])
		elif list[0].sprite.position != Vector2(origin) or absf(list[0].sprite.modulate.a - 1.0) > EPS:
			bad.append("chispa %d tick 1: pos=%s a=%.3f" % [spec[0], str(list[0].sprite.position), list[0].sprite.modulate.a])

	# Mover al jugador lejos: las chispas NO deben seguirlo.
	p.x_sub += 100 << 8
	p.y_sub -= 50 << 8

	# Avanzar 10 ticks de movimiento (age=11, transp=30).
	for _i in 10:
		v.tick()
	for spec: Array in STAR_SPECS:
		var handle: int = spec[0]
		var fdir: int = spec[1]
		var list := v.player_effects.of_handle(handle)
		if list.size() != 1:
			bad.append("chispa %d: falta tras 10 ticks" % handle)
			continue
		var rad := float(fdir) * (TAU / 32.0)
		var want_pos := Vector2(
			roundf(float(origin.x) + cos(rad) * 2.5 * 10.0),
			roundf(float(origin.y) - sin(rad) * 2.5 * 10.0)
		)
		var want_alpha := (128.0 - 30.0) / 128.0
		if list[0].sprite.position != want_pos:
			bad.append("chispa %d tras 10 ticks: pos=%s (esperado %s)" % [handle, str(list[0].sprite.position), str(want_pos)])
		if absf(list[0].sprite.modulate.a - want_alpha) > EPS:
			bad.append("chispa %d tras 10 ticks: a=%.4f (esperado %.4f)" % [handle, list[0].sprite.modulate.a, want_alpha])

	# Hasta age=43 (32 ticks más): transp=126 <= 128, siguen vivas.
	for _i in 32:
		v.tick()
	for spec: Array in STAR_SPECS:
		var list := v.player_effects.of_handle(spec[0])
		if list.size() != 1:
			bad.append("chispa %d: se borró antes de age=43 (transp=126)" % spec[0])
		elif absf(list[0].sprite.modulate.a - (2.0 / 128.0)) > EPS:
			bad.append("chispa %d age=43: a=%.4f (esperado %.4f)" % [spec[0], list[0].sprite.modulate.a, 2.0 / 128.0])

	# Tick siguiente (age=44): transp=129 > 128 -> todas borradas.
	v.tick()
	for spec: Array in STAR_SPECS:
		if not v.player_effects.of_handle(spec[0]).is_empty():
			bad.append("chispa %d: no se borró tras pasar transp 128" % spec[0])

	v.free()
	sc.free()
	return _result(bad)


## 3. Destello 'Shield Flash': rayo y shield_extinguished, color (248, 252, 248),
## transparencia 16/128 durante 8 ticks, luego +8/tick hasta 128; cubre 320, 427
## y 576; por encima del nivel (BOSS_FLASH_Z) y debajo de HUD/controles.
func test_shield_flash_timing_color_and_widths() -> Variant:
	var bad: Array = []
	for eff in [PlayerShieldMoves.LIGHTNING_EFFECT, PlayerShieldMoves.EXTINGUISH_EFFECT]:
		var sc := _scene(Vector2i(320, 240))
		var level: Level = sc.level
		var p: Player = level.players[0]
		var v := _view(level)
		p.effect_requested.emit(eff, Vector2i.ZERO, false)

		for t in range(1, 9):
			v.tick()
			var rect := v.effects.shield_flash_rect()
			if rect == null:
				bad.append("%s tick %d: falta ShieldFlash" % [eff, t])
				break
			var want_a := (128.0 - 16.0) / 128.0
			if absf(rect.color.a - want_a) > EPS:
				bad.append("%s tick %d: a=%.4f (esperado %.4f)" % [eff, t, rect.color.a, want_a])
			if t == 1:
				if rect.color.r8 != 248 or rect.color.g8 != 252 or rect.color.b8 != 248:
					bad.append("%s color=%s (esperado 248,252,248)" % [eff, str(rect.color)])
				if rect.z_index != LEVEL_FX.BOSS_FLASH_Z:
					bad.append("%s z_index=%d (esperado %d)" % [eff, rect.z_index, LEVEL_FX.BOSS_FLASH_Z])
				if rect.size != Vector2(320, 240):
					bad.append("%s ancho 320: size=%s" % [eff, str(rect.size)])

		# Ticks 9..21: transparencia 24, 32, ..., 120.
		for t in range(9, 22):
			v.tick()
			var rect := v.effects.shield_flash_rect()
			var want_transp := 16 + (t - 8) * 8
			var want_a := (128.0 - float(want_transp)) / 128.0
			if rect == null:
				bad.append("%s tick %d: desapareció antes de 128" % [eff, t])
				break
			if absf(rect.color.a - want_a) > EPS:
				bad.append("%s tick %d: a=%.4f (esperado %.4f)" % [eff, t, rect.color.a, want_a])

		# Tick 22: transp 128 -> se quita.
		v.tick()
		if v.effects.shield_flash_rect() != null:
			bad.append("%s tick 22: no se quitó al llegar a 128" % eff)

		v.free()
		sc.free()

	# Verificar anchos adaptativos: 320, 427 y 576.
	for w in [320, 427, 576]:
		var sc := _scene(Vector2i(w, 240))
		var level: Level = sc.level
		var v := _view(level)
		level.players[0].effect_requested.emit(PlayerShieldMoves.EXTINGUISH_EFFECT, Vector2i.ZERO, false)
		v.tick()
		var rect := v.effects.shield_flash_rect()
		if rect == null or rect.size != Vector2(w, 240) or rect.position != Vector2(level.camera.cam_x, level.camera.view_y()):
			bad.append("ancho %d: rect=%s" % [w, "null" if rect == null else "%s %s" % [str(rect.position), str(rect.size)]])
		v.free()
		sc.free()

	return _result(bad)


## 4. Burbuja: handle 1012 anim 1 (1 imagen) mientras cae y vuelve a 0 al rebotar
## o al terminar.
func test_bubble_dive_and_bounce() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = level.players[0]
	var v := _view(level)
	var bad: Array = []

	_put_player_air(p, PlayerHealth.SHIELD_AQUA, false)
	var inp := InputState.new()
	inp.jump_pressed = true
	p._shield_moves.try_start(p, inp)
	v.tick()
	var aquas := v.player_effects.of_handle(HANDLE_AQUATIC)
	if aquas.size() != 1:
		bad.append("burbuja en caída: %d sprites 1012 (esperado 1)" % aquas.size())
	elif aquas[0].anim != 1 or aquas[0].data.frame_count() != 1:
		bad.append("burbuja en caída: anim=%d frames=%d (esperado anim=1, frames=1)" % [aquas[0].anim, aquas[0].data.frame_count()])
	elif aquas[0].sprite.z_index != PLAYER_FX.Z_FRONT:
		bad.append("burbuja en caída: z_index=%d (esperado %d)" % [aquas[0].sprite.z_index, PLAYER_FX.Z_FRONT])

	# Rebote: cancela la caída y vuelve a anim 0.
	p._shield_moves.land()
	p._shield_moves.bounce(p)
	v.tick()
	aquas = v.player_effects.of_handle(HANDLE_AQUATIC)
	if aquas.size() != 1 or aquas[0].anim != 0:
		bad.append("burbuja tras rebotar: no volvió a anim 0")

	v.free()
	sc.free()
	return _result(bad)


## 5. Invencibilidad y muerte ocultan los escudos aunque haya habilidad activa.
func test_hidden_with_invincibility_and_death() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = level.players[0]
	var v := _view(level)
	var bad: Array = []

	_put_player_air(p, PlayerHealth.SHIELD_FIRE, false)
	p.effect_requested.emit(PlayerShieldMoves.FIRE_EFFECT, Vector2i.ZERO, false)
	p.invincible = true
	v.tick()
	if not v.player_effects.of_handle(HANDLE_FLAME_FRONT).is_empty() \
			or not v.player_effects.of_handle(HANDLE_FLAME_BACK).is_empty():
		bad.append("fuego visible con invencibilidad")

	p.invincible = false
	p.dead = true
	v.tick()
	if not v.player_effects.of_handle(HANDLE_FLAME_FRONT).is_empty() \
			or not v.player_effects.of_handle(HANDLE_FLAME_BACK).is_empty():
		bad.append("fuego visible muerto")

	_put_player_air(p, PlayerHealth.SHIELD_AQUA, false)
	var inp := InputState.new()
	inp.jump_pressed = true
	p._shield_moves.try_start(p, inp)
	p.invincible = true
	v.tick()
	if not v.player_effects.of_handle(HANDLE_AQUATIC).is_empty():
		bad.append("burbuja visible con invencibilidad")

	v.free()
	sc.free()
	return _result(bad)


## 6. Al reiniciar el nivel no queda ninguna chispa ni destello.
func test_reset_clears_stars_and_flash() -> Variant:
	var sc := _scene()
	var level: Level = sc.level
	var p: Player = level.players[0]
	var v := _view(level)
	var bad: Array = []

	_put_player_air(p, PlayerHealth.SHIELD_LIGHTNING, false)
	p.effect_requested.emit(PlayerShieldMoves.LIGHTNING_EFFECT, Vector2i.ZERO, false)
	v.tick()
	if v.effects.shield_flash_rect() == null:
		bad.append("antes de reiniciar: falta destello")
	for spec: Array in STAR_SPECS:
		if v.player_effects.of_handle(spec[0]).size() != 1:
			bad.append("antes de reiniciar: falta chispa %d" % spec[0])

	v.setup(level)
	if v.effects.shield_flash_rect() != null:
		bad.append("tras reiniciar: queda ShieldFlash")
	for spec: Array in STAR_SPECS:
		if not v.player_effects.of_handle(spec[0]).is_empty():
			bad.append("tras reiniciar: queda chispa %d" % spec[0])

	v.free()
	sc.free()
	return _result(bad)
