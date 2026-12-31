extends SceneTree
# Graba (o comprueba) las trazas del GDScript de las pruebas de Godot sobre mapas
# inventados (port/engine/tests/referencias/).
# godot --headless --path SXGPC/port --script <este> -- <grabar|comprobar>

const REFERENCE := "res://engine/tests/referencia_cosmic.gd"
const TESTS := {
	"res://engine/tests/test_a585_terreno_cosmic.gd": ["test_b_mutaciones_y_copia_propia"],
	"res://engine/tests/test_a600_jugador_cosmic_completo.gd": ["test_d_cortes_en_mapa_inventado"],
	"res://engine/tests/test_a601_tails_knuckles_cosmic.gd": ["test_a_cortes_iguales"],
	"res://engine/tests/test_a602_rampas_barras_cosmic.gd": [
		"test_a_cadena_en_los_dos_sentidos", "test_c_cambiadores_del_mapa", "test_d_funciones_sueltas",
	],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0] in ["grabar", "comprobar"]:
		push_error("uso: -- <grabar|comprobar>")
		quit(2)
		return
	var reference: GDScript = load(REFERENCE)
	reference.mode = args[0]
	for path: String in TESTS:
		var test: RefCounted = (load(path) as GDScript).new()
		for method: String in TESTS[path]:
			var result: Variant = test.call(method)
			if typeof(result) != TYPE_BOOL or result != true:
				print("ERROR: %s %s: %s" % [path.get_file(), method, str(result)])
				quit(1)
				return
	for name: String in reference.report:
		print("%s: %s" % [name, reference.report[name]])
	var same: bool = reference.report.is_empty()
	if args[0] == "comprobar":
		print("Trazas de Godot: ", "iguales al GDScript" if same else "NO coinciden")
		quit(0 if same else 1)
		return
	if same:
		print("Trazas de Godot: nada cambió")
	quit()
