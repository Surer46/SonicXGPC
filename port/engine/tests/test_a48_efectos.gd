extends RefCounted
## A48a: pedazos de badnik (G220 #2143-#2149), salpicadura de agua (#1043, #1045)
## y burbujas bajo el agua (#1798-#1801, #1816-#1818).

const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(400, 240)

const EXPLOSION := 424
const DEBRIS := 922
const DEBRIS_EMITTER := 1047
const TRAIL_EXPLOSION := 913
const WATER_SPLASH := 213
const BUBBLE_SMALL := 1146


func _scene(input: InputSource = null) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, false, input if input != null else ReplayInput.new())
	return sc


func _view(level: Level, culling := false) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = culling
	v.setup(level)
	return v


# 1. G220 #2143-#2149: al destruir un badnik salen 3 'Explosion 2' (922, anims 0..2)
# y 3 'starl 3' (1047, ocultos) en su posición; los pedazos suben y caen con gravedad,
# 'starl 3' suelta 'Explosion' (913) cerca del jugador cada 6 ticks, y tras 600 ticks
# no queda ningún nodo sin liberar.
func test_badnik_suelta_pedazos() -> Variant:
	var sc := _scene()
	var lv: Level = sc.level
	var p: Player = sc.player
	p.x_sub = 200 * 256
	p.y_sub = 120 * 256
	var b := Frog.create(-1, "Mantis Badnik", 220, 120)
	lv.badniks.append(b)
	var v := _view(lv)
	v.tick()

	b.kill_by(p, lv)
	v.tick()

	var bad: Array = []
	var booms := v.effects.of_handle(EXPLOSION)
	var debris := v.effects.of_handle(DEBRIS)
	var emitters := v.effects.of_handle(DEBRIS_EMITTER)
	if booms.size() != 1 or debris.size() != 3 or emitters.size() != 3:
		bad.append("tick 1: boom=%d debris=%d emitters=%d" % [booms.size(), debris.size(), emitters.size()])
	else:
		for fx in debris:
			if fx.sprite.position != Vector2(220, 120) or not fx.sprite.visible:
				bad.append("pedazo inicial en %s visible=%s" % [str(fx.sprite.position), str(fx.sprite.visible)])
		for em in emitters:
			if em.sprite.visible:
				bad.append("starl 3 debe ir oculto (code=26)")

	var min_y := 120.0
	var max_y := 120.0
	var saw_trail := false
	for _t in 600:
		v.tick()
		for fx in v.effects.of_handle(DEBRIS):
			min_y = minf(min_y, fx.sprite.position.y)
			max_y = maxf(max_y, fx.sprite.position.y)
		if not v.effects.of_handle(TRAIL_EXPLOSION).is_empty():
			saw_trail = true

	if min_y >= 110.0 or max_y <= 130.0:
		bad.append("trayectoria sin arco: min_y=%s max_y=%s" % [str(min_y), str(max_y)])
	if not saw_trail:
		bad.append("nunca salió Explosion (913) desde starl 3")
	if v.effects.count() != 0 or v.effects.get_child_count() != 0:
		bad.append("tras 600 ticks quedan %d efectos y %d nodos" % [v.effects.count(), v.effects.get_child_count()])

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 2. Todos los tipos de badnik del Acto 1 sueltan los 3 pedazos (922) al morir.
func test_pedazos_en_todos_los_badniks() -> Variant:
	var bad: Array = []
	var kinds := ["mantis", "butterfly", "buzzbomber", "motobug", "crabmeat", "shooter", "asteron"]
	for kind: String in kinds:
		var sc := _scene()
		var lv: Level = sc.level
		var p: Player = sc.player
		p.x_sub = 200 * 256
		p.y_sub = 120 * 256
		var b: Badnik = null
		match kind:
			"mantis": b = Frog.create(-1, "Mantis Badnik", 220, 120)
			"butterfly": b = Butterfly.create(-1, "Butterfly", 220, 120)
			"buzzbomber": b = Buzzbomber.create(-1, "Badnik_Buzzbomber", 220, 120)
			"motobug": b = Motobug.create(-1, "HazardEnemy_Test 2", 220, 120)
			"crabmeat": b = Crabmeat.create(-1, "Badnik_Crabmeat", 220, 120)
			"shooter": b = ShooterBot.create(-1, "Shooter bot", 220, 120)
			"asteron": b = Asteron.create(-1, "Asteron 2", 220, 120)
		lv.badniks.append(b)
		var v := _view(lv)
		v.tick()
		if kind == "asteron":
			(b as Asteron).exploded.emit(b)
		else:
			b.kill_by(p, lv)
		v.tick()
		var cnt := v.effects.of_handle(DEBRIS).size()
		if cnt != 3:
			bad.append("%s: pedazos=%d" % [kind, cnt])
		v.free()
		sc.free()
	return true if bad.is_empty() else str(bad)


# 3. #1043 y #1045: al entrar y al salir del agua sale Effects_WaterSplash (213,
# anim 4) en (X del jugador, altura del agua) y se libera al acabar.
func test_salpicadura_agua_entrada_y_salida() -> Variant:
	var sc := _scene()
	var lv: Level = sc.level
	var p: Player = sc.player
	var w := WaterLevel.new()
	w.level_y = 200
	w.target_y = 200
	lv.set_water(w)
	p.x_sub = 215 * 256
	p.y_sub = 180 * 256
	p.underwater = false
	var v := _view(lv)
	var pe: PlayerEffects = v.player_effects
	v.tick()

	var bad: Array = []
	# Entrada al agua: señal water_splash(true) al cruzar por debajo de water_y = 200.
	p.x_sub = 215 * 256
	p.y_sub = 205 * 256
	p.water_splash.emit(true)
	v.tick()
	var sp_in := pe.of_handle(WATER_SPLASH)
	if sp_in.size() != 1:
		bad.append("entrada: salpicaduras=%d" % sp_in.size())
	else:
		if sp_in[0].sprite.position != Vector2(215, 200):
			bad.append("entrada en %s, esperada (215, 200)" % str(sp_in[0].sprite.position))
		if sp_in[0].anim != 4:
			bad.append("entrada anim=%d" % sp_in[0].anim)

	# Esperar a que termine la primera salpicadura (8 imágenes a vel 50 = 16 ticks).
	for _i in 30:
		v.tick()
	if not pe.of_handle(WATER_SPLASH).is_empty():
		bad.append("salpicadura de entrada no terminó")

	# Salida del agua: señal water_splash(false) en otra X.
	p.x_sub = 230 * 256
	p.y_sub = 190 * 256
	p.water_splash.emit(false)
	v.tick()
	var sp_out := pe.of_handle(WATER_SPLASH)
	if sp_out.size() != 1:
		bad.append("salida: salpicaduras=%d" % sp_out.size())
	elif sp_out[0].sprite.position != Vector2(230, 200):
		bad.append("salida en %s, esperada (230, 200)" % str(sp_out[0].sprite.position))

	for _i in 600:
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 4. #1800, #1801, #1816-#1818: bajo el agua sin escudo de agua salen burbujas
# 'Bubble Small' (1146) en (X, Y - 10) a los 60 y 96 ticks, suben con vaivén y se
# destruyen al llegar a water_y + 5. Con escudo de agua no salen.
func test_burbujas_bajo_el_agua() -> Variant:
	var sc := _scene()
	var lv: Level = sc.level
	var p: Player = sc.player
	var w := WaterLevel.new()
	w.level_y = 100
	w.target_y = 100
	lv.set_water(w)
	p.x_sub = 200 * 256
	p.y_sub = 260 * 256
	p.underwater = true
	p.grounded = true
	var v := _view(lv)
	var pe: PlayerEffects = v.player_effects

	var bad: Array = []
	var first_t := -1
	var second_t := -1
	var first_pos := Vector2.ZERO
	var moved_up := false
	var wobbled_x := false
	# v.setup() ya ejecutó el tick 1; los ticks 60 y 96 corresponden a t == 59 y t == 95.
	for t in range(1, 120):
		v.tick()
		var bubs := pe.of_handle(BUBBLE_SMALL)
		if first_t < 0 and bubs.size() >= 1:
			first_t = t
			first_pos = bubs[0].sprite.position
		elif first_t > 0 and bubs.size() >= 1:
			if bubs[0].sprite.position.y < first_pos.y - 4.0:
				moved_up = true
			if absf(bubs[0].sprite.position.x - first_pos.x) >= 1.0:
				wobbled_x = true
		if second_t < 0 and bubs.size() >= 2:
			second_t = t

	if first_t != 59 or second_t != 95:
		bad.append("ticks de burbuja first=%d (59) second=%d (95)" % [first_t, second_t])
	if first_pos != Vector2(200, 250):
		bad.append("posición inicial %s, esperada (200, 250)" % str(first_pos))
	if not moved_up or not wobbled_x:
		bad.append("movimiento burbuja: subió=%s vaivén=%s" % [str(moved_up), str(wobbled_x)])

	# Con escudo de agua no crea burbujas nuevas; las existentes suben y se liberan.
	p.shield = PlayerHealth.SHIELD_AQUA
	for _i in 600:
		v.tick()
	if not pe.of_handle(BUBBLE_SMALL).is_empty():
		bad.append("quedan %d burbujas tras 600 ticks con escudo de agua" % pe.of_handle(BUBBLE_SMALL).size())

	# Sin agua ni escudo: 0 nodos al final.
	p.shield = PlayerHealth.SHIELD_NONE
	p.underwater = false
	for _i in 5:
		v.tick()
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("quedan %d efectos y %d nodos" % [pe.count(), pe.get_child_count()])

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


# 5. El hash de ff1-ejemplo.sxr es idéntico con efectos y sin ellos.
func _play_example(with_effects: bool) -> Array:
	var f := ReplayFile.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr").simplify_path()
	if not f.load(path):
		return [f.error_message, Vector2i.ZERO, false]
	var sc: Node2D = SCENE.instantiate()
	sc.setup(f.screen, false, ReplayInput.new(f.frames))
	sc.level.rng_seed = f.rng_seed
	var v: LevelObjectsView = VIEW.new()
	v.effects_enabled = with_effects
	v.setup(sc.level)
	var h := 0
	for _i in f.frames.size():
		sc.level.tick()
		v.tick()
		h = ReplayFile.hash_step(h, sc.player)
	var pos := Vector2i(sc.player.x_sub, sc.player.y_sub)
	var ok := h == f.final_hash and pos == f.final_pos
	v.free()
	sc.free()
	return [h, pos, ok]


func test_replay_ff1_igual_con_y_sin_efectos() -> Variant:
	var with_fx := _play_example(true)
	var without_fx := _play_example(false)
	if with_fx[0] != without_fx[0] or with_fx[1] != without_fx[1] or not with_fx[2] or not without_fx[2]:
		return "con %s, sin %s" % [str(with_fx), str(without_fx)]
	return true
