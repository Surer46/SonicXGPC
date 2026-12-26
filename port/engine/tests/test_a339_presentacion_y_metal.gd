extends RefCounted
## A339: el jugador espera animado durante la presentación y Metal Sonic se
## dibuja por delante de la Master Emerald.

const ACT_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
## Lo que dura la tarjeta, de sobra: 5 s.
const TICKS := 300


func test_espera_animada_durante_la_tarjeta() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	var saved := MenuRoutes.launched_character_id
	var err := ""
	for id: String in ["sonic", "tails", "knuckles"]:
		MenuRoutes.launched_character_id = id
		var sc: Node2D = ACT_2.instantiate()
		tree.root.add_child(sc)
		if not sc.is_node_ready():
			sc._ready()
		var a: PlayerAnimator = sc.player.get_node("Animator")
		if not a.is_node_ready():
			a._ready()
		var first := a.sprite.texture
		var idle := a.current_direction()
		var frames := {}
		for _i in TICKS:
			sc._physics_process(1.0 / 60.0)
			frames[a.frame] = true
			if a.sprite.texture != idle.textures[a.frame]:
				err += "%s: no dibuja la imagen %d; " % [id, a.frame]
				break
		if frames.size() != idle.repeat_frame or frames.keys().max() >= idle.repeat_frame:
			err += "%s: imágenes %s; " % [id, frames.keys()]
		if sc.player.frame_count != 0 or sc.level.tick_count != 0:
			err += "%s: el nivel avanzó; " % id
		sc.level.tick()
		a.tick()
		if a.frame != 0 or a.accumulator != 0 or a.sprite.texture != first:
			err += "%s: el primer tick no empieza de cero; " % id
		tree.root.remove_child(sc)
		sc.free()
	MenuRoutes.launched_character_id = saved
	return true if err == "" else err


## En HYPER y en SUPER.
func test_metal_por_delante_de_la_master_emerald() -> Variant:
	var settings := UserSettings.active()
	var saved := settings.doomsday_form
	var err := ""
	for form: int in [UserSettings.DoomsdayForm.HYPER, UserSettings.DoomsdayForm.SUPER]:
		settings.doomsday_form = form
		var sc: Node2D = ACT_2.instantiate()
		if not sc.setup(Vector2i(426, 240), true, ReplayInput.new()):
			sc.free()
			settings.doomsday_form = saved
			return "setup falló"
		var names: Array = sc.level.zone_scenes.visible_parts().map(
			func(q: Dictionary) -> String: return q["object"])
		var metal := names.find("Active object 8")
		var master := names.find("Master Emerald")
		if master < 0 or metal < master:
			err += "forma %d: Metal %d, Master Emerald %d; " % [form, metal, master]
		sc.free()
	settings.doomsday_form = saved
	return true if err == "" else err
