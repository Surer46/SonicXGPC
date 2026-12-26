extends RefCounted
## A229: la estructura del proyecto se comprueba sola.
##
## Única prueba de estructura del proyecto: las demás tareas la amplían en vez
## de crear otra. Revisa port/engine, port/menus y port/levels (sin tests/ ni
## debug/) con siete reglas:
##   1. La simulación no usa clases ni rutas de presentation, menus ni levels.
##   2. El motor no usa rutas de res://levels ni res://menus ni nombra zonas en
##      el código (los comentarios no cuentan).
##   3. Ninguna función pasa de 80 líneas y ningún archivo de 1000, salvo
##      physics_constants.gd.
##   4. Las vistas (archivos de classic/ y touch/) no nombran clases ni rutas de
##      la otra interfaz ni de las pantallas (*_screen.gd y PauseMenu).
##   5. Los archivos comunes de menús y opciones no nombran clases ni rutas de
##      classic/ ni de touch/, salvo las pantallas y quien monta las vistas.
##   6. El motor no nombra en el código ninguna clase definida en port/levels, ni
##      a sus jefes (A294).
##   7. En port/engine no hay rutas a datos de una zona (.gd sin comentarios y
##      .json), salvo la del arte común; replay/ y debug/ aparte (A315).
##
## Lo que hoy incumple está en las listas de excepciones, con su medida actual:
## la prueba falla si aparece un caso nuevo, si uno crece o si uno ya cumple y
## sigue en la lista. Solo pueden encogerse.

const ROOT_DIRS := ["res://engine", "res://menus", "res://levels"]
## Subcarpetas que no se revisan (pruebas y herramientas de depuración).
const EXCLUDED_DIRS := ["tests", "debug"]

## Abreviaturas de zona que no coinciden con el nombre de su carpeta (FF1 =
## acto 1, FF2 = acto 2). El resto de nombres sale de las carpetas de
## res://levels, así una zona nueva queda vigilada sola.
const ZONE_ALIASES := {
	"final_fall": ["ff1", "ff2"],
}

const MAX_FUNCTION_LINES := 80
const MAX_FILE_LINES := 1000
## Archivo exento del tope de líneas (regla 7: todas las constantes de física).
const FILE_LINES_EXEMPT := ["res://engine/physics_constants.gd"]

## Excepciones medidas el 2026-12-23. Cada valor es la medida actual; la prueba
## falla si sube, si el caso desaparece sin quitarlo de aquí o si aparece otro.
## Funciones: "<archivo>::<nombre>#<n>" (n = orden entre las del mismo nombre) -> líneas.
## Lo que queda está fuera de los menús y del dibujo (A231 no lo toca): es
## simulación y replay, donde partir exige su propia tarea con replays iguales.
const LONG_FUNCTIONS := {
	# Lectura del formato .sxr, un caso por línea de cabecera.
	"res://engine/replay/replay_file.gd::from_text#1": 82,
	# Orden fijo del tick del nivel: partirlo arriesga los replays.
	"res://engine/simulation/level/level.gd::tick#1": 89,
}
## Archivos: "<archivo>" -> líneas.
const LONG_FILES := {}
## Nombres de zona en el código del motor: "<archivo>" -> apariciones.
const ZONE_NAME_HITS := {
	# Constantes por zona: la regla 7 las obliga a vivir en este archivo.
	"res://engine/physics_constants.gd": 86,
	# level_parallax tiene un estado propio de ff2. player_animation_data: el arte
	# común sigue en assets/final_fall/ (moverlo cambia el exportador).
	"res://engine/presentation/level/level_parallax.gd": 2,
	"res://engine/presentation/player/player_animation_data.gd": 1,
	# Los replays precargan las escenas de acto (fuera del alcance de A231).
	"res://engine/replay/replay_session.gd": 2,
}
## Rutas res://levels o res://menus en el motor: "<archivo>" -> apariciones.
const ENGINE_LEVEL_PATHS := {
	# Las mismas dos escenas de acto que precargan los replays.
	"res://engine/replay/replay_session.gd": 2,
}
## Jefes de las zonas que el motor no nombra ni en cadenas (mayúsculas
## exactas; las constantes FANG_* y EGGMAN_* no cuentan).
const BOSS_WORDS := ["fang", "eggman"]
## El monitor de contenido "eggman" es del motor: se quita antes de buscar.
const EGGMAN_MONITOR := "\"eggman\""
## Clases o jefes de port/levels en el código del motor: "<archivo>" ->
## apariciones. physics_constants.gd queda fuera (regla 7).
const ENGINE_LEVEL_NAMES := {}
## Capas de dibujo usadas desde la simulación:"<archivo>" -> apariciones.
const SIMULATION_LAYER_HITS := {
	# Deuda previa del nivel; es simulación, fuera del alcance de A231.
	"res://engine/simulation/level/level.gd": 1,
}
## Vistas que nombran a la otra interfaz o a una pantalla:
## "<nombre de archivo>::<clase o ruta>" -> apariciones. Por nombre de archivo,
## para que mover la vista de carpeta no oculte ni duplique el caso.
const VIEW_SEPARATION_HITS := {}
## Carpetas donde vive lo común de menús y opciones (regla 5).
const MENU_DIRS := ["res://menus/", "res://engine/presentation/ui/"]
## Además de las pantallas, montan las vistas y por eso las nombran.
const VIEW_MOUNTERS := ["menu_views.gd", "pause_options_panel.gd", "options_touch_controller.gd",
	"form_question.gd", "layout_editor.gd"]
## Comunes que nombran una vista: "<nombre de archivo>::<clase o ruta>" ->
## apariciones.
const COMMON_VIEW_HITS := {}


# --- Lectura de archivos -----------------------------------------------------

static func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if sub.begins_with(".") or EXCLUDED_DIRS.has(sub):
			continue
		_collect_gd(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.ends_with(".gd"):
			out.append(dir_path.path_join(file))


static func _all_files() -> Array[String]:
	var out: Array[String] = []
	for root: String in ROOT_DIRS:
		_collect_gd(root, out)
	out.sort()
	return out


static func _line_count(text: String) -> int:
	var lines := text.split("\n")
	var n := lines.size()
	if n > 0 and lines[n - 1] == "":
		n -= 1
	return n


## Porción de código de una línea, sin el comentario de `#` fuera de comillas.
static func _strip_comment(line: String) -> String:
	var in_single := false
	var in_double := false
	var escaped := false
	for i in line.length():
		var ch := line[i]
		if escaped:
			escaped = false
			continue
		if ch == "\\" and (in_single or in_double):
			escaped = true
			continue
		if ch == "'" and not in_double:
			in_single = not in_single
		elif ch == "\"" and not in_single:
			in_double = not in_double
		elif ch == "#" and not in_single and not in_double:
			return line.substr(0, i)
	return line


static func _indent_of(line: String) -> int:
	var n := 0
	while n < line.length() and (line[n] == "\t" or line[n] == " "):
		n += 1
	return n


## Cambio de profundidad de corchetes de una línea (sin comentario ni cadenas).
static func _bracket_delta(line: String) -> int:
	var code := _strip_comment(line)
	var delta := 0
	var in_single := false
	var in_double := false
	var escaped := false
	for i in code.length():
		var ch := code[i]
		if escaped:
			escaped = false
			continue
		if ch == "\\" and (in_single or in_double):
			escaped = true
			continue
		if ch == "'" and not in_double:
			in_single = not in_single
		elif ch == "\"" and not in_single:
			in_double = not in_double
		elif in_single or in_double:
			continue
		elif ch == "(" or ch == "[" or ch == "{":
			delta += 1
		elif ch == ")" or ch == "]" or ch == "}":
			delta -= 1
	return delta


## Funciones con su línea de inicio y su longitud en líneas.
## [{name, line, length}] (line 1-based).
static func _functions(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lines := text.split("\n")
	var stack: Array[Dictionary] = []
	var depth := 0
	for i in lines.size():
		var raw: String = lines[i]
		var code := _strip_comment(raw)
		if code.strip_edges() == "":
			continue
		var indent := _indent_of(raw)
		var depth_before := depth
		depth += _bracket_delta(raw)
		if depth_before == 0:
			while not stack.is_empty() and indent <= int(stack[-1]["indent"]):
				var done: Dictionary = stack.pop_back()
				done["length"] = i - int(done["line"]) + 1
				out.append(done)
		var trimmed := code.strip_edges()
		if trimmed.begins_with("func ") or trimmed.begins_with("static func "):
			var name := trimmed.get_slice("func ", 1).get_slice("(", 0).strip_edges()
			stack.append({"name": name, "line": i + 1, "indent": indent, "length": 0})
	while not stack.is_empty():
		var done: Dictionary = stack.pop_back()
		var last := lines.size()
		while last > 0 and lines[last - 1].strip_edges() == "":
			last -= 1
		done["length"] = last - int(done["line"]) + 1
		out.append(done)
	return out


## Apariciones de tokens en el código (sin comentarios), línea a línea.
## Un token String se busca como subcadena sin distinguir mayúsculas. Un token
## Dictionary {"text": String, "word": bool, "case": bool} permite exigir
## palabra completa y mayúsculas exactas (nombres de clase).
## Devuelve {token: [linea, ...]}.
static func _token_hits(text: String, tokens: Array) -> Dictionary:
	var hits := {}
	var lines := text.split("\n")
	for i in lines.size():
		var raw := _strip_comment(lines[i])
		var lower := raw.to_lower()
		for entry: Variant in tokens:
			var tok := ""
			var word := false
			var exact := false
			if entry is Dictionary:
				tok = str(entry.get("text", ""))
				word = bool(entry.get("word", false))
				exact = bool(entry.get("case", false))
			else:
				tok = str(entry)
			if tok == "":
				continue
			var haystack := raw if exact else lower
			var needle := tok if exact else tok.to_lower()
			var found := _has_word(haystack, needle) if word else haystack.contains(needle)
			if found:
				if not hits.has(tok):
					hits[tok] = []
				hits[tok].append(i + 1)
	return hits


static func _is_word_char(ch: String) -> bool:
	return ch == "_" or (ch >= "0" and ch <= "9") \
			or (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z")


## ¿Aparece needle como palabra completa en haystack?
static func _has_word(haystack: String, needle: String) -> bool:
	var from := 0
	var at := haystack.find(needle, from)
	while at >= 0:
		var end := at + needle.length()
		var left_ok := at == 0 or not _is_word_char(haystack[at - 1])
		var right_ok := end >= haystack.length() or not _is_word_char(haystack[end])
		if left_ok and right_ok:
			return true
		from = at + 1
		at = haystack.find(needle, from)
	return false


static func _count(values: Dictionary) -> int:
	var n := 0
	for k in values:
		n += (values[k] as Array).size()
	return n


static func _first_line(values: Dictionary) -> int:
	var first := -1
	for k in values:
		for line: int in values[k]:
			if first < 0 or line < first:
				first = line
	return first


# --- Comprobación de excepciones --------------------------------------------

## Compara lo medido con la lista. Devuelve "" si todo coincide o un mensaje con
## archivo, línea y medida del primer desajuste.
static func _check(kind: String, expected: Dictionary, current: Dictionary,
		lines: Dictionary) -> String:
	for key: String in current:
		var measure := int(current[key])
		var line := int(lines.get(key, 1))
		if not expected.has(key):
			return "%s: caso nuevo en %s:%d (medida %d)" % [kind, key, line, measure]
		if measure > int(expected[key]):
			return "%s: %s:%d creció de %d a %d" % [kind, key, line, int(expected[key]), measure]
	for key: String in expected:
		if not current.has(key):
			return "%s: %s ya cumple y sigue en la lista (medida %d)" % [kind, key, int(expected[key])]
	return ""


# --- Medidas ----------------------------------------------------------------

static func _long_functions() -> Dictionary:
	var measures := {}
	var lines := {}
	for path in _all_files():
		var text := FileAccess.get_file_as_string(path)
		var seen := {}
		for f in _functions(text):
			var name: String = f["name"]
			seen[name] = int(seen.get(name, 0)) + 1
			if int(f["length"]) > MAX_FUNCTION_LINES:
				var key := "%s::%s#%d" % [path, name, seen[name]]
				measures[key] = int(f["length"])
				lines[key] = int(f["line"])
	return {"measures": measures, "lines": lines}


static func _long_files() -> Dictionary:
	var measures := {}
	var lines := {}
	for path in _all_files():
		if FILE_LINES_EXEMPT.has(path):
			continue
		var n := _line_count(FileAccess.get_file_as_string(path))
		if n > MAX_FILE_LINES:
			measures[path] = n
			lines[path] = 1
	return {"measures": measures, "lines": lines}


## Nombres de zona por carpeta de res://levels: {zona: [tokens]}. Cada carpeta
## aporta su nombre y el mismo con espacios; ZONE_ALIASES añade abreviaturas.
static func _zone_tokens() -> Dictionary:
	var zones := {}
	var dir := DirAccess.open("res://levels")
	if dir == null:
		return zones
	for sub in dir.get_directories():
		# shared es lo comun a todas las zonas, no una zona.
		if sub.begins_with(".") or sub == "shared":
			continue
		var tokens: Array = [sub, sub.replace("_", " ")]
		tokens.append_array(ZONE_ALIASES.get(sub, []))
		zones[sub] = tokens
	return zones


static func _zone_name_hits() -> Dictionary:
	var tokens: Array = []
	var zones := _zone_tokens()
	for zone in zones:
		tokens.append_array(zones[zone])
	var measures := {}
	var lines := {}
	for path in _all_files():
		if not path.begins_with("res://engine/"):
			continue
		var hits := _token_hits(FileAccess.get_file_as_string(path), tokens)
		var n := _count(hits)
		if n > 0:
			measures[path] = n
			lines[path] = _first_line(hits)
	return {"measures": measures, "lines": lines}


static func _engine_level_paths() -> Dictionary:
	var measures := {}
	var lines := {}
	for path in _all_files():
		if not path.begins_with("res://engine/"):
			continue
		var hits := _token_hits(FileAccess.get_file_as_string(path),
				["res://levels", "res://menus"])
		var n := _count(hits)
		if n > 0:
			measures[path] = n
			lines[path] = _first_line(hits)
	return {"measures": measures, "lines": lines}


## Nombres que el motor no puede usar: las clases de port/levels y sus jefes.
static func _level_name_tokens(roots: Array = ["res://levels"]) -> Array:
	var tokens: Array = []
	for name in _layer_class_names(roots):
		tokens.append({"text": name, "word": true, "case": true})
	for word: String in BOSS_WORDS:
		tokens.append({"text": word, "case": true})
	return tokens


static func _level_name_hits(files: Dictionary) -> Dictionary:
	var tokens := _level_name_tokens()
	var measures := {}
	var lines := {}
	for path: String in files:
		if not path.begins_with("res://engine/") or FILE_LINES_EXEMPT.has(path):
			continue
		var hits := _token_hits(str(files[path]).replace(EGGMAN_MONITOR, ""), tokens)
		var n := _count(hits)
		if n > 0:
			measures[path] = n
			lines[path] = _first_line(hits)
	return {"measures": measures, "lines": lines}


static func _layer_class_names(roots: Array = ["res://engine/presentation", "res://menus",
		"res://levels"]) -> Array:
	var names: Array = []
	for root: String in roots:
		var files: Array[String] = []
		_collect_gd(root, files)
		for path in files:
			for line in FileAccess.get_file_as_string(path).split("\n"):
				var code := _strip_comment(line).strip_edges()
				if code.begins_with("class_name "):
					names.append(code.get_slice("class_name ", 1).get_slice(" ", 0).strip_edges())
	return names


static func _simulation_layer_hits() -> Dictionary:
	var tokens: Array = ["res://presentation", "res://menus", "res://levels",
		"res://engine/presentation", "res://engine/menus"]
	for name in _layer_class_names():
		tokens.append({"text": name, "word": true, "case": true})
	var measures := {}
	var lines := {}
	for path in _all_files():
		if not path.begins_with("res://engine/simulation/"):
			continue
		var hits := _token_hits(FileAccess.get_file_as_string(path), tokens)
		var n := _count(hits)
		if n > 0:
			measures[path] = n
			lines[path] = _first_line(hits)
	return {"measures": measures, "lines": lines}


## "classic" o "touch" si el archivo es una vista de esa interfaz; "" si no.
static func _view_side(path: String) -> String:
	for side: String in ["classic", "touch"]:
		if path.contains("/%s/" % side):
			return side
	return ""


static func _is_screen(path: String) -> bool:
	return path.ends_with("_screen.gd") or path.get_file() == "pause_menu.gd"


## Tokens con los que el código puede nombrar un archivo: su ruta y su clase.
static func _file_tokens(path: String, text: String) -> Array:
	var tokens: Array = [{"text": path, "case": true}]
	for line in text.split("\n"):
		var code := _strip_comment(line).strip_edges()
		if code.begins_with("class_name "):
			var name := code.get_slice("class_name ", 1).get_slice(" ", 0).strip_edges()
			tokens.append({"text": name, "word": true, "case": true})
	return tokens


## Nombres prohibidos que usa cada vista. files: {ruta: código}.
## Devuelve {"measures": {clave: apariciones}, "lines": {clave: línea}}.
static func _separation_hits(files: Dictionary) -> Dictionary:
	var side_tokens := {"classic": [], "touch": []}
	var screen_tokens: Array = []
	for path: String in files:
		var side := _view_side(path)
		if side != "":
			side_tokens[side].append_array(_file_tokens(path, files[path]))
		elif _is_screen(path):
			screen_tokens.append_array(_file_tokens(path, files[path]))
	var measures := {}
	var lines := {}
	for path: String in files:
		var side := _view_side(path)
		if side == "":
			continue
		var other := "touch" if side == "classic" else "classic"
		var hits := _token_hits(files[path], side_tokens[other] + screen_tokens)
		for token: String in hits:
			var key := "%s::%s" % [path.get_file(), token]
			measures[key] = (hits[token] as Array).size()
			lines[key] = int(hits[token][0])
	return {"measures": measures, "lines": lines}


static func _is_common_menu_file(path: String) -> bool:
	return _view_side(path) == "" and not _is_screen(path) \
			and not VIEW_MOUNTERS.has(path.get_file()) \
			and MENU_DIRS.any(func(dir: String) -> bool: return path.begins_with(dir))


## Nombres de vistas que usa cada archivo común. Mismo formato que
## _separation_hits.
static func _common_view_hits(files: Dictionary) -> Dictionary:
	var tokens: Array = []
	for path: String in files:
		if _view_side(path) != "":
			tokens.append_array(_file_tokens(path, files[path]))
	var measures := {}
	var lines := {}
	for path: String in files:
		if not _is_common_menu_file(path):
			continue
		var hits := _token_hits(files[path], tokens)
		for token: String in hits:
			var key := "%s::%s" % [path.get_file(), token]
			measures[key] = (hits[token] as Array).size()
			lines[key] = int(hits[token][0])
	return {"measures": measures, "lines": lines}


static func _sources() -> Dictionary:
	var files := {}
	for path in _all_files():
		files[path] = FileAccess.get_file_as_string(path)
	return files


# --- Rutas de datos de zona --------------------------------------------------

## Carpetas de res://assets con datos de un nivel o zona.
const ZONE_ASSET_DIRS := ["final_fall", "hidden_palace", "doomsday", "death_egg_fall",
	"angel_island_destruction", "special_stages"]
## El único archivo del motor que puede nombrar una: la ruta del arte común.
const SHARED_ART_FILE := "res://engine/presentation/player/player_animation_data.gd"


static func _zone_asset_paths(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with(".") and not EXCLUDED_DIRS.has(sub) and sub != "replay":
			_zone_asset_paths(dir_path.path_join(sub), out)
	for file in dir.get_files():
		var path := dir_path.path_join(file)
		if path == SHARED_ART_FILE or not (file.ends_with(".gd") or file.ends_with(".json")):
			continue
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var code := _strip_comment(lines[i]) if file.ends_with(".gd") else lines[i]
			for zone: String in ZONE_ASSET_DIRS:
				if code.contains("assets/" + zone):
					out.append("%s:%d" % [path, i + 1])


# --- Pruebas ----------------------------------------------------------------

func test_motor_sin_rutas_de_datos_de_zona() -> Variant:
	var hits: Array[String] = []
	_zone_asset_paths("res://engine", hits)
	if not hits.is_empty():
		return "rutas de datos de zona en el motor: %s" % ", ".join(hits)
	return true


func test_funciones_y_archivos_no_crecen() -> Variant:
	var funcs := _long_functions()
	var err := _check("función larga", LONG_FUNCTIONS, funcs["measures"], funcs["lines"])
	if err != "":
		return err
	var files := _long_files()
	err = _check("archivo largo", LONG_FILES, files["measures"], files["lines"])
	if err != "":
		return err
	return true


func test_motor_no_nombra_zonas_ni_rutas_de_niveles() -> Variant:
	var zones := _zone_name_hits()
	var err := _check("nombre de zona", ZONE_NAME_HITS, zones["measures"], zones["lines"])
	if err != "":
		return err
	var paths := _engine_level_paths()
	err = _check("ruta de nivel", ENGINE_LEVEL_PATHS, paths["measures"], paths["lines"])
	if err != "":
		return err
	return true


func test_motor_no_nombra_clases_ni_jefes_de_niveles() -> Variant:
	var hits := _level_name_hits(_sources())
	var err := _check("clase o jefe de nivel en el motor", ENGINE_LEVEL_NAMES,
			hits["measures"], hits["lines"])
	if err != "":
		return err
	return true


## La regla 6 con un árbol inventado: detecta una clase de nivel y un jefe en
## una cadena; no el monitor "eggman", los comentarios ni las constantes.
func test_regla_de_nombres_de_nivel() -> Variant:
	var files := {
		"res://engine/a.gd": "var b: FinalFallRules\nvar s := \"fang_boss_start\"",
		"res://engine/b.gd": "var m := \"eggman\"  # FinalFallRules\nvar c := C.FANG_HITS",
		"res://levels/c.gd": "var b: FinalFallRules",
	}
	var measures: Dictionary = _level_name_hits(files)["measures"]
	var expected := {"res://engine/a.gd": 2}
	if measures != expected:
		return "se esperaba %s y se midió %s" % [str(expected), str(measures)]
	return true


func test_simulacion_no_usa_capas_de_dibujo() -> Variant:
	var hits := _simulation_layer_hits()
	var err := _check("capa de dibujo", SIMULATION_LAYER_HITS, hits["measures"], hits["lines"])
	if err != "":
		return err
	return true


func test_vistas_clasica_y_tactil_no_se_nombran() -> Variant:
	var hits := _separation_hits(_sources())
	var err := _check("vista que nombra lo que no debe", VIEW_SEPARATION_HITS,
			hits["measures"], hits["lines"])
	if err != "":
		return err
	return true


func test_comunes_de_menus_no_nombran_vistas() -> Variant:
	var hits := _common_view_hits(_sources())
	var err := _check("común que nombra una vista", COMMON_VIEW_HITS,
			hits["measures"], hits["lines"])
	if err != "":
		return err
	return true


## La regla 5 con un árbol inventado: detecta clase y ruta de una vista en un
## común; no las pantallas, quien monta las vistas ni lo ajeno a los menús.
func test_regla_de_comunes() -> Variant:
	var files := {
		"res://menus/x/classic/a.gd": "class_name ViewA",
		"res://menus/x/touch/b.gd": "class_name ViewB",
		"res://menus/x/rows.gd": "var a: ViewA\n# ViewB en un comentario",
		"res://engine/presentation/ui/c.gd": "const B := preload(\"res://menus/x/touch/b.gd\")",
		"res://menus/x/demo_screen.gd": "var a: ViewA",
		"res://engine/presentation/ui/menu_views.gd": "var b: ViewB",
		"res://engine/presentation/level/d.gd": "var a: ViewA",
	}
	var measures: Dictionary = _common_view_hits(files)["measures"]
	var expected := {
		"rows.gd::ViewA": 1,
		"c.gd::res://menus/x/touch/b.gd": 1,
	}
	if measures != expected:
		return "se esperaba %s y se midió %s" % [str(expected), str(measures)]
	return true


## La regla de las vistas con un árbol inventado: detecta clase de la otra
## interfaz, ruta de la otra y pantalla; no lo común ni los comentarios.
func test_regla_de_vistas() -> Variant:
	var files := {
		"res://ui/classic/a.gd": "class_name ViewA\nvar b := ViewB.new()\nvar t := UiText.new()",
		"res://ui/touch/b.gd": "class_name ViewB\n# ViewA en un comentario",
		"res://ui/touch/c.gd": "const A := preload(\"res://ui/classic/a.gd\")\nvar s: DemoScreen",
		"res://menus/demo_screen.gd": "class_name DemoScreen\nvar a: ViewA\nvar b: ViewB",
		"res://ui/ui_text.gd": "class_name UiText",
	}
	var measures: Dictionary = _separation_hits(files)["measures"]
	var expected := {
		"a.gd::ViewB": 1,
		"c.gd::res://ui/classic/a.gd": 1,
		"c.gd::DemoScreen": 1,
	}
	if measures != expected:
		return "se esperaba %s y se midió %s" % [str(expected), str(measures)]
	return true


## La búsqueda de tokens distingue clase (mayúsculas y palabra completa), ruta y
## zona, e ignora comentarios y cadenas parecidas.
func test_busqueda_de_tokens() -> Variant:
	var text := "\n".join([
		"var mode := ScreenMode.new()",
		"const SCENE := \"res://levels/final_fall/act_1/final_fall_1.tscn\"",
		"# ScreenMode y res://levels/final_fall en un comentario no cuentan",
		"var parecida := \"ScreenModeExtra\"",
		"var minuscula := \"screenmode\"",
	])
	var classes := _token_hits(text, [{"text": "ScreenMode", "word": true, "case": true}])
	if _count(classes) != 1 or _first_line(classes) != 1:
		return "la clase debe detectarse solo en la línea 1: %s" % str(classes)
	var zones := _token_hits(text, _zone_tokens().get("final_fall", []))
	if _count(zones) != 1 or _first_line(zones) != 2:
		return "la zona debe detectarse solo en la línea 2: %s" % str(zones)
	var paths := _token_hits(text, ["res://levels"])
	if _count(paths) != 1 or _first_line(paths) != 2:
		return "la ruta debe detectarse solo en la línea 2: %s" % str(paths)
	return true


# --- Informe para llenar las listas de excepciones ---------------------------
# No empieza con test_: el runner no lo ejecuta. Se llama a mano desde un
# guion de .scratch para volver a medir tras un cambio.

func report() -> void:
	var funcs := _long_functions()
	for key: String in funcs["measures"]:
		print("FUNCION %d %s linea %d" % [int(funcs["measures"][key]), key, int(funcs["lines"][key])])
	var files := _long_files()
	for key: String in files["measures"]:
		print("ARCHIVO %d %s" % [int(files["measures"][key]), key])
	var zones := _zone_name_hits()
	for key: String in zones["measures"]:
		print("ZONA %d %s linea %d" % [int(zones["measures"][key]), key, int(zones["lines"][key])])
	var paths := _engine_level_paths()
	for key: String in paths["measures"]:
		print("RUTA %d %s linea %d" % [int(paths["measures"][key]), key, int(paths["lines"][key])])
	var layers := _simulation_layer_hits()
	for key: String in layers["measures"]:
		print("CAPA %d %s linea %d" % [int(layers["measures"][key]), key, int(layers["lines"][key])])
	var sources := _sources()
	var level_names := _level_name_hits(sources)
	for key: String in level_names["measures"]:
		print("NIVEL %d %s linea %d" % [int(level_names["measures"][key]), key, int(level_names["lines"][key])])
	var views := _separation_hits(sources)
	for key: String in views["measures"]:
		print("VISTA %d %s linea %d" % [int(views["measures"][key]), key, int(views["lines"][key])])
	var common := _common_view_hits(sources)
	for key: String in common["measures"]:
		print("COMUN %d %s linea %d" % [int(common["measures"][key]), key, int(common["lines"][key])])
