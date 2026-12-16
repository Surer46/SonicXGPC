extends RefCounted
## A58: el destello de los jefes aparece y se desvanece como en el original.
## 'Boss Destroy' entra de alfa 0 a 1 en 250 ms (15 ticks a 60 Hz), se mantiene
## en 1 mientras el jefe lo pide y sale de 1 a 0 en 1000 ms (60 ticks).
## El handle depende del acto: 900 en el Acto 1, 1176 en el Acto 2.

const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_1 := preload("res://levels/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall_2.tscn")
const SCREEN := Vector2i(400, 240)
const FLASH_ACT_1 := 900
const FLASH_ACT_2 := 1176
const FADE_IN := 15   # 250 ms a 60 Hz: alfa 0 -> 1
const FADE_OUT := 60  # 1000 ms a 60 Hz: alfa 1 -> 0


func _scene(p_frame_index: int) -> Node2D:
	var sc: Node2D = (SCENE_1 if p_frame_index == 9 else SCENE_2).instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	return sc


func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.setup(level)
	return v


func _flash(v: LevelObjectsView, handle: int) -> Array:
	return v.effects.of_handle(handle)


## 1. Eggman, Acto 1: entra 0 -> 1 en 15 ticks, se mantiene en 1, sale 1 -> 0
## en 60 ticks sin subir durante la salida, y luego no quedan nodos.
func test_destello_de_eggman_acto_1() -> Variant:
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	var e := level.eggman
	var bad: Array = []
	if e == null:
		v.free()
		sc.free()
		return "sin eggman"
	var cam := level.camera
	e.flash_on = true
	v.tick()
	var fx := _flash(v, FLASH_ACT_1)
	if fx.size() != 1:
		bad.append("tick 1: %d destellos (esperado 1)" % fx.size())
	elif not is_equal_approx(fx[0].sprite.modulate.a, 1.0 / FADE_IN, 0.001) \
			or fx[0].sprite.position != Vector2(cam.cam_x, cam.view_y()):
		bad.append("tick 1: alfa %s en %s (esquina de la vista)" % [str(fx[0].sprite.modulate.a), str(fx[0].sprite.position)])
	var alpha := 1.0 / FADE_IN
	for age in range(2, FADE_IN + 1):
		v.tick()
		fx = _flash(v, FLASH_ACT_1)
		if fx.is_empty():
			bad.append("entrada: falta en el tick %d" % age)
			break
		if not is_equal_approx(fx[0].sprite.modulate.a, float(age) / FADE_IN, 0.001):
			bad.append("entrada tick %d: alfa %s (esperado %s)" % [age, str(fx[0].sprite.modulate.a), str(float(age) / FADE_IN)])
			break
		alpha = fx[0].sprite.modulate.a
	if is_equal_approx(alpha, 1.0, 0.001):
		for _s in range(FADE_IN):
			v.tick()
			fx = _flash(v, FLASH_ACT_1)
			if fx.is_empty() or not is_equal_approx(fx[0].sprite.modulate.a, 1.0, 0.001):
				bad.append("sostenido: alfa %s" % ["faltante" if fx.is_empty() else str(fx[0].sprite.modulate.a)])
				break
	e.flash_on = false
	var prev := 1.0
	var mitad := -1.0
	var fin := -1
	for fade in range(1, FADE_OUT + 1):
		v.tick()
		fx = _flash(v, FLASH_ACT_1)
		if fx.is_empty():
			fin = fade
			break
		var a := fx[0].sprite.modulate.a
		if a > prev + 0.001:
			bad.append("salida tick %d: sube de %s a %s" % [fade, str(prev), str(a)])
			break
		if fade == FADE_OUT / 2:
			mitad = a
		prev = a
	if not is_equal_approx(mitad, 0.5, 0.02):
		bad.append("mitad de salida: %s (esperado 0.5, margen 0.02)" % str(mitad))
	if fin != FADE_OUT:
		bad.append("liberado en el tick %d de la salida (esperado %d)" % [fin, FADE_OUT])
	if not _flash(v, FLASH_ACT_1).is_empty() or v.effects.get_child_count() != 0:
		bad.append("quedan destello o nodos tras salir")
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


## 2. Fang, Acto 2: misma entrada y salida con su handle.
func test_destello_de_fang_acto_2() -> Variant:
	var sc := _scene(10)
	var level: Level = sc.level
	var v := _view(level)
	var f := level.fang
	var bad: Array = []
	if f == null:
		v.free()
		sc.free()
		return "sin fang"
	var cam := level.camera
	f.flash_on = true
	v.tick()
	var fx := _flash(v, FLASH_ACT_2)
	if fx.size() != 1:
		bad.append("tick 1: %d destellos (esperado 1)" % fx.size())
	elif not is_equal_approx(fx[0].sprite.modulate.a, 1.0 / FADE_IN, 0.001) \
			or fx[0].sprite.position != Vector2(cam.cam_x, cam.view_y()):
		bad.append("tick 1: alfa %s en %s (esquina de la vista)" % [str(fx[0].sprite.modulate.a), str(fx[0].sprite.position)])
	var alpha := 1.0 / FADE_IN
	for age in range(2, FADE_IN + 1):
		v.tick()
		fx = _flash(v, FLASH_ACT_2)
		if fx.is_empty():
			bad.append("entrada: falta en el tick %d" % age)
			break
		if not is_equal_approx(fx[0].sprite.modulate.a, float(age) / FADE_IN, 0.001):
			bad.append("entrada tick %d: alfa %s (esperado %s)" % [age, str(fx[0].sprite.modulate.a), str(float(age) / FADE_IN)])
			break
		alpha = fx[0].sprite.modulate.a
	if is_equal_approx(alpha, 1.0, 0.001):
		for _s in range(FADE_IN):
			v.tick()
			fx = _flash(v, FLASH_ACT_2)
			if fx.is_empty() or not is_equal_approx(fx[0].sprite.modulate.a, 1.0, 0.001):
				bad.append("sostenido: alfa %s" % ["faltante" if fx.is_empty() else str(fx[0].sprite.modulate.a)])
				break
	f.flash_on = false
	var prev := 1.0
	var mitad := -1.0
	var fin := -1
	for fade in range(1, FADE_OUT + 1):
		v.tick()
		fx = _flash(v, FLASH_ACT_2)
		if fx.is_empty():
			fin = fade
			break
		var a := fx[0].sprite.modulate.a
		if a > prev + 0.001:
			bad.append("salida tick %d: sube de %s a %s" % [fade, str(prev), str(a)])
			break
		if fade == FADE_OUT / 2:
			mitad = a
		prev = a
	if not is_equal_approx(mitad, 0.5, 0.02):
		bad.append("mitad de salida: %s (esperado 0.5, margen 0.02)" % str(mitad))
	if fin != FADE_OUT:
		bad.append("liberado en el tick %d de la salida (esperado %d)" % [fin, FADE_OUT])
	if not _flash(v, FLASH_ACT_2).is_empty() or v.effects.get_child_count() != 0:
		bad.append("quedan destello o nodos tras salir")
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


## 3. Apagado a mitad de la entrada: no salta a 1; sale desde el alfa que tenía.
func test_apagado_a_mitad_de_entrada_no_salta_a_1() -> Variant:
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	var e := level.eggman
	var bad: Array = []
	if e == null:
		v.free()
		sc.free()
		return "sin eggman"
	e.flash_on = true
	for i in range(5):
		v.tick()
	var fx := _flash(v, FLASH_ACT_1)
	if fx.is_empty():
		v.free()
		sc.free()
		return "no apareció el destello"
	var alfa_apagado := fx[0].sprite.modulate.a
	if not is_equal_approx(alfa_apagado, 5.0 / FADE_IN, 0.001):
		bad.append("alfa al apagar: %s (esperado %s)" % [str(alfa_apagado), str(5.0 / FADE_IN)])
	e.flash_on = false
	v.tick()
	fx = _flash(v, FLASH_ACT_1)
	if fx.is_empty():
		bad.append("desapareció al apagar a mitad de la entrada")
	elif fx[0].sprite.modulate.a >= 1.0:
		bad.append("saltó a alfa 1 al apagar: %s" % str(fx[0].sprite.modulate.a))
	elif fx[0].sprite.modulate.a >= alfa_apagado:
		bad.append("no sale desde el alfa que tenía: %s >= %s" % [str(fx[0].sprite.modulate.a), str(alfa_apagado)])
	else:
		var prev := fx[0].sprite.modulate.a
		var fin := -1
		for fade in range(2, FADE_OUT + 1):
			v.tick()
			fx = _flash(v, FLASH_ACT_1)
			if fx.is_empty():
				fin = fade
				break
			var a := fx[0].sprite.modulate.a
			if a > prev + 0.001:
				bad.append("salida tick %d: sube de %s a %s" % [fade, str(prev), str(a)])
				break
			prev = a
		if fin != FADE_OUT:
			bad.append("liberado en fade %d (esperado %d)" % [fin, FADE_OUT])
	if not _flash(v, FLASH_ACT_1).is_empty() or v.effects.get_child_count() != 0:
		bad.append("quedan nodos tras salir")
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


## 4. Reiniciar el nivel con el destello activo lo suelta sin esperar.
func test_reinicio_libera_destello() -> Variant:
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	level.eggman.flash_on = true
	for i in range(3):
		v.tick()
	if _flash(v, FLASH_ACT_1).is_empty():
		v.free()
		sc.free()
		return "no apareció el destello"
	v.effects.setup(level)  # nivel reiniciado sobre la misma vista
	if not _flash(v, FLASH_ACT_1).is_empty():
		v.free()
		sc.free()
		return "el destello sobrevive al reinicio del nivel"
	if v.effects.get_child_count() != 0:
		v.free()
		sc.free()
		return "quedan %d nodos tras el reinicio" % v.effects.get_child_count()
	v.free()
	sc.free()
	return true


## 5. Handle correcto en cada acto (como sparklegold: 1084 / 1332).
func test_handle_según_el_acto() -> Variant:
	var bad: Array = []
	var sc := _scene(9)
	var level: Level = sc.level
	var v := _view(level)
	var e := level.eggman
	if e == null:
		v.free()
		sc.free()
		return "sin eggman en el Acto 1"
	e.flash_on = true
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
	var f := level.fang
	if f == null:
		v.free()
		sc.free()
		return "sin fang en el Acto 2"
	f.flash_on = true
	v.tick()
	if _flash(v, FLASH_ACT_2).size() != 1:
		bad.append("Acto 2: no se creó el destello 1176")
	if _flash(v, FLASH_ACT_1).size() != 0:
		bad.append("Acto 2: aparece el destello 900")
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
