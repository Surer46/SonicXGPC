extends SceneTree
# Escribe nucleo/constantes.h con los valores que calcula Godot al cargar
# physics_constants.gd: godot --headless --path cosmic/herramientas --script <este> -- <physics_constants.gd> <constantes.h>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var guion := GDScript.new()
	guion.source_code = FileAccess.get_file_as_string(args[0]).replace("class_name PhysicsConstants", "")
	if guion.reload() != OK:
		quit(1); return
	var mapa := guion.get_script_constant_map()
	var nombres := mapa.keys().map(func(k: Variant) -> String: return str(k)); nombres.sort()
	var fuera: Array[String] = []
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_line("// Generado por herramientas/genera_constantes.gd. No editar a mano.\n#pragma once\n#include <cstdint>\n\nnamespace cosmic::constantes {")
	for n: String in nombres:
		var v: Variant = mapa[n]
		match typeof(v):
			TYPE_INT: f.store_line("inline constexpr int64_t %s = %d;" % [n, v])
			TYPE_BOOL: f.store_line("inline constexpr bool %s = %s;" % [n, "true" if v else "false"])
			TYPE_FLOAT:
				var t := String.num_scientific(v)
				if t.to_float() != v:
					push_error("se pierde precisión en " + n); quit(1); return
				f.store_line("inline constexpr double %s = %s;" % [n, t if "e" in t or "." in t else t + ".0"])
			_: fuera.append(n)
	f.store_line("} // namespace cosmic::constantes")
	for n in fuera: f.store_line("// Sin exportar (tipo compuesto): " + n)
	f.close()
	print("constantes=%d compuestas=%d" % [nombres.size() - fuera.size(), fuera.size()])
	quit()
