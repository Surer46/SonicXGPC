extends RefCounted
## A58: el destello de los jefes aparece y se desvanece como en el original.
## 'Boss Destroy' entra de alfa 0 a 1 en 250 ms (15 ticks a 60 Hz), se mantiene
## en 1 mientras el jefe lo pide y sale de 1 a 0 en 1000 ms (60 ticks).
## El handle depende del acto: 900 en el Acto 1, 1176 en el Acto 2.

const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_1 := preload("res://levels/final_fall/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/final_fall_2.tscn")
const SCREEN := Vector2i(400, 240)
const FLASH_ACT_1 := 900
const FLASH_ACT_2 := 1176
const FADE_IN := 15   # 250 ms a 60 Hz: alfa 0 -> 1
const FADE_OUT := 60  # 1000 ms a 60 Hz: alfa 1 -> 0
const EPS := 0.001


func _scene(frame: int) -> Node2D:
	var sc: Node2D = (SCENE_1 if frame == 9 else SCENE_2).instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.setup(level)
	return v


func _flash(v: LevelObjectsView, handle: int) -> Array:
	return v.effects.of_handle(handle)


func _alpha(fx: Array) -> float:
	return float(fx[0].sprite.modulate.a)


func _result(bad: Array) -> Variant:
	return true if bad.is_empty() else str(bad)


## 1 y 2. Mismo recorrido para Eggman (Acto 1) y Fang (Acto 1, mismo evento de
## derrota): entra 0 -> 1 en 15 ticks, se mantiene en 1, sale 1 -> 0 en 60 ticks
## sin subir durante la salida, y luego no quedan nodos.
func _run_flash(sc: Node2D, v: LevelObjectsView, boss: Variant, handle: int) -> Variant:
	var level: Level = sc.level
	var bad: Array = []
	var cam := level.camera
	boss.flash_on = true
	v.tick()
	var fx := _flash(v, handle)
	if fx.size() != 1:
		bad.append("tick 1: %d destellos (esperado 1)" % fx.size())
	elif absf(_alpha(fx) - 1.0 / FADE_IN) >= EPS \
			or fx[0].sprite.position != Vector2(cam.cam_x, cam.view_y()):
		bad.append("tick 1: alfa %s en %s (esquina de la vista)" % [
			str(_alpha(fx)), str(fx[0].sprite.position)])
	var alpha := 1.0 / FADE_IN if not fx.is_empty() else 0.0
	for age in range(2, FADE_IN + 1):
		v.tick()
		fx = _flash(v, handle)
		if fx.is_empty():
			bad.append("entrada: falta en el tick %d" % age)
			break
		var a: float = _alpha(fx)
		if absf(a - float(age) / FADE_IN) >= EPS:
			bad.append("entrada tick %d: alfa %s (esperado %s)" % [
				age, str(a), str(float(age) / FADE_IN)])
			break
		alpha = a
	if absf(alpha - 1.0) < EPS:
		for _s in range(FADE_IN):
			v.tick()
			fx = _flash(v, handle)
			if fx.is_empty() or absf(_alpha(fx) - 1.0) >= EPS:
				bad.append("sostenido: alfa %s" % [
					"faltante" if fx.is_empty() else str(_alpha(fx))])
				break
	boss.flash_on = false
	var prev := 1.0
	var half := -1.0
	var end := -1
	for fade in range(1, FADE_OUT + 1):
		v.tick()
		fx = _flash(v, handle)
		if fx.is_empty():
			end = fade
			break
		var a: float = _alpha(fx)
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
	if not _flash(v, handle).is_empty() or v.effects.get_child_count() != 0:
		bad.append("quedan destello o nodos tras salir")
	v.free()
	sc.free()
	return _result(bad)


## 1. Eggman, Acto 1.
func test_eggman_flash() -> Variant:
	var sc := _scene(9)
	var v := _view(sc.level)
	var boss: Variant = sc.level.eggman
	if boss == null:
		v.free()
		sc.free()
		return "sin eggman en el Acto 1"
	return _run_flash(sc, v, boss, FLASH_ACT_1)


## 2. Fang, Acto 1: mismo 'Boss Destroy' que Eggman (#141, #142 y #143).
func test_fang_flash() -> Variant:
	var sc := _scene(9)
	var v := _view(sc.level)
	var boss: Variant = sc.level.fang
	if boss == null:
		v.free()
		sc.free()
		return "sin fang en el Acto 1"
	return _run_flash(sc, v, boss, FLASH_ACT_1)


## 3. Apagado a mitad de la entrada: no salta a 1; sale desde el alfa que tenía.
func test_off_mid_fade_in() -> Variant:
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	var bad: Array = []
	if level.eggman == null:
		v.free()
		sc.free()
		return "sin eggman"
	level.eggman.flash_on = true
	for _i in range(5):
		v.tick()
	var fx := _flash(v, FLASH_ACT_1)
	if fx.is_empty():
		v.free()
		sc.free()
		return "no apareció el destello"
	var alpha_off := _alpha(fx)
	if absf(alpha_off - 5.0 / FADE_IN) >= EPS:
		bad.append("alfa al apagar: %s (esperado %s)" % [str(alpha_off), str(5.0 / FADE_IN)])
	level.eggman.flash_on = false
	v.tick()
	fx = _flash(v, FLASH_ACT_1)
	if fx.is_empty():
		bad.append("desapareció al apagar a mitad de la entrada")
	elif _alpha(fx) >= 1.0:
		bad.append("saltó a alfa 1 al apagar: %s" % str(_alpha(fx)))
	elif _alpha(fx) >= alpha_off:
		bad.append("no sale desde el alfa que tenía: %s >= %s" % [
			str(_alpha(fx)), str(alpha_off)])
	else:
		var prev := _alpha(fx)
		var end := -1
		for fade in range(2, FADE_OUT + 1):
			v.tick()
			fx = _flash(v, FLASH_ACT_1)
			if fx.is_empty():
				end = fade
				break
			var a: float = _alpha(fx)
			if a > prev + EPS:
				bad.append("salida tick %d: sube de %s a %s" % [fade, str(prev), str(a)])
				break
			prev = a
		if end != FADE_OUT:
			bad.append("liberado en fade %d (esperado %d)" % [end, FADE_OUT])
	if not _flash(v, FLASH_ACT_1).is_empty() or v.effects.get_child_count() != 0:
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
	if level.eggman == null:
		v.free()
		sc.free()
		return "sin eggman"
	var boss := level.eggman
	boss.flash_on = true
	for _i in range(3):
		v.tick()
	if _flash(v, FLASH_ACT_1).is_empty():
		v.free()
		sc.free()
		return "no apareció el destello"
	# Sin ningún jefe en el nivel: el destello se libera en el acto.
	level.eggman = null
	level.fang = null
	v.tick()
	if not _flash(v, FLASH_ACT_1).is_empty() or v.effects.get_child_count() != 0:
		v.free()
		sc.free()
		return "el destello sigue con el nivel sin jefes"
	# Nivel reiniciado: la vista se arma de nuevo sin el destello.
	level.eggman = boss
	boss.flash_on = false
	v.setup(level)
	var left := _flash(v, FLASH_ACT_1)
	var nodes: int = v.effects.get_child_count()
	var msg := "el destello sobrevive al reinicio del nivel" if not left.is_empty() \
		else ("quedan %d nodos tras el reinicio" % nodes if nodes != 0 else "")
	v.free()
	sc.free()
	return true if msg.is_empty() else msg


## 5. Handle correcto en cada acto (como sparklegold: 1084 / 1332). En el Acto 2
## el jefe final no está portado, así que se comprueba con un Fang de prueba.
func test_handle_per_act() -> Variant:
	var bad: Array = []
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	if level.eggman == null:
		v.free()
		sc.free()
		return "sin eggman en el Acto 1"
	level.eggman.flash_on = true
	v.tick()
	if _flash(v, FLASH_ACT_1).size() != 1:
		bad.append("Acto 1: no se creó el destello 900")
	if _flash(v, FLASH_ACT_2).size() != 0:
		bad.append("Acto 1: aparece el destello 1176")
	v.free()
	sc.free()
	sc = _scene(10)
	level = sc.level
	v = _view(level)
	# Sin jefe en el acto no se dibuja el destello (sin handle por omisión).
	v.tick()
	if not _flash(v, FLASH_ACT_1).is_empty() or not _flash(v, FLASH_ACT_2).is_empty():
		bad.append("Acto 2 sin jefe: aparece un destello")
	var boss := FangBoss.create(1, "Active 8", 800, 120)
	boss.flash_on = true
	level.fang = boss
	v.tick()
	if _flash(v, FLASH_ACT_2).size() != 1:
		bad.append("Acto 2: no se creó el destello 1176")
	if _flash(v, FLASH_ACT_1).size() != 0:
		bad.append("Acto 2: aparece el destello 900")
	v.free()
	sc.free()
	return _result(bad)
