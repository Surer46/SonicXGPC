extends SceneTree
# Escribe lo que da hoy el GDScript de SXGPC: godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>
func _initialize() -> void:
	# Lo que se vuelca es el GDScript, nunca la librería.
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	var f := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("md_trig.txt"), FileAccess.WRITE)
	for a in range(-300, 600): f.store_line("sin %d 0 %d" % [a, MdTrig.sin_md(a)]); f.store_line("cos %d 0 %d" % [a, MdTrig.cos_md(a)])
	for x in range(-128, 129): for y in range(-128, 129): f.store_line("ang %d %d %d" % [x, y, MdTrig.calc_angle(x, y)])
	for x in range(-8192, 8193, 173): for y in range(-8192, 8193, 191): f.store_line("ang %d %d %d" % [x, y, MdTrig.calc_angle(x, y)])
	f.close(); quit()
