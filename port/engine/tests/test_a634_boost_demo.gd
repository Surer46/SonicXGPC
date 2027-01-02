extends RefCounted
## A634: Boost de Sonic como en la demo de 2007 (solo dibujo y sonido):
## - Sunburst (5 imágenes, 1 por tick, fijo en el mundo, mezcla aditiva).
## - Destello de pantalla al acabar el estallido (5 pasos, vel 66, grises
##   255/188/123/58/0, fijo en pantalla, bajo HUD y controles, uno por Boost).
## - Estrella grande (star_0..3, -20..19 px, vel 43, una vuelta, aditiva).
## - Super Sonic sin cambios (boom Super sin destello, estrellas 903).
## - Invencibilidad conserva su rango de antes (-16..15 px).
## - Sonido demo_boost.wav presente; "dash" sigue siendo el del Peel Out.

const C := preload("res://engine/physics_constants.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(400, 240)
const SOUND_PATH := "res://assets/audio_demo/efectos/demo_boost.wav"
const EXPECTED_GRAYS: Array[int] = [255, 188, 123, 58, 0]


func _scene(screen := SCREEN) -> Array:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(screen, false, ReplayInput.new())
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.setup(sc.level)
	return [sc, sc.level, sc.player, v, v.player_effects]


static func _is_add(item: CanvasItem) -> bool:
	var mat := item.material as CanvasItemMaterial
	return mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD \
		and is_same(mat, BlendTable.shared_add_material())


func test_duracion_orden_y_un_solo_destello() -> Variant:
	var s := _scene()
	var sc: Node2D = s[0]
	var p: Player = s[2]
	var v: LevelObjectsView = s[3]
	var pe: PlayerEffects = s[4]
	var bad: Array = []

	var origin := Vector2i(p.pixel_x(), p.pixel_y())
	p.effect_requested.emit(C.CHAOS_DASH_BURST_EFFECT, Vector2i.ZERO, false)

	var flash_starts := 0
	var was_flashing := false
	var saw_sunburst := 0
	var flash_grays: Array[int] = []
	var last_gray := -1

	for t in range(1, 22):
		# Mover al jugador: el Sunburst debe quedarse fijo donde nació.
		p.set_pixel_position(origin.x + t * 8, origin.y)
		v.tick()
		var bursts := pe.boost_bursts()
		if t <= 5:
			if bursts.size() != 1:
				bad.append("tick %d: bursts=%d (1)" % [t, bursts.size()])
				continue
			var b: BoostBurst = bursts[0]
			if not b.is_sunburst_active() or b.is_flash_active():
				bad.append("tick %d: esperado sunburst sin destello" % t)
			else:
				saw_sunburst += 1
				var sp := b.sunburst_sprite()
				if not _is_add(sp):
					bad.append("tick %d: sunburst sin BLEND_MODE_ADD compartido" % t)
				if sp.position != Vector2(origin):
					bad.append("tick %d: sunburst se movió a %s (origen %s)" % [t, str(sp.position), str(origin)])
				if sp.offset != BoostBurst.SUNBURST_HOTSPOT:
					bad.append("tick %d: offset sunburst %s" % [t, str(sp.offset)])
				if sp.texture != BoostBurst.sunburst_textures()[t - 1]:
					bad.append("tick %d: textura sunburst incorrecta" % t)
		elif t <= 13:
			if bursts.size() != 1:
				bad.append("tick %d: bursts=%d (1)" % [t, bursts.size()])
				continue
			var b: BoostBurst = bursts[0]
			if b.is_sunburst_active() or not b.is_flash_active():
				bad.append("tick %d: esperado destello sin sunburst" % t)
			else:
				if not was_flashing:
					flash_starts += 1
					was_flashing = true
				var rect := b.flash_rect()
				var layer := b.flash_layer()
				if not _is_add(rect):
					bad.append("tick %d: destello sin BLEND_MODE_ADD compartido" % t)
				if layer.layer >= LevelHud.HUD_LAYER or layer.layer >= TouchControls.TOUCH_LAYER:
					bad.append("tick %d: layer del destello %d >= HUD/touch" % [t, layer.layer])
				var g := b.flash_gray()
				if g != last_gray:
					flash_grays.append(g)
					last_gray = g
		else:
			if not bursts.is_empty():
				bad.append("tick %d: el burst sigue vivo (%d)" % [t, bursts.size()])
			was_flashing = false

	if saw_sunburst != 5:
		bad.append("sunburst ticks=%d (5)" % saw_sunburst)
	if flash_starts != 1:
		bad.append("destellos=%d (1)" % flash_starts)
	if flash_grays != EXPECTED_GRAYS:
		bad.append("grises=%s (esperado %s)" % [str(flash_grays), str(EXPECTED_GRAYS)])
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("fugas al acabar: count=%d children=%d" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


func test_destello_cubre_anchos_de_vista() -> Variant:
	for width: int in [320, 427, 560]:
		var s := _scene(Vector2i(width, 240))
		var sc: Node2D = s[0]
		var p: Player = s[2]
		var v: LevelObjectsView = s[3]
		var pe: PlayerEffects = s[4]
		p.effect_requested.emit(C.CHAOS_DASH_BURST_EFFECT, Vector2i.ZERO, false)
		for _t in 6:
			v.tick()
		var bursts := pe.boost_bursts()
		if bursts.size() != 1 or not (bursts[0] as BoostBurst).is_flash_active():
			v.free()
			sc.free()
			return "ancho %d: sin destello en tick 6" % width
		var rect := (bursts[0] as BoostBurst).flash_rect()
		var ok := rect.size.x >= float(width) and rect.size.y >= 240.0
		var got_size := rect.size
		v.free()
		sc.free()
		if not ok:
			return "ancho %d: rect.size=%s no cubre la vista" % [width, str(got_size)]
	return true


func test_estrella_grande_rango_vida_y_cola() -> Variant:
	var s := _scene()
	var sc: Node2D = s[0]
	var p: Player = s[2]
	var v: LevelObjectsView = s[3]
	var pe: PlayerEffects = s[4]
	var bad: Array = []

	var origin := Vector2i(p.pixel_x(), p.pixel_y())
	var min_dx := 999
	var max_dx := -999
	var min_dy := 999
	var max_dy := -999
	for _i in 200:
		p.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)
	v.tick()
	var stars := pe.boost_stars_of(p)
	if stars.size() != 200:
		bad.append("creadas %d estrellas (200)" % stars.size())
	for st: PlayerEffects.Fx in stars:
		var dx := int(st.sprite.position.x) - origin.x
		var dy := int(st.sprite.position.y) - origin.y
		min_dx = mini(min_dx, dx)
		max_dx = maxi(max_dx, dx)
		min_dy = mini(min_dy, dy)
		max_dy = maxi(max_dy, dy)
		if dx < -20 or dx > 19 or dy < -20 or dy > 19:
			bad.append("fuera de rango: (%d, %d)" % [dx, dy])
		if not _is_add(st.sprite):
			bad.append("estrella sin BLEND_MODE_ADD compartido")
		if st.sprite.offset != BoostBurst.STAR_HOTSPOT:
			bad.append("offset estrella %s" % str(st.sprite.offset))
	if min_dx > -18 or max_dx < 17 or min_dy > -18 or max_dy < 17:
		bad.append("muestra no cubre el rango [-20..19]: x=[%d..%d] y=[%d..%d]" % [min_dx, max_dx, min_dy, max_dy])

	# Mover al jugador y comprobar vida exacta (10 ticks) y que la estrella no lo sigue.
	var first_pos := (stars[0] as PlayerEffects.Fx).sprite.position if not stars.is_empty() else Vector2.ZERO
	var last_tick := 1
	for t in range(2, 15):
		p.set_pixel_position(origin.x + t * 10, origin.y)
		v.tick()
		var alive := pe.boost_stars_of(p)
		if not alive.is_empty():
			last_tick = t
			if (alive[0] as PlayerEffects.Fx).sprite.position != first_pos:
				bad.append("tick %d: la estrella siguió al jugador" % t)
	if last_tick != 10:
		bad.append("vida de estrella=%d ticks (esperado 10)" % last_tick)
	if pe.count() != 0 or pe.get_child_count() != 0:
		bad.append("fugas de estrellas: count=%d children=%d" % [pe.count(), pe.get_child_count()])
	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


func test_super_sin_cambios_e_invencibilidad_conserva_rango() -> Variant:
	var s := _scene()
	var sc: Node2D = s[0]
	var p: Player = s[2]
	var v: LevelObjectsView = s[3]
	var pe: PlayerEffects = s[4]
	var bad: Array = []

	# Super Sonic: estallido = boom Super (1060) sin destello, estrella = 903.
	p.super_form.active = true
	p.gsp = 0x600
	p.effect_requested.emit(C.CHAOS_DASH_BURST_EFFECT, Vector2i.ZERO, false)
	p.effect_requested.emit(C.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)
	v.tick()
	if not pe.boost_bursts().is_empty():
		bad.append("Super Sonic creó BoostBurst con destello")
	if pe.of_handle(PlayerEffects.HANDLE_SUPER_BOOM).is_empty():
		bad.append("Super Sonic no creó boom Super (1060)")
	if pe.of_handle(PlayerEffects.HANDLE_BOOST_STAR).is_empty():
		bad.append("Super Sonic no usó estrella 903")
	if not pe.boost_stars_of(p).is_empty():
		bad.append("Super Sonic creó estrella grande de la demo")

	# Invencibilidad: rango -16..15 px (constantes propias).
	var origin := Vector2i(p.pixel_x(), p.pixel_y())
	for _i in 200:
		var j := pe._star_jitter()
		if j.x < -16 or j.x > 15 or j.y < -16 or j.y > 15:
			bad.append("invencibilidad fuera de [-16..15]: %s" % str(j))
			break
	if PlayerEffects.INVINCIBLE_STAR_SPREAD != 32 or PlayerEffects.INVINCIBLE_STAR_OFFSET != -16:
		bad.append("constantes de invencibilidad alteradas")
	if origin != Vector2i(p.pixel_x(), p.pixel_y()):
		bad.append("el jugador se movió durante la prueba")

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)


func test_jugador_eliminado_libera_burst_y_sonido_existe() -> Variant:
	var s := _scene()
	var sc: Node2D = s[0]
	var lv: Level = s[1]
	var p1: Player = s[2]
	var v: LevelObjectsView = s[3]
	var pe: PlayerEffects = s[4]
	var bad: Array = []

	var p2 := lv.add_player(ReplayInput.new(), p1.pixel_x() + 100, p1.pixel_y())
	v.tick()
	p2.effect_requested.emit(C.CHAOS_DASH_BURST_EFFECT, Vector2i.ZERO, false)
	v.tick()
	if pe.boost_bursts().size() != 1:
		bad.append("no se creó el BoostBurst de p2")
	lv.remove_player(p2)
	v.tick()
	if not pe.boost_bursts().is_empty():
		bad.append("no se liberó el BoostBurst al quitar a p2")

	# Sonido existente y constante "dash" intacta.
	if not FileAccess.file_exists(SOUND_PATH):
		bad.append("falta %s" % SOUND_PATH)
	if SampleNames.DASH != "dash":
		bad.append("SampleNames.DASH cambió a '%s'" % SampleNames.DASH)
	if SampleNames.DEMO_BOOST != C.CHAOS_DASH_SOUND or C.CHAOS_DASH_SOUND != "demo_boost":
		bad.append("constante de sonido incorrecta: %s / %s" % [SampleNames.DEMO_BOOST, C.CHAOS_DASH_SOUND])

	v.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
