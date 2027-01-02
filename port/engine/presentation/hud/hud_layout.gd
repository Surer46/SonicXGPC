class_name HudLayout
extends RefCounted
## Disposiciones del HUD como datos (A29): lee hud_layouts.json y, para las
## piezas que lo piden, las posiciones y los dígitos de gui.json (B8).
##
## Cada pieza tiene "ancla" y, o bien "x"/"y", o bien "gui" (nombre del objeto
## en la capa GUI del original). Anclas (x, y son el desplazamiento):
##   arriba_izquierda  (x, y)
##   arriba_derecha    (ancho + x, y)
##   abajo_izquierda   (x, alto + y)
##   derecha_centro    (ancho + x, alto / 2 + y)
## Qué punto de la pieza es (x, y):
##   rotulos, icono    el hotspot del gráfico
##   score, anillos, vidas   borde derecho y arriba del número
##   tiempo            borde izquierdo y arriba; acaba en la columna de SCORE
##   pausa, barra      esquina superior izquierda
## Un Counter de gui.json da su esquina inferior derecha.
##
## Solo dibujo: estos números no son física.

const PATH := "res://engine/presentation/hud/hud_layouts.json"
const SUPPORTED_SCHEMA := 1
const PC := "pc"
const MOBILE := "movil"
const NAMES := [PC, MOBILE]
const ARGUMENT := "--hud"
## Clave en la configuración de usuario de ScreenMode (ScreenMode.config_path).
const CONFIG_SECTION := "video"
const CONFIG_KEY := "hud"
## Grupos editables del HUD (A78 / A87): puntos/tiempo/anillos juntos, vidas
## y barra de efectos. La pausa táctil pertenece a TouchLayout, no a MOVE HUD.
const HUD_GROUPS := ["stats", "lives", "effects"]
const _DIGIT_SIZE := Vector2i(9, 13)
## Medidas aproximadas del icono de vidas respecto a su hotspot para validar
## desplazamientos al cargar sin instanciar la escena del nivel.
const _ICON_LOCAL_RECT := Rect2i(-14, -22, 48, 22)

static var _cached_default: HudLayout = null

var data := {}
## Objeto de la capa GUI (por nombre) del frame "gui_frame".
var _gui := {}


## Preferencia fijada por el usuario (--hud o video/hud en la configuración),
## o "" si no fijó ninguna.
static func explicit_choice(args: PackedStringArray) -> String:
	var i := args.find(ARGUMENT)
	if i >= 0:
		var value := args[i + 1] if i + 1 < args.size() else ""
		if NAMES.has(value):
			return value
		push_warning("HudLayout: %s necesita pc o movil, no \"%s\"" % [ARGUMENT, value])
	var cfg := ConfigFile.new()
	if cfg.load(ScreenMode.config_path) == OK:
		var saved := str(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, ""))
		if NAMES.has(saved):
			return saved
	return ""


## Disposición vigente: argumento "--hud pc|movil", clave video/hud de la
## configuración de usuario y, si no hay, "movil" si la plataforma es móvil o
## los controles táctiles están a la vista; si no, "pc".
static func choose(args: PackedStringArray, mobile: bool, touch_controls_visible := false) -> String:
	var fixed := explicit_choice(args)
	if fixed != "":
		return fixed
	return MOBILE if (mobile or touch_controls_visible) else PC


## null (con push_error) si falta un archivo o el schema no es el esperado.
static func load_default() -> HudLayout:
	var out := HudLayout.new()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("schema_version", 0)) != SUPPORTED_SCHEMA:
		push_error("HudLayout: archivo inválido: %s" % PATH)
		return null
	out.data = parsed
	# "gui" es relativo a la carpeta del arte común.
	var gui: Variant = JSON.parse_string(FileAccess.get_file_as_string(
			PlayerAnimationData.SHARED_DIR.path_join(str(parsed["gui"]))))
	if typeof(gui) != TYPE_DICTIONARY or not gui.get("frames", {}).has(parsed["gui_frame"]):
		push_error("HudLayout: gui.json inválido: %s" % parsed["gui"])
		return null
	for instance: Dictionary in gui["frames"][parsed["gui_frame"]]["instances"]:
		out._gui[str(instance["object"])] = instance
	return out


func theme_spec(theme: StringName) -> Dictionary:
	var themes: Dictionary = data.get("temas", {})
	var key := String(theme)
	if themes.has(key):
		return themes[key]
	return themes.get("demo", {})


func piece(layout: String, piece_name: String, theme: StringName = &"demo") -> Dictionary:
	var overrides: Variant = theme_spec(theme).get("disposiciones", {}).get(layout, {})
	if typeof(overrides) == TYPE_DICTIONARY and (overrides as Dictionary).has(piece_name):
		return (overrides as Dictionary)[piece_name]
	return data["disposiciones"][layout].get(piece_name, {})


func style(style_name: String) -> Dictionary:
	return data["estilos"][style_name]


## Cambio de paleta del emblema de vidas para un personaje: color de origen
## (hex "rrggbb") -> color nuevo. Vacío si el personaje usa el de la imagen. Una
## entrada de texto en "personajes" es el nombre de otro personaje.
func emblem_swap(character_name: String) -> Dictionary:
	var emblem: Dictionary = data["emblema"]
	var colors: Variant = emblem["personajes"].get(character_name)
	if typeof(colors) == TYPE_STRING:
		colors = emblem["personajes"].get(colors)
	var out := {}
	if typeof(colors) != TYPE_ARRAY:
		return out
	for i in mini(emblem["origen"].size(), colors.size()):
		if str(colors[i]) != str(emblem["origen"][i]):
			out[str(emblem["origen"][i])] = Color.html(colors[i])
	return out


## Imágenes 0..9 del contador de la capa GUI.
func digits(object_name: String) -> Array:
	return _gui.get(object_name, {}).get("digits", [])


## Punto de la pieza en píxeles de la vista. digit_size solo cuenta para las
## piezas que vienen de un Counter.
func position_of(layout: String, piece_name: String, view: Vector2i,
		digit_size := Vector2i.ZERO, theme: StringName = &"demo") -> Vector2i:
	var p := piece(layout, piece_name, theme)
	var anchor := str(p.get("ancla", "arriba_izquierda"))
	var pos := Vector2i(int(p.get("x", 0)), int(p.get("y", 0)))
	if p.has("gui"):
		var instance: Dictionary = _gui[p["gui"]]
		pos = Vector2i(int(instance["x"]), int(instance["y"]))
		if instance["type"] == "Counter":
			pos.y -= digit_size.y
		if anchor == "abajo_izquierda":
			pos.y -= int(data["gui_view_height"])
	match anchor:
		"arriba_derecha":
			pos.x += view.x
		"abajo_izquierda":
			pos.y += view.y
		"derecha_centro":
			pos += Vector2i(view.x, view.y / 2)
	return pos


## Instancia compartida de fábrica para consultas de geometría (UserSettings).
static func shared_default() -> HudLayout:
	if _cached_default == null:
		_cached_default = load_default()
	return _cached_default


## Rectángulo base de un grupo editable del HUD (sin desplazamiento del usuario).
## Los efectos dependen de su estilo y su lado (-1: los de los ajustes activos).
## Con NO HUD devuelve el de la barra, que solo sirve para acotar lo guardado.
func group_base_rect(layout: String, group_id: String, view: Vector2i,
		effect_style := -1, effect_side := -1) -> Rect2i:
	if not NAMES.has(layout):
		return Rect2i()
	match group_id:
		"stats":
			var rect := Rect2i()
			for row in ["score", "tiempo", "anillos"]:
				var spec := piece(layout, "placa_%s" % row)
				var at := position_of(layout, "placa_%s" % row, view)
				var r := Rect2i(at, Vector2i(int(spec.get("ancho", 0)), int(spec.get("alto", 0))))
				rect = r if rect.size == Vector2i.ZERO else rect.merge(r)
			return rect
		"lives":
			var icon_pos := position_of(layout, "icono", view)
			var rect := Rect2i(icon_pos + _ICON_LOCAL_RECT.position, _ICON_LOCAL_RECT.size)
			var lives_pos := position_of(layout, "vidas", view, _DIGIT_SIZE)
			var lives_rect := Rect2i(lives_pos.x - _DIGIT_SIZE.x * 2, lives_pos.y, _DIGIT_SIZE.x * 2, _DIGIT_SIZE.y)
			rect = rect.merge(lives_rect)
			return rect
		"effects":
			var style_id := effect_style if effect_style >= 0 \
					else int(UserSettings.active().effect_hud_style)
			if style_id == UserSettings.EffectHudStyle.COMPACT:
				return _compact_base_rect(layout, view, effect_side)
			var spec := piece(layout, "barra")
			var at := position_of(layout, "barra", view)
			var count := (data.get("efectos", {}).get("iconos", []) as Array).size()
			var width := int(spec.get("ancho", 24))
			var step := int(spec.get("paso", 18))
			var margin := int(spec.get("margen", 13))
			return Rect2i(at, Vector2i(width, 2 * margin + count * step))
		_:
			return Rect2i()


## Fila compacta en su sitio de fábrica, con la pausa que dibuje la disposición.
func _compact_base_rect(layout: String, view: Vector2i, effect_side: int) -> Rect2i:
	var side := (effect_side if effect_side >= 0 else int(UserSettings.active().effect_hud_side)) \
			as UserSettings.EffectHudSide
	var pause := Rect2i()
	var spec := piece(layout, "pausa")
	if bool(spec.get("visible", true)):
		pause = Rect2i(position_of(layout, "pausa", view),
				Vector2i(int(spec["ancho"]), int(spec["alto"])))
	var home := EffectHud.compact_home(self, side, Rect2i(Vector2i.ZERO, view),
			position_of(layout, "placa_anillos", view), position_of(layout, "placa_score", view).y,
			pause)
	var bounds := EffectHud.compact_bounds(self)
	return Rect2i(home + bounds.position, bounds.size)
