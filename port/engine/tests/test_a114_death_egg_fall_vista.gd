extends RefCounted
## Pruebas de A114: vista DeathEggFallView (sprites, visibilidad, ADD, encuadre y overlays).

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [
	{"size": VIEW_16_9, "offset_x": 53.0},
	{"size": VIEW_16_10, "offset_x": 32.0},
	{"size": VIEW_4_3, "offset_x": 0.0},
]
const MAX_TICKS := 3000


func test_crea_reutiliza_y_oculta_sprites_y_no_muta_simulacion() -> Variant:
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	var ok := view.setup(sim, VIEW_16_10)
	if not ok:
		view.free()
		return "DeathEggFallView.setup() devolvió false"

	var ss_sp_t0: Sprite2D = view.actor_sprite("super_sonic")
	var tornado_sp_t0: Sprite2D = view.actor_sprite("tornado")
	var ss_ok := ss_sp_t0 != null and ss_sp_t0.visible and ss_sp_t0.texture != null
	var tornado_ok := tornado_sp_t0 != null and tornado_sp_t0.visible and tornado_sp_t0.texture != null
	var tick_before := sim.real_tick()
	var logic_before := sim.logic_tick()
	view.sync()
	var mutated := sim.real_tick() != tick_before or sim.logic_tick() != logic_before
	var same_tornado_node := view.actor_sprite("tornado") == tornado_sp_t0

	# Avanzar hasta que Super Sonic se transforme (desaparece super_sonic, aparece active_2 y efecto ADD ss2_*).
	var saw_add_ss2 := false
	var saw_ss_hidden := false
	var saw_active_2 := false
	var saw_normal_tornado := false
	var saw_skip_hint_sprite := false
	var t_transform := -1
	for i in 500:
		sim.step()
		view.sync()
		if view.actor_sprite("skip_hint") != null:
			saw_skip_hint_sprite = true
		var cur_ss := view.actor_sprite("super_sonic")
		if cur_ss != null and not cur_ss.visible and t_transform == -1:
			t_transform = i
			saw_ss_hidden = (cur_ss == ss_sp_t0)
		var a2 := view.actor_sprite("active_2")
		if a2 != null and a2.visible:
			saw_active_2 = true
		var t_sp := view.actor_sprite("tornado")
		if t_sp != null and t_sp.visible:
			var t_mat := t_sp.material as CanvasItemMaterial
			saw_normal_tornado = (t_mat == null or t_mat.blend_mode != CanvasItemMaterial.BLEND_MODE_ADD)
		var dict := view.actor_sprites()
		for id_key in dict.keys():
			if String(id_key).begins_with("ss2_"):
				var eff_sp := dict[id_key] as Sprite2D
				var mat := eff_sp.material as CanvasItemMaterial
				if eff_sp.visible and mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD:
					saw_add_ss2 = true
		if saw_ss_hidden and saw_active_2 and saw_add_ss2:
			break

	# Avanzar hasta que también desaparezca el efecto ADD de transformación.
	var saw_add_hidden := false
	for _i in 60:
		sim.step()
		view.sync()
		var dict2 := view.actor_sprites()
		for id_key in dict2.keys():
			if String(id_key).begins_with("ss2_"):
				var eff_sp := dict2[id_key] as Sprite2D
				if not eff_sp.visible:
					saw_add_hidden = true

	var reused_tornado_after := view.actor_sprite("tornado") == tornado_sp_t0
	view.free()

	if not ss_ok or not tornado_ok:
		return "no creó sprites visibles iniciales: ss=%s tornado=%s" % [str(ss_ok), str(tornado_ok)]
	if mutated:
		return "view.sync() mutó el estado de DeathEggFallSim"
	if not same_tornado_node or not reused_tornado_after:
		return "no reutilizó el nodo Sprite2D del actor tornado entre ticks"
	if not saw_ss_hidden or not saw_active_2:
		return "no ocultó super_sonic o no mostró active_2 tras transformación: ss_hidden=%s active_2=%s" % [
			str(saw_ss_hidden), str(saw_active_2)
		]
	if not saw_add_ss2 or not saw_normal_tornado:
		return "tinta ADD incorrecta: ss2_add=%s tornado_normal=%s" % [str(saw_add_ss2), str(saw_normal_tornado)]
	if not saw_add_hidden:
		return "no ocultó el sprite ss2 cuando terminó la animación"
	if saw_skip_hint_sprite:
		return "no debía dibujar el sprite fijo skip_hint (se usa UiInputHints)"
	return true


func test_destello_laser_y_fundido_cubren_toda_la_vista_y_frame_centrado() -> Variant:
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	if not view.setup(sim, VIEW_16_10):
		view.free()
		return "DeathEggFallView.setup() devolvió false"

	# En tick 0 el fade-in está en 1.0 y debe cubrir toda la vista en los tres aspectos.
	var aspect_errors: Array[String] = []
	for entry in ALL_VIEWS:
		var sz: Vector2i = entry["size"]
		var exp_ox: float = float(entry["offset_x"])
		view.set_view_size(sz)
		view.sync()
		var off := view.frame_offset()
		var layer := view.actors_layer()
		var fade := view.fade_rect()
		var flash := view.laser_flash_rect()
		if not is_equal_approx(off.x, exp_ox) or not is_equal_approx(layer.position.x, exp_ox):
			aspect_errors.append("frame no centrado en %s: offset=%s esperado_x=%s" % [str(sz), str(off), str(exp_ox)])
		if layer.clip_children != CanvasItem.CLIP_CHILDREN_DISABLED:
			aspect_errors.append("actors_layer no debe recortar en %s" % str(sz))
		if not fade.visible or Rect2(fade.position, fade.size) != Rect2(Vector2.ZERO, Vector2(sz)):
			aspect_errors.append("fade no cubre la vista en %s: vis=%s rect=%s" % [
				str(sz), str(fade.visible), str(Rect2(fade.position, fade.size))
			])
		if Rect2(flash.position, flash.size) != Rect2(Vector2.ZERO, Vector2(sz)):
			aspect_errors.append("laser_flash no cubre la vista en %s: rect=%s" % [
				str(sz), str(Rect2(flash.position, flash.size))
			])

	# Verificar destello láser real durante el primer disparo.
	view.set_view_size(VIEW_16_9)
	var saw_laser_1 := false
	var saw_laser_beam := false
	var saw_flash_mat_add := false
	var laser_cover_ok := true
	var saw_laser_off := false
	for _i in MAX_TICKS:
		sim.step()
		view.sync()
		if sim.laser_flash() == 1 and not saw_laser_1:
			saw_laser_1 = true
			var flash := view.laser_flash_rect()
			var beam := view.laser_sprite()
			var mat := flash.material as CanvasItemMaterial
			saw_flash_mat_add = mat != null and mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
			saw_laser_beam = beam != null and beam.visible and beam.texture != null
			for entry in ALL_VIEWS:
				var sz: Vector2i = entry["size"]
				view.set_view_size(sz)
				view.sync()
				var fr := Rect2(flash.position, flash.size)
				if not flash.visible or fr != Rect2(Vector2.ZERO, Vector2(sz)):
					laser_cover_ok = false
					aspect_errors.append("destello láser no cubrió %s: vis=%s rect=%s" % [str(sz), str(flash.visible), str(fr)])
			view.set_view_size(VIEW_16_9)
		elif saw_laser_1 and sim.laser_flash() == 0:
			saw_laser_off = not view.laser_flash_rect().visible and not view.laser_sprite().visible
			break

	# También comprobar que en 16:10 las nubes pueden existir fuera de [0, 320] sin ser recortadas.
	var saw_side_band_cloud := false
	sim.reset()
	view.set_view_size(VIEW_16_10)
	for _i in 200:
		sim.step()
		view.sync()
		var dict := view.actor_sprites()
		for id_key in dict.keys():
			if String(id_key).begins_with("cloud_"):
				var csp := dict[id_key] as Sprite2D
				if csp.visible and (csp.position.x < 0.0 or csp.position.x + csp.texture.get_width() > DeathEggFallSim.FRAME_WIDTH):
					saw_side_band_cloud = true
					break
		if saw_side_band_cloud:
			break

	view.free()

	if not aspect_errors.is_empty():
		return "; ".join(aspect_errors)
	if not saw_laser_1 or not saw_laser_beam or not saw_flash_mat_add or not laser_cover_ok or not saw_laser_off:
		return "fallo destello láser: l1=%s beam=%s add=%s cover=%s off=%s" % [
			str(saw_laser_1), str(saw_laser_beam), str(saw_flash_mat_add), str(laser_cover_ok), str(saw_laser_off)
		]
	if not saw_side_band_cloud:
		return "no se verificó ninguna nube extendiéndose en las bandas laterales"
	return true
