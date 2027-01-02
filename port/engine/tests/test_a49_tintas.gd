extends RefCounted
## A49: cada efecto con la mezcla del original (.mfa), desde una sola tabla
## compartida (BlendTable.HANDLE_BLENDS) y un solo CanvasItemMaterial aditivo.
##
## Los valores esperados salen directamente de la tabla del .mfa (ADD 0x9, OR 0x5
## -> BLEND_MODE_ADD; BLEND n -> alfa (128 - n) / 128; Normal 0x0 -> sin material
## ni alfa), no de las constantes del código.

const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const H := preload("res://engine/tests/helpers.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const PhysicsC := preload("res://engine/physics_constants.gd")
const FF1 := "res://assets/final_fall/collision/act1.json"
const FF2 := "res://assets/final_fall/collision/act2.json"
const WATER := "res://assets/water/water.json"
const LAYOUT1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT2 := "res://assets/final_fall/layout/act2.json"
const FRAME1 := 9
const FRAME2 := 10
const EPS := 0.0001

## Handles ADD (0x9) y OR (0x5) aplicados en el port.
## 1274: Active 73 (fuego del jefe 2). 1172 / 1310: Active object 11 / 10 (láseres).
## 1290: Active 19 (esmeraldas de Metal Sonic).
const EXPECTED_ADD := [424, 913, 1040, 1048, 1068, 1116, 1274,
	546, 1336, 1084, 1332, 1146, 1154, 1172, 1290, 1310]
## Handles BLEND n -> alfa esperada (128 - n) / 128.
const EXPECTED_BLEND := {
	462: (128.0 - 100.0) / 128.0,  # Effects_Dust01: BLEND 100
	242: (128.0 - 75.0) / 128.0,   # Shield_Normal: BLEND 48 -> #2302 pasa a 75
}
## Controles normales (0x0): sin material y alfa 1.0.
const EXPECTED_NORMAL := [645, 900, 903, 344, 213]


static func _is_add(sprite: Sprite2D) -> bool:
	var mat := sprite.material as CanvasItemMaterial
	return mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD \
		and absf(sprite.modulate.a - 1.0) <= EPS


static func _is_blend(sprite: Sprite2D, alpha: float) -> bool:
	return sprite.material == null and absf(sprite.modulate.a - alpha) <= EPS


static func _is_normal(sprite: Sprite2D) -> bool:
	return sprite.material == null and absf(sprite.modulate.a - 1.0) <= EPS


func _make_scene(act: int) -> Array:
	var root := Node2D.new()
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(427, 240)
	root.add_child(lv)
	var col := FF1 if act == 1 else FF2
	var lay := LAYOUT1 if act == 1 else LAYOUT2
	var frame := FRAME1 if act == 1 else FRAME2
	var start := H.apply_ff_zone(lv, act)
	if not lv.load_level(col, WATER, frame, start, lay):
		root.free()
		return []
	lv.add_player(ReplayInput.new(), start.x, start.y)
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	root.add_child(view)
	if not view.setup(lv):
		root.free()
		return []
	return [root, lv, view]


func test_level_effects_mezclas_y_control_normal() -> Variant:
	var s1 := _make_scene(1)
	if s1.is_empty():
		return "no se pudo armar Acto 1"
	var root1: Node2D = s1[0]
	var lv1: Level = s1[1]
	var view1: LevelObjectsView = s1[2]
	var fx_node := view1.effects
	var shared_mat: CanvasItemMaterial = null

	# Effects_Explosion01 (424) y Boss Explosion (645, normal)
	fx_node._on_event_effect("Effects_Explosion01", Vector2i(100, 100))
	fx_node._on_event_effect("Boss Explosion", Vector2i(120, 100))
	# Explosion (913, estela de pedazos de explosión)
	fx_node._spawn(fx_node.KIND_ONCE, 913, 4, Vector2i(140, 100))
	# Active 81 (1040), Active 82 (1048) y Boss Destroy (900, normal)
	if lv1.eggman == null:
		root1.free()
		return "Acto 1 sin EggmanBoss"
	lv1.eggman.trail.append({"x": 200, "y": 200, "age": 0})
	lv1.eggman.flames.append({"x": 210, "y": 200, "age": 0})
	lv1.eggman.flash_on = true
	# sparklegold Acto 1 (1084)
	if lv1.giant_rings.is_empty():
		root1.free()
		return "Acto 1 sin GiantRing"
	lv1.giant_rings[0].sparkles.append({"x": 300, "y": 300, "age": 0})
	# Active 42 (1116, destello del letrero)
	if lv1.act_end == null:
		root1.free()
		return "Acto 1 sin act_end"
	var sign_post := Signpost.create(350, 300)
	sign_post.sparkles.append({"x": 350, "y": 300, "life": PhysicsC.SIGNPOST_SPARKLE_LIFE})
	lv1.act_end.signpost = sign_post

	view1.tick()

	for h: int in [424, 913, 1040, 1048, 1084, 1116]:
		var list: Array = fx_node.of_handle(h)
		if list.is_empty():
			root1.free()
			return "LevelEffects no creó sprite para handle %d" % h
		var sp: Sprite2D = list[0].sprite
		if not _is_add(sp):
			var msg := "handle %d en LevelEffects no tiene BLEND_MODE_ADD (mat=%s, a=%.3f)" % [h, str(sp.material), sp.modulate.a]
			root1.free()
			return msg
		if shared_mat == null:
			shared_mat = sp.material as CanvasItemMaterial
		elif not is_same(sp.material, shared_mat):
			root1.free()
			return "handle %d no comparte el mismo CanvasItemMaterial aditivo" % h

	for h: int in [645]:
		var list: Array = fx_node.of_handle(h)
		if list.is_empty():
			root1.free()
			return "LevelEffects no creó control normal para handle %d" % h
		var sp: Sprite2D = list[0].sprite
		if not _is_normal(sp):
			var msg := "control normal %d lleva material o alfa cambiada (mat=%s, a=%.3f)" % [h, str(sp.material), sp.modulate.a]
			root1.free()
			return msg
	# El destello del jefe (900, Boss Destroy) es un ColorRect normal que acaba
	# de empezar su entrada (alfa 1/15): aquí solo se comprueba que exista, esté
	# visible y no lleve material; su alfa se mira al acabar la entrada.
	var flash_start: ColorRect = fx_node.boss_flash_rect()
	if flash_start == null:
		root1.free()
		return "LevelEffects no creó el destello del jefe (900)"
	if not flash_start.visible or flash_start.material != null:
		var msg := "control normal destello 900 invisible o con material (vis=%s, mat=%s)" % [
			str(flash_start.visible), str(flash_start.material)]
		root1.free()
		return msg
	# 'Boss Destroy' (900) entra de alfa 0 a 1 en 15 ticks (A58): al acabar la
	# entrada su alfa es 1.
	for _i in range(14):
		view1.tick()
	var flash_rect: ColorRect = fx_node.boss_flash_rect()
	if flash_rect == null:
		root1.free()
		return "LevelEffects liberó el destello 900 antes de acabar la entrada"
	if not flash_rect.visible or flash_rect.material != null or absf(flash_rect.color.a - 1.0) > EPS:
		var msg := "destello 900 tras 15 ticks: vis=%s, mat=%s, a=%.3f (esperado visible, sin material y alfa 1)" % [
			str(flash_rect.visible), str(flash_rect.material), flash_rect.color.a]
		root1.free()
		return msg

	root1.free()

	# sparklegold Acto 2 (1332)
	var s2 := _make_scene(2)
	if s2.is_empty():
		return "no se pudo armar Acto 2"
	var root2: Node2D = s2[0]
	var lv2: Level = s2[1]
	var view2: LevelObjectsView = s2[2]
	if lv2.giant_rings.is_empty():
		root2.free()
		return "Acto 2 sin GiantRing"
	lv2.giant_rings[0].sparkles.append({"x": 300, "y": 300, "age": 0})
	view2.tick()
	var g2: Array = view2.effects.of_handle(1332)
	if g2.is_empty():
		root2.free()
		return "LevelEffects Acto 2 no creó sparklegold (1332)"
	var sp2: Sprite2D = g2[0].sprite
	if not _is_add(sp2) or not is_same(sp2.material, shared_mat):
		root2.free()
		return "sparklegold Acto 2 (1332) sin BLEND_MODE_ADD compartido"
	root2.free()
	return true


func test_player_effects_mezclas_y_controles_normales() -> Variant:
	var s1 := _make_scene(1)
	if s1.is_empty():
		return "no se pudo armar Acto 1"
	var root1: Node2D = s1[0]
	var lv1: Level = s1[1]
	var view1: LevelObjectsView = s1[2]
	var p: Player = lv1.players[0]
	var pfx: PlayerEffects = view1.player_effects
	var shared_mat := BlendTable.shared_add_material()

	# Peel Out Boom Acto 1 (546), estrella boost demo (ADD), Effects_Dust01 (462, BLEND 100)
	p.character.peelout.active = true
	p.effect_requested.emit(PhysicsC.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	p.effect_requested.emit(PhysicsC.CHAOS_DASH_STAR_EFFECT, Vector2i.ZERO, false)
	p.effect_requested.emit(PhysicsC.PEELOUT_DUST_EFFECT, Vector2i.ZERO, false)
	# starl 4 (903, normal): sigue usándose en Super Sonic
	var s903 := pfx._new_fx(903, 0, 0, 0)
	if s903 == null:
		root1.free()
		return "PlayerEffects no pudo crear starl 4 (903)"
	if not _is_normal(s903.sprite):
		s903.sprite.free()
		root1.free()
		return "control normal 903 en PlayerEffects lleva material o alfa cambiada"
	pfx.remove_child(s903.sprite)
	s903.sprite.free()
	# Effects_WaterSplash (213, normal)
	p.water_splash.emit(true)
	# Active 66 (344, polvo del spindash, normal)
	p.spindash = true
	# Bubble Small (1146, OR -> ADD): jugador bajo la superficie para que no se borre
	p.set_pixel_position(p.pixel_x(), lv1.water_level.level_y + 100)
	pfx._spawn_bubble(p, 0)
	# Bubble Small 2 (1154, OR -> ADD)
	var b2 := pfx._new_fx(1154, 0, 0, 0)
	if b2 == null:
		root1.free()
		return "PlayerEffects no pudo crear Bubble Small 2 (1154)"
	if not _is_add(b2.sprite) or not is_same(b2.sprite.material, shared_mat):
		b2.sprite.free()
		root1.free()
		return "Bubble Small 2 (1154) sin BLEND_MODE_ADD compartido"
	pfx.remove_child(b2.sprite)
	b2.sprite.free()
	# Active 30 (1068, estrellas de invencibilidad, ADD)
	p.invincible = true
	view1.tick()

	for h: int in [546, 1068, 1146]:
		var list: Array = pfx.of_handle(h)
		if list.is_empty():
			root1.free()
			return "PlayerEffects no creó sprite para handle %d" % h
		var sp: Sprite2D = list[0].sprite
		if not _is_add(sp) or not is_same(sp.material, shared_mat):
			var msg := "handle %d en PlayerEffects sin BLEND_MODE_ADD compartido (mat=%s, a=%.3f)" % [h, str(sp.material), sp.modulate.a]
			root1.free()
			return msg

	var dust_list: Array = pfx.of_handle(462)
	if dust_list.is_empty():
		root1.free()
		return "PlayerEffects no creó Effects_Dust01 (462)"
	var dust_sp: Sprite2D = dust_list[0].sprite
	if not _is_blend(dust_sp, EXPECTED_BLEND[462]):
		var msg := "Effects_Dust01 (462) debe tener alfa %.5f sin material (mat=%s, a=%.5f)" % [
			EXPECTED_BLEND[462], str(dust_sp.material), dust_sp.modulate.a]
		root1.free()
		return msg

	var demo_stars: Array = pfx.boost_stars_of(p)
	if demo_stars.is_empty():
		root1.free()
		return "PlayerEffects no creó estrella grande del Boost"
	var demo_star_sp: Sprite2D = demo_stars[0].sprite
	if not _is_add(demo_star_sp) or not is_same(demo_star_sp.material, shared_mat):
		root1.free()
		return "estrella grande del Boost sin BLEND_MODE_ADD compartido"

	for h: int in [344, 213]:
		var list: Array = pfx.of_handle(h)
		if list.is_empty():
			root1.free()
			return "PlayerEffects no creó control normal para handle %d" % h
		var sp: Sprite2D = list[0].sprite
		if not _is_normal(sp):
			var msg := "control normal %d en PlayerEffects lleva material o alfa cambiada (mat=%s, a=%.3f)" % [
				h, str(sp.material), sp.modulate.a]
			root1.free()
			return msg

	# Shield_Normal (242, BLEND 75): sin invencibilidad para que se dibuje
	p.invincible = false
	p.shield = PlayerHealth.SHIELD_NORMAL
	view1.tick()
	var sh_list: Array = pfx.of_handle(242)
	if sh_list.is_empty():
		root1.free()
		return "PlayerEffects no creó Shield_Normal (242)"
	var sh_sp: Sprite2D = sh_list[0].sprite
	if not _is_blend(sh_sp, EXPECTED_BLEND[242]):
		var msg := "Shield_Normal (242) debe tener alfa %.5f sin material (mat=%s, a=%.5f)" % [
			EXPECTED_BLEND[242], str(sh_sp.material), sh_sp.modulate.a]
		root1.free()
		return msg

	root1.free()

	# Peel Out Boom Acto 2 (1336)
	var s2 := _make_scene(2)
	if s2.is_empty():
		return "no se pudo armar Acto 2"
	var root2: Node2D = s2[0]
	var lv2: Level = s2[1]
	var view2: LevelObjectsView = s2[2]
	var p2: Player = lv2.players[0]
	p2.character.peelout.active = true
	p2.effect_requested.emit(PhysicsC.PEELOUT_BOOM_EFFECT, Vector2i.ZERO, false)
	view2.tick()
	var boom2: Array = view2.player_effects.of_handle(1336)
	if boom2.is_empty():
		root2.free()
		return "PlayerEffects Acto 2 no creó Peel Out Boom (1336)"
	var boom2_sp: Sprite2D = boom2[0].sprite
	if not _is_add(boom2_sp) or not is_same(boom2_sp.material, shared_mat):
		root2.free()
		return "Peel Out Boom Acto 2 (1336) sin BLEND_MODE_ADD compartido"
	root2.free()
	return true


func test_level_objects_view_usa_tabla_y_mantiene_normales() -> Variant:
	var s1 := _make_scene(1)
	if s1.is_empty():
		return "no se pudo armar Acto 1"
	var root1: Node2D = s1[0]
	var lv1: Level = s1[1]
	var view1: LevelObjectsView = s1[2]
	var shared_mat := BlendTable.shared_add_material()

	# Objeto normal del nivel (un anillo): sin material y alfa 1.0
	if lv1.rings.is_empty():
		root1.free()
		return "Acto 1 sin anillos"
	var ring_sp := view1.sprite_of(lv1.rings[0].get_instance_id())
	if ring_sp == null or not _is_normal(ring_sp):
		root1.free()
		return "anillo en LevelObjectsView no tiene tinta normal"

	# _draw_entry con un handle de la tabla aplica la mezcla y al pasar a normal la limpia
	var e := view1._draw_entry(&"probe_a49", -1, 424, -1, 0, 0, true, 4, 0)
	if not _is_add(e.sprite) or not is_same(e.sprite.material, shared_mat):
		root1.free()
		return "LevelObjectsView._draw_entry no aplicó BLEND_MODE_ADD compartido a 424"
	e = view1._draw_entry(&"probe_a49", -1, 462, -1, 0, 0, true, 4, 0)
	if not _is_blend(e.sprite, EXPECTED_BLEND[462]):
		root1.free()
		return "LevelObjectsView._draw_entry no aplicó BLEND 100 a 462"
	e = view1._draw_entry(&"probe_a49", -1, 645, -1, 0, 0, true, 0, 0)
	if not _is_normal(e.sprite):
		root1.free()
		return "LevelObjectsView._draw_entry no restauró tinta normal al cambiar a 645"

	root1.free()
	return true


func test_tabla_completa_y_sin_normales() -> Variant:
	var shared_mat := BlendTable.shared_add_material()
	var sp := Sprite2D.new()
	for h: int in EXPECTED_ADD:
		BlendTable.apply_blend(sp, h)
		if not _is_add(sp) or not is_same(sp.material, shared_mat):
			sp.free()
			return "apply_blend(%d) no aplicó ADD compartido" % h
	for h: int in EXPECTED_BLEND:
		BlendTable.apply_blend(sp, h)
		if not _is_blend(sp, EXPECTED_BLEND[h]):
			sp.free()
			return "apply_blend(%d) no aplicó alfa %.5f" % [h, EXPECTED_BLEND[h]]
	for h: int in EXPECTED_NORMAL:
		BlendTable.apply_blend(sp, h)
		if not _is_normal(sp):
			sp.free()
			return "apply_blend(%d) alteró un handle normal" % h
	sp.free()
	return true
