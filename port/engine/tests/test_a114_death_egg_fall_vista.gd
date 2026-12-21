extends RefCounted
## Pruebas de A114: vista DeathEggFallView (sprites, visibilidad, ADD, encuadre y recorte).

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


func test_fundido_cubre_la_vista_y_actores_recortados_al_frame() -> Variant:
	var sim := DeathEggFallSim.new()
	var view := DeathEggFallView.new()
	if not view.setup(sim, VIEW_16_10):
		view.free()
		return "DeathEggFallView.setup() devolvió false"

	var errors: Array[String] = []
	# En tick 0 el fade-in está en 1.0 y debe cubrir toda la vista en los tres aspectos.
	for entry in ALL_VIEWS:
		var sz: Vector2i = entry["size"]
		var exp_ox: float = float(entry["offset_x"])
		view.set_view_size(sz)
		view.sync()
		var clip := view.frame_clip()
		var fade := view.fade_rect()
		var actors_x := clip.position.x + view.actors_layer().position.x
		if not is_equal_approx(actors_x, exp_ox) or not is_equal_approx(view.clouds_layer().position.x, exp_ox):
			errors.append("frame no centrado en %s: actores_x=%s esperado=%s" % [str(sz), str(actors_x), str(exp_ox)])
		if not clip.clip_contents or clip.position != Vector2(exp_ox, 0.0) or clip.size != Vector2(320.0, sz.y):
			errors.append("recorte del frame mal en %s: pos=%s size=%s" % [str(sz), str(clip.position), str(clip.size)])
		if not fade.visible or Rect2(fade.position, fade.size) != Rect2(Vector2.ZERO, Vector2(sz)):
			errors.append("fade no cubre la vista en %s: vis=%s rect=%s" % [
				str(sz), str(fade.visible), str(Rect2(fade.position, fade.size))
			])

	# Toda la escena: solo las nubes quedan fuera del recorte; los rayos se dibujan
	# en la posición del objeto y las nubes solo saltan fuera de la vista.
	view.set_view_size(VIEW_16_9)
	var saw_laser := {}
	var saw_side_band_cloud := false
	var last_cloud_x := {}
	for _i in MAX_TICKS:
		sim.step()
		view.sync()
		var dict := view.actor_sprites()
		for id_key in dict.keys():
			var id := String(id_key)
			var sp := dict[id_key] as Sprite2D
			if not sp.visible:
				continue
			var is_cloud := id.begins_with("cloud_")
			var expected_parent: Node = view.clouds_layer() if is_cloud else view.actors_layer()
			if sp.get_parent() != expected_parent and errors.size() < 5:
				errors.append("%s en la capa equivocada" % id)
			if id.begins_with("laser_"):
				saw_laser[id] = sp.position.x
			if is_cloud:
				var left := sp.position.x + 53.0
				var right := left + sp.texture.get_width()
				if left < 53.0 or right > 373.0:
					saw_side_band_cloud = true
				# Un salto de vuelta solo vale si la nube está fuera de la vista.
				if last_cloud_x.has(id) and left - float(last_cloud_x[id]) > 100.0:
					# (margen: la nube avanza hasta 6 px en el tick en que da la vuelta).
					if left < float(VIEW_16_9.x) or float(last_cloud_x[id]) + sp.texture.get_width() > 7.0:
						if errors.size() < 5:
							errors.append("%s saltó a la vista: %s -> %s" % [id, str(last_cloud_x[id]), str(left)])
				last_cloud_x[id] = left
		if sim.is_finished():
			break

	var clip_is_parent := view.actors_layer().get_parent() == view.frame_clip()
	var clouds_free := view.clouds_layer().get_parent() == view
	view.free()

	if not errors.is_empty():
		return "; ".join(errors)
	if not clip_is_parent or not clouds_free:
		return "jerarquía de recorte incorrecta: actores=%s nubes=%s" % [str(clip_is_parent), str(clouds_free)]
	if saw_laser.get("laser_1") != -40.0 or saw_laser.get("laser_2") != -34.0:
		return "rayos fuera de la posición del objeto: %s" % str(saw_laser)
	if not saw_side_band_cloud:
		return "no se verificó ninguna nube extendiéndose en las bandas laterales"
	return true
