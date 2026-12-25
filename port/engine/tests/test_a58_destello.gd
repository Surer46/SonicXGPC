extends RefCounted
## A58: el destello de los jefes aparece y se desvanece como en el original.
## 'Boss Destroy' entra de alfa 0 a 1 en 250 ms (15 ticks a 60 Hz), se mantiene
## en 1 mientras el jefe lo pide y sale de 1 a 0 en 1000 ms (60 ticks).
## Se dibuja como ColorRect (248, 252, 248) del tamaño de la vista en los actos
## que tienen 'Boss Destroy' (9 y 10).

const H := preload("res://engine/tests/helpers.gd")
const VIEW :=preload("res://engine/presentation/level/level_objects_view.gd")
const LEVEL_FX := preload("res://engine/presentation/level/level_effects.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(400, 240)
const FADE_IN := 15   # 250 ms a 60 Hz: alfa 0 -> 1
const FADE_OUT := 60  # 1000 ms a 60 Hz: alfa 1 -> 0
const EPS := 0.001


func _scene(frame: int) -> Node2D:
	var sc: Node2D = (SCENE_1 if frame == 9 else SCENE_2).instantiate()
	if frame == 9:
		H.allow_fang_in_scene(sc)
	sc.setup(SCREEN, false, ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.setup(level)
	return v


func _flash(v: LevelObjectsView) -> ColorRect:
	return v.effects.boss_flash_rect()


func _alpha(rect: ColorRect) -> float:
	return rect.color.a


func _result(bad: Array) -> Variant:
	return true if bad.is_empty() else str(bad)


## 1 y 2. Mismo recorrido para Eggman (Acto 1) y Fang (Acto 1, mismo evento de
## derrota): entra 0 -> 1 en 15 ticks, se mantiene en 1, sale 1 -> 0 en 60 ticks
## sin subir durante la salida, y luego no quedan nodos.
func _run_flash(sc: Node2D, v: LevelObjectsView, boss: Variant) -> Variant:
	var level: Level = sc.level
	var bad: Array = []
	var cam := level.camera
	boss.flash_on = true
	v.tick()
	var rect := _flash(v)
	if rect == null:
		bad.append("tick 1: falta el rectángulo del destello")
	else:
		if absf(_alpha(rect) - 1.0 / FADE_IN) >= EPS \
				or rect.position != Vector2(cam.cam_x, cam.view_y()) \
				or rect.size != Vector2(cam.screen_size()):
			bad.append("tick 1: alfa %s en %s tamaño %s" % [
				str(_alpha(rect)), str(rect.position), str(rect.size)])
		if rect.z_index != LEVEL_FX.BOSS_FLASH_Z:
			bad.append("tick 1: z_index %d (esperado %d)" % [rect.z_index, LEVEL_FX.BOSS_FLASH_Z])
		if rect.color.r8 != BossFlash.SHIELD_COLOR.r8 \
				or rect.color.g8 != BossFlash.SHIELD_COLOR.g8 \
				or rect.color.b8 != BossFlash.SHIELD_COLOR.b8:
			bad.append("tick 1: color rgb=(%d,%d,%d)" % [rect.color.r8, rect.color.g8, rect.color.b8])
	var alpha := 1.0 / FADE_IN if rect != null else 0.0
	for age in range(2, FADE_IN + 1):
		v.tick()
		rect = _flash(v)
		if rect == null:
			bad.append("entrada: falta en el tick %d" % age)
			break
		var a: float = _alpha(rect)
		if absf(a - float(age) / FADE_IN) >= EPS:
			bad.append("entrada tick %d: alfa %s (esperado %s)" % [
				age, str(a), str(float(age) / FADE_IN)])
			break
		alpha = a
	if absf(alpha - 1.0) < EPS:
		for _s in range(FADE_IN):
			v.tick()
			rect = _flash(v)
			if rect == null or absf(_alpha(rect) - 1.0) >= EPS:
				bad.append("sostenido: alfa %s" % [
					"faltante" if rect == null else str(_alpha(rect))])
				break
	boss.flash_on = false
	var prev := 1.0
	var half := -1.0
	var end := -1
	for fade in range(1, FADE_OUT + 1):
		v.tick()
		rect = _flash(v)
		if rect == null:
			end = fade
			break
		var a: float = _alpha(rect)
		if a > prev + EPS:
			bad.append("salida tick %d: sube de %s a %s" % [fade, str(prev), str(a)])
			break
		if fade == FADE_OUT / 2:
			half = a
		prev = a
	if absf(half - 0.5) >= 0.02:
		bad.append("mitad de salida: %s (esperado 0.5, margen 0.02)" % str(half))
	if end != FADE_OUT:
		bad.append("liberado en el tick %d de la salida (esperado %d)" % [end, FADE_OUT])
	if _flash(v) != null or v.effects.get_child_count() != 0:
		bad.append("quedan destello o nodos tras salir")
	v.free()
	sc.free()
	return _result(bad)


## 1. Eggman, Acto 1.
func test_eggman_flash() -> Variant:
	var sc := _scene(9)
	var v := _view(sc.level)
	var boss: Variant = H.eggman(sc.level)
	if boss == null:
		v.free()
		sc.free()
		return "sin eggman en el Acto 1"
	return _run_flash(sc, v, boss)


## 2. Fang, Acto 1: mismo 'Boss Destroy' que Eggman (#141, #142 y #143).
func test_fang_flash() -> Variant:
	var sc := _scene(9)
	var v := _view(sc.level)
	var boss: Variant = H.fang(sc.level)
	if boss == null:
		v.free()
		sc.free()
		return "sin fang en el Acto 1"
	return _run_flash(sc, v, boss)


## 3. Apagado a mitad de la entrada: no salta a 1; sale desde el alfa que tenía.
func test_off_mid_fade_in() -> Variant:
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	var bad: Array = []
	if H.eggman(level) == null:
		v.free()
		sc.free()
		return "sin eggman"
	H.eggman(level).flash_on = true
	for _i in range(5):
		v.tick()
	var rect := _flash(v)
	if rect == null:
		v.free()
		sc.free()
		return "no apareció el destello"
	var alpha_off := _alpha(rect)
	if absf(alpha_off - 5.0 / FADE_IN) >= EPS:
		bad.append("alfa al apagar: %s (esperado %s)" % [str(alpha_off), str(5.0 / FADE_IN)])
	H.eggman(level).flash_on = false
	v.tick()
	rect = _flash(v)
	if rect == null:
		bad.append("desapareció al apagar a mitad de la entrada")
	elif _alpha(rect) >= 1.0:
		bad.append("saltó a alfa 1 al apagar: %s" % str(_alpha(rect)))
	elif _alpha(rect) >= alpha_off:
		bad.append("no sale desde el alfa que tenía: %s >= %s" % [
			str(_alpha(rect)), str(alpha_off)])
	else:
		var prev := _alpha(rect)
		var end := -1
		for fade in range(2, FADE_OUT + 1):
			v.tick()
			rect = _flash(v)
			if rect == null:
				end = fade
				break
			var a: float = _alpha(rect)
			if a > prev + EPS:
				bad.append("salida tick %d: sube de %s a %s" % [fade, str(prev), str(a)])
				break
			prev = a
		if end != FADE_OUT:
			bad.append("liberado en fade %d (esperado %d)" % [end, FADE_OUT])
	if _flash(v) != null or v.effects.get_child_count() != 0:
		bad.append("quedan nodos tras salir")
	v.free()
	sc.free()
	return _result(bad)


## 4. Reiniciar el nivel con el destello activo lo libera sin esperar; el nuevo
## jefe del reinicio no lo pide (flash_on false). También se libera cuando el
## nivel ya no tiene ningún jefe.
func test_reset_releases_flash() -> Variant:
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	if H.eggman(level) == null:
		v.free()
		sc.free()
		return "sin eggman"
	var boss := H.eggman(level)
	boss.flash_on = true
	for _i in range(3):
		v.tick()
	if _flash(v) == null:
		v.free()
		sc.free()
		return "no apareció el destello"
	# Sin ningún jefe en el nivel: el destello se libera en el acto.
	level.bosses = []
	v.tick()
	if _flash(v) != null or v.effects.get_child_count() != 0:
		v.free()
		sc.free()
		return "el destello sigue con el nivel sin jefes"
	# Nivel reiniciado: la vista se arma de nuevo sin el destello.
	H.set_boss(level, EggmanBoss, boss)
	boss.flash_on = false
	v.setup(level)
	var left := _flash(v)
	var nodes: int = v.effects.get_child_count()
	var msg := "el destello sobrevive al reinicio del nivel" if left != null \
		else ("quedan %d nodos tras el reinicio" % nodes if nodes != 0 else "")
	v.free()
	sc.free()
	return true if msg.is_empty() else msg


## 5. Actos con 'Boss Destroy' (9 y 10) muestran el destello cuando el jefe lo
## pide; un acto sin 'Boss Destroy' sigue sin destello.
func test_handle_per_act() -> Variant:
	var bad: Array = []
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	if H.eggman(level) == null:
		v.free()
		sc.free()
		return "sin eggman en el Acto 1"
	H.eggman(level).flash_on = true
	v.tick()
	if _flash(v) == null:
		bad.append("Acto 1: no se creó el destello")
	# Acto sin 'Boss Destroy': no se dibuja destello aunque flash_on esté activo.
	level.frame_index = 99
	v.tick()
	if _flash(v) != null:
		bad.append("Acto sin 'Boss Destroy': aparece un destello")
	v.free()
	sc.free()
	sc = _scene(10)
	level = sc.level
	v = _view(level)
	# Sin jefe en el acto no se dibuja el destello.
	v.tick()
	if _flash(v) != null:
		bad.append("Acto 2 sin jefe: aparece un destello")
	var boss := FangBoss.create(1, "Active 8", 800, 120)
	boss.flash_on = true
	H.set_boss(level, FangBoss, boss)
	v.tick()
	if _flash(v) == null:
		bad.append("Acto 2: no se creó el destello")
	v.free()
	sc.free()
	return _result(bad)
