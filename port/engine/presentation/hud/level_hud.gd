class_name LevelHud
extends CanvasLayer
## HUD del juego con los gráficos del original (A26): SCORE, TIME, RINGS y vidas,
## con el rediseño de A29.
##
## SOLO DIBUJO: lee score, rings, lives y act_time del jugador `target` y el
## tamaño de la vista de la cámara del nivel; nunca escribe en ellos. Con o sin
## HUD, la física, el orden de los ticks y los replays son idénticos.
## setup(level, player) arma los sprites; tick() se llama después de cada tick
## del nivel (level.ticked). `target` se puede cambiar en cualquier momento
## (regla 6e): cada HUD sigue a un solo jugador.
##
## Es un CanvasLayer: sus coordenadas son píxeles de la vista, enteros, y no se
## mueve con la cámara. Dónde va cada pieza lo dice la disposición ("pc" o
## "movil", hud_layouts.json; ver hud_layout.gd), con set_layout() para
## cambiarla.
##
## Tiempo (decisión de Zuy, 2026-12-07): M'SS"CC. Con t = act_time en ticks de
## 60 Hz:
##   M  = t / 3600
##   SS = (t / 60) mod 60
##   CC = floor((t mod 60) * 100 / 60)      (división entera)
## M y SS son los de F9 #1861. El original no mostraba CC.
##
## Los valores de dibujo están aquí y en hud_layouts.json (no son física: no van
## en physics_constants.gd). Gráficos y eventos: docs/DECISIONES.md, A26 y A29.

const IMAGES_DIR := PlayerAnimationData.IMAGES_DIR

## object_handle de GUI_ScoreTimeRings y GUI_Icon.
const PANEL_OBJECT := 474
const ICON_OBJECT := 388
## Tamaño de los glifos de los contadores finalmask*; las imágenes vienen de la
## lista "digits" de gui.json.
const DIGIT_WIDTH := 9
const DIGIT_HEIGHT := 13
## timerdivider (1029): el signo " (8 × 6, hotspot 4,3).
const DIVIDER_IMAGE := 55
const DIVIDER_HOTSPOT := Vector2i(4, 3)
const QUOTE_WIDTH := 8
## Piezas con número.
const NUMBER_PIECES := ["score", "tiempo", "anillos", "vidas"]
## Filas de arriba a la izquierda, cada una con su placa.
const ROW_PIECES := ["score", "tiempo", "anillos"]

## F9 G14 #205 / #206: animación del rótulo con anillos y sin anillos (la 1
## alterna RINGS en amarillo y en rojo, velocidad 12 en animations.json).
const PANEL_ANIM_NORMAL := 0
const PANEL_ANIM_NO_RINGS := 1
## Personajes, por el valor de `character`. 3 es «Sonic y Tails»: Sonic es el
## principal (Zuy, 2026-12-07).
const CHARACTER_NAMES := ["sonic", "tails", "knuckles", "sonic_tails"]
## GUI_Icon: animación 0 = Sonic, 1 = Tails, 2 = Knuckles.
const CHARACTER_ICON_ANIMS := [0, 1, 2, 0]
## Estilo de las púas del rótulo y del icono de vidas (A80). PLUS, de fábrica:
## púas con los colores del personaje (layouts.emblem_swap). CLASSIC: las azules
## de la imagen original, con cualquier personaje. Las letras, las barras y la
## cara no cambian con el estilo.
enum Style { PLUS, CLASSIC }

## Tope del dibujo: 9'59"98. El original mata al jugador a los 9:59 (#1864).
const MAX_DISPLAY_TICKS := 9 * 3600 + 59 * 60 + 59
const TICKS_PER_SECOND := 60
const TICKS_PER_MINUTE := 3600
## Por encima del decorado y los objetos.
const HUD_LAYER := 10
## Opacidad de los iconos de efecto apagados (A74).
const EFFECT_OFF_ALPHA := EffectHud.EFFECT_OFF_ALPHA

## Sobrescritura opcional de argumentos de línea de órdenes para pruebas
## (PackedStringArray o null para usar OS.get_cmdline_user_args()).
static var cmdline_args_override: Variant = null

## Jugador cuyo estado se muestra (Player, FlightPlayer o cualquier nodo con
## score, act_time, rings y lives).
var target: Node = null
## Personaje del icono (índice en CHARACTER_NAMES); setup() lo toma del target.
var character := 0
## Estilo de las púas. Cambiarlo con el HUD en pantalla lo redibuja al momento,
## en los dos sentidos. No tira la caché: las texturas de PLUS siguen valiendo.
var style := Style.PLUS:
	set(p_style):
		if not Style.values().has(p_style):
			push_warning("LevelHud: estilo de púas desconocido: %s" % p_style)
			return
		if p_style == style:
			return
		style = p_style
		if is_instance_valid(target) and _level != null and not _digits.is_empty():
			_refresh()
## Tema visual del HUD en niveles (A631): clave en hud_layouts.json ("demo", "classic", …).
var theme: StringName = &"demo":
	set(p_theme):
		if p_theme == theme:
			return
		theme = p_theme
		time_text = ""
		if is_instance_valid(target) and _level != null and not _digits.is_empty():
			_refresh()
## Disposición en uso ("pc" o "movil").
var layout_name := HudLayout.PC
var layouts: HudLayout = null

## Textos que se están mostrando.
var score_text := ""
var time_text := ""
var rings_text := ""
var lives_text := ""

## Placa de fondo de cada fila (marcador): "score", "tiempo", "anillos".
var plates := {}
var panel: Sprite2D = null
var icon: Sprite2D = null
## Botón de pausa (marcador). Solo dibujo: todavía no recibe toques.
var pause_button: HudPlate = null
## Cartel de fin de acto (A150); debajo de las piezas del HUD.
var results: ActResultsView = null
## Contador numérico de ahogo (A491); centrado en X, Y = 84.
var air_countdown_view: AirCountdownView = null
## Un nodo por campo, con un Sprite2D por glifo.
var score_node: Node2D = null
var time_node: Node2D = null
var rings_node: Node2D = null
var lives_node: Node2D = null

## Grupo de efectos (A566) y, de su barra CLASSIC, el fondo y los iconos por "id".
var effects: EffectHud = null
var effect_bar: HudPlate:
	get:
		return effects.bar if effects != null else null
var effect_icons: Dictionary:
	get:
		return effects.icons if effects != null else {}
## Desplazamientos temporales por grupo ("stats", "lives", "effects") para el
## editor de HUD (A78). Si está vacío se leen de UserSettings.active().
var override_offsets: Dictionary = {}
## Oculta el marcador de pausa del HUD cuando los controles táctiles mandan
## (A87), p. ej. en el editor de posiciones.
var suppress_hud_pause := false

var _level: Node = null
## Controles táctiles de la misma escena: su pausa es la que manda en móvil.
var _touch: TouchControls = null
var _panel_data: PlayerAnimationData = null
var _icon_data: PlayerAnimationData = null
## Pieza -> Array[Texture2D] con sus dígitos 0..9.
var _digits := {}
var _quote: Texture2D = null
## Glifo ' del arte nuevo de B9 (glifos.apostrofo).
var _apostrophe: Texture2D = null
## (personaje, imagen base) -> textura con las púas ya recoloreadas. Cada una se
## calcula una sola vez y se guarda aunque el estilo pase a CLASSIC.
var _recolored := {}
## Ticks que lleva el rótulo sin anillos (-1 = con anillos).
var _blink_ticks := -1
var _icon_override_dir: PlayerAnimationData.Direction = null
var _icon_override_material: Material = null
## Montaje repartido del HUD (A514).
enum SetupPhase { IDLE, INIT, RESULTS, AIR, CHROME, LAYOUT, FAILED }
var _setup_phase: int = SetupPhase.IDLE


## "M'SS\"CC" para ticks de 60 Hz.
static func format_time(ticks: int) -> String:
	var t := clampi(ticks, 0, MAX_DISPLAY_TICKS)
	var minutes := t / TICKS_PER_MINUTE
	var seconds := (t / TICKS_PER_SECOND) % TICKS_PER_SECOND
	var centis := (t % TICKS_PER_SECOND) * 100 / TICKS_PER_SECOND
	return "%d'%02d\"%02d" % [minutes, seconds, centis]


## "M\"SS" del juego original para ticks de 60 Hz (sin centésimas ni apóstrofo).
static func format_time_original(ticks: int) -> String:
	var t := clampi(ticks, 0, MAX_DISPLAY_TICKS)
	var minutes := t / TICKS_PER_MINUTE
	var seconds := (t / TICKS_PER_SECOND) % TICKS_PER_SECOND
	return "%d\"%02d" % [minutes, seconds]


## Arma el HUD y lo dibuja por primera vez. false si faltan gráficos o nivel.
## La disposición es la de HudLayout.choose() para este equipo.
## Acepta Level/Player o cualquier par que cumpla la interfaz mínima (tamaño de
## vista vía hud_view_size() o camera.screen_size(); score, act_time, rings,
## y lives).
func setup(p_level: Node, p_player: Node) -> bool:
	if not begin_setup(p_level, p_player):
		return false
	return finish_setup()


## Prepara el montaje repartido del HUD en fotogramas (A514).
func begin_setup(p_level: Node, p_player: Node) -> bool:
	if _level_view_size(p_level) == Vector2i.ZERO:
		_setup_phase = SetupPhase.FAILED
		return false
	_level = p_level
	target = p_player
	if "character_id" in p_player:
		character = p_player.character_id
	layer = HUD_LAYER
	_setup_phase = SetupPhase.INIT
	return true


## Avanza una etapa del montaje del HUD. Devuelve true cuando terminó (bien o
## con error); comprobar setup_ok() para saber si tuvo éxito.
func step_setup() -> bool:
	match _setup_phase:
		SetupPhase.INIT:
			_panel_data = PlayerAnimationData.for_object(PANEL_OBJECT)
			_icon_data = PlayerAnimationData.for_object(ICON_OBJECT)
			layouts = HudLayout.load_default()
			if _panel_data == null or _icon_data == null or layouts == null:
				_setup_phase = SetupPhase.FAILED
				return true
			_quote = _load_image(DIVIDER_IMAGE)
			if _quote == null:
				_setup_phase = SetupPhase.FAILED
				return true
			_apostrophe = _load_texture(str(layouts.data["glifos"]["apostrofo"]))
			if _apostrophe == null:
				_setup_phase = SetupPhase.FAILED
				return true
			_setup_phase = SetupPhase.RESULTS if panel == null else SetupPhase.LAYOUT
		SetupPhase.RESULTS:
			# El primer hijo: el HUD queda por encima.
			results = ActResultsView.new()
			results.name = "ActResults"
			add_child(results)
			if not results.setup():
				_setup_phase = SetupPhase.FAILED
				return true
			_sync_results_digits()
			_setup_phase = SetupPhase.AIR
		SetupPhase.AIR:
			air_countdown_view = AirCountdownView.new()
			add_child(air_countdown_view)
			if not air_countdown_view.setup():
				_setup_phase = SetupPhase.FAILED
				return true
			_setup_phase = SetupPhase.CHROME
		SetupPhase.CHROME:
			# Las placas, primero: quedan debajo del rótulo y de los números.
			for row: String in ROW_PIECES:
				plates[row] = _new_plate("Plate_%s" % row, "placa")
			panel = _new_sprite(self, "Panel")
			icon = _new_sprite(self, "Icon")
			score_node = _new_field("Score")
			time_node = _new_field("Time")
			# Prepara los 7 glifos de M'SS"CC para que cambiar de tema en vivo no cree nodos.
			for i in 7:
				var glyph := _new_sprite(time_node, "Glyph%d" % i)
				glyph.visible = false
			rings_node = _new_field("Rings")
			lives_node = _new_field("Lives")
			pause_button = _new_plate("Pause", "pausa")
			effects = EffectHud.new()
			effects.name = "Effects"
			add_child(effects)
			if not effects.setup(layouts):
				_setup_phase = SetupPhase.FAILED
				return true
			_setup_phase = SetupPhase.LAYOUT
		SetupPhase.LAYOUT:
			_blink_ticks = -1
			style = Style.CLASSIC if UserSettings.is_classic_hud() else Style.PLUS
			theme = UserSettings.hud_theme_name(UserSettings.active().hud_levels)
			UserSettings.subscribe(self, _apply_settings_from_user)
			_prepare_recolors()
			var ok := set_layout(HudLayout.choose(
					_cmdline_args(), TouchAvailability.is_mobile(), TouchAvailability.should_show_controls()))
			_setup_phase = SetupPhase.IDLE if ok else SetupPhase.FAILED
	return _setup_phase == SetupPhase.IDLE or _setup_phase == SetupPhase.FAILED


func setup_ok() -> bool:
	return _setup_phase == SetupPhase.IDLE


func finish_setup() -> bool:
	while not step_setup():
		pass
	return setup_ok()


static func _cmdline_args() -> PackedStringArray:
	if cmdline_args_override is PackedStringArray:
		return cmdline_args_override as PackedStringArray
	return OS.get_cmdline_user_args()


## Sincroniza la disposición con la visibilidad de los controles táctiles (A86).
## Si el usuario fijó --hud o video/hud, esa preferencia manda siempre.
func sync_touch_layout() -> void:
	if layouts == null or _level == null:
		return
	var desired := HudLayout.choose(
			_cmdline_args(), TouchAvailability.is_mobile(), TouchAvailability.should_show_controls())
	if desired != layout_name:
		set_layout(desired)
	elif is_instance_valid(target):
		_refresh()


func _apply_settings_from_user() -> void:
	var target_style := Style.CLASSIC if UserSettings.is_classic_hud() else Style.PLUS
	var target_theme := UserSettings.hud_theme_name(UserSettings.active().hud_levels)
	var changed := style != target_style or theme != target_theme
	style = target_style
	theme = target_theme
	if not changed and is_instance_valid(target) and _level != null:
		_refresh()


func set_override_offsets(offsets: Dictionary) -> void:
	override_offsets = offsets.duplicate()
	if is_instance_valid(target) and _level != null:
		_refresh()


## Sustituye la imagen del icono de vidas por otra textura con su hotspot y un
## material opcional, sin alterar su posición ni el estilo PLUS/CLASSIC. Pasar
## null restaura el icono normal del personaje.
func set_icon_override(texture: Texture2D, hotspot := Vector2i.ZERO, p_material: Material = null) -> void:
	if texture != null:
		var dir := PlayerAnimationData.Direction.new()
		dir.textures.append(texture)
		dir.hotspots.append(hotspot)
		_icon_override_dir = dir
		_icon_override_material = p_material
		if layouts != null:
			# También en CLASSIC, como lo de la carga (_prepare_recolors).
			_swapped_texture(texture, _character_name())
	else:
		_icon_override_dir = null
		_icon_override_material = null
	if icon != null:
		icon.material = _icon_override_material
	if is_instance_valid(target) and _level != null:
		_refresh()


## Cambia el material del icono de vidas (p. ej. paleta Hyper) sin volver a
## pasar la textura. null quita el material.
func set_icon_material(p_material: Material) -> void:
	_icon_override_material = p_material
	if icon != null:
		icon.material = _icon_override_material


func group_rect(group_id: String) -> Rect2i:
	match group_id:
		"stats":
			var rect := Rect2i()
			for row: String in ROW_PIECES:
				if plates.has(row):
					var plate := plates[row] as HudPlate
					if plate.visible:
						rect = plate.rect if rect.size == Vector2i.ZERO else rect.merge(plate.rect)
			if panel != null and panel.texture != null:
				var pr := Rect2i(Vector2i(panel.position), Vector2i(panel.texture.get_size()))
				rect = pr if rect.size == Vector2i.ZERO else rect.merge(pr)
			if not _theme_has_plates():
				for field: Node2D in [score_node, time_node, rings_node]:
					rect = _merge_field_rect(rect, field)
			return rect
		"lives":
			var rect := Rect2i()
			if icon != null and icon.texture != null:
				rect = Rect2i(Vector2i(icon.position), Vector2i(icon.texture.get_size()))
			return _merge_field_rect(rect, lives_node)
		"effects":
			return effects.rect if effects != null else Rect2i()
		_:
			return Rect2i()


static func _merge_field_rect(rect: Rect2i, field: Node2D) -> Rect2i:
	if field == null or not field.visible:
		return rect
	for child in field.get_children():
		var sp := child as Sprite2D
		if sp != null and sp.visible and sp.texture != null:
			var gr := Rect2i(Vector2i(field.position + sp.position), Vector2i(sp.texture.get_size()))
			rect = gr if rect.size == Vector2i.ZERO else rect.merge(gr)
	return rect


## Cambia de disposición y redibuja. false si no existe o faltan sus dígitos.
func set_layout(p_name: String) -> bool:
	if layouts == null or not HudLayout.NAMES.has(p_name):
		return false
	var digits := {}
	for piece: String in NUMBER_PIECES:
		var textures: Array[Texture2D] = []
		for id: Variant in layouts.digits(str(layouts.piece(p_name, piece).get("digitos", ""))):
			var tex := _load_image(int(id))
			if tex == null:
				return false
			textures.append(tex)
		if textures.size() != 10:
			push_error("LevelHud: %s/%s sin diez dígitos" % [p_name, piece])
			return false
		digits[piece] = textures
	layout_name = p_name
	_digits = digits
	_sync_results_digits()
	# Obliga a reescribir los números en su sitio nuevo.
	score_text = ""
	time_text = ""
	rings_text = ""
	lives_text = ""
	_refresh()
	return true


## El cartel de fin de acto usa las mismas cifras que el marcador SCORE.
func _sync_results_digits() -> void:
	if results == null or not _digits.has("score"):
		return
	var textures: Array[Texture2D] = []
	textures.assign(_digits["score"])
	results.set_digits(textures)


## Un paso de dibujo, después de cada tick del nivel.
func tick() -> void:
	if _level == null or not is_instance_valid(target):
		# Sin objetivo válido el HUD se oculta (AUD-A26, hallazgo 1).
		visible = false
		return
	if _target_int(target, "rings") > 0:
		_blink_ticks = -1
	else:
		_blink_ticks += 1
	_refresh()


## A315: en una zona sin reloj no se ven ni las cifras ni la placa del tiempo.
func _hide_time_without_clock() -> void:
	var zone := _level.get("zone") as ZoneRules
	if zone == null or zone.has_time:
		return
	time_node.visible = false
	(plates["tiempo"] as CanvasItem).visible = false


## Imagen del rótulo que se está mostrando (índice dentro de su animación).
func panel_frame() -> int:
	if _blink_ticks < 0:
		return 0
	var d := _panel_data.get_direction(PANEL_ANIM_NO_RINGS, 0)
	# Fusion: cada tick suma la velocidad; cada 100 avanza una imagen.
	return (_blink_ticks * d.speed / PlayerAnimator.FRAME_STEP) % d.frame_count()


func _group_offset(view: Vector2i, group_id: String) -> Vector2i:
	if override_offsets.has(group_id) and typeof(override_offsets[group_id]) == TYPE_VECTOR2I:
		return override_offsets[group_id] as Vector2i
	var aspect := ScreenMode.aspect_for_width(view.x)
	return UserSettings.active().hud_offset(aspect, layout_name, group_id)


func _refresh() -> void:
	visible = is_instance_valid(target)
	if not visible:
		return
	var view := _level_view_size(_level)
	if view == Vector2i.ZERO:
		visible = false
		return
	results.update(_level.get("act_end") as ActEnd, view)
	if air_countdown_view != null:
		air_countdown_view.update(target, view)
	var digit := Vector2i(DIGIT_WIDTH, DIGIT_HEIGHT)
	# A167: las anclas son las del área segura; los desplazamientos del usuario
	# se buscan con el ancho completo de la vista.
	var safe := ScreenMode.safe_rect(view)
	var off_stats := safe.position + _group_offset(view, "stats")
	var off_lives := safe.position + _group_offset(view, "lives")
	var off_effects := safe.position + _group_offset(view, "effects")
	view = safe.size

	var who := clampi(character, 0, CHARACTER_NAMES.size() - 1)
	var character_name := _character_name()
	var icon_direction := _icon_override_dir if _icon_override_dir != null \
			else _icon_data.get_direction(CHARACTER_ICON_ANIMS[who], 0)
	_show_frame(icon, icon_direction, 0, layouts.position_of(layout_name, "icono", view) + off_lives,
			_recolored_texture(icon_direction.textures[0], character_name))
	icon.material = _icon_override_material

	var anim := PANEL_ANIM_NORMAL if _blink_ticks < 0 else PANEL_ANIM_NO_RINGS
	var d := _panel_data.get_direction(anim, 0)
	var pframe := panel_frame()
	_show_frame(panel, d, pframe, layouts.position_of(layout_name, "rotulos", view) + off_stats,
			_recolored_texture(d.textures[pframe], character_name))

	var at := layouts.position_of(layout_name, "score", view, digit, theme) + off_stats
	var text := str(maxi(_target_int(target, "score"), 0))
	var rewrite := text != score_text
	score_text = text
	_write(score_node, "score", text, at.x - text.length() * DIGIT_WIDTH, rewrite)
	score_node.position = Vector2(0, at.y)
	_refresh_time(view, digit, off_stats)
	at = layouts.position_of(layout_name, "anillos", view, digit, theme) + off_stats
	text = str(maxi(_target_int(target, "rings"), 0))
	rewrite = text != rings_text
	rings_text = text
	_write(rings_node, "anillos", text, at.x - text.length() * DIGIT_WIDTH, rewrite)
	rings_node.position = Vector2(0, at.y)
	at = layouts.position_of(layout_name, "vidas", view, digit, theme) + off_lives
	text = str(maxi(_target_int(target, "lives"), 0))
	rewrite = text != lives_text
	lives_text = text
	_write(lives_node, "vidas", text, at.x - text.length() * DIGIT_WIDTH, rewrite)
	lives_node.position = Vector2(0, at.y)

	var show_plates := _theme_has_plates()
	var fields := {"score": score_node, "tiempo": time_node, "anillos": rings_node}
	for row: String in ROW_PIECES:
		var plate: HudPlate = plates[row]
		plate.visible = show_plates
		if show_plates:
			_place_plate(plate, row, fields[row], view, off_stats)
	time_node.visible = true
	_hide_time_without_clock()

	var pause := layouts.piece(layout_name, "pausa")
	var touch_owns_pause := suppress_hud_pause or TouchAvailability.should_show_controls()
	pause_button.visible = bool(pause.get("visible", true)) and not touch_owns_pause
	if pause_button.visible:
		var pause_size := Vector2i(int(pause["ancho"]), int(pause["alto"]))
		if pause_button.texture != null:
			pause_size = Vector2i(pause_button.texture.get_size())
		# Fijo: no sigue al grupo de vidas en MOVE HUD.
		pause_button.rect = Rect2i(safe.position + layouts.position_of(layout_name, "pausa", view), pause_size)

	# Al final: la fila compacta se aparta de todo lo anterior.
	_refresh_effects(safe, off_stats, off_effects)


func _refresh_effects(safe: Rect2i, off_stats: Vector2i, off_effects: Vector2i) -> void:
	var view := safe.size
	match EffectHud.style():
		UserSettings.EffectHudStyle.NO_HUD:
			effects.show_nothing()
		UserSettings.EffectHudStyle.CLASSIC:
			effects.show_bar(target, layouts.piece(layout_name, "barra"),
					layouts.position_of(layout_name, "barra", view) + off_effects)
		UserSettings.EffectHudStyle.COMPACT:
			var side := UserSettings.active().effect_hud_side
			var pause := _pause_rect()
			var score_y := layouts.position_of(layout_name, "placa_score", view).y + off_stats.y
			var home := EffectHud.compact_home(layouts, side, safe,
					layouts.position_of(layout_name, "placa_anillos", view) + off_stats,
					score_y, pause)
			# off_effects ya trae el origen del área segura, que home no necesita.
			effects.show_compact(target, safe, home + off_effects - safe.position,
					_occupied_rects(pause), side == UserSettings.EffectHudSide.TOP_RIGHT,
					_recolored_spike_panel())


func _refresh_time(view: Vector2i, digit: Vector2i, off_stats: Vector2i) -> void:
	var fmt := str(layouts.theme_spec(theme).get("formato_tiempo", "centis"))
	if fmt == "original":
		var min_at := layouts.position_of(layout_name, "tiempo_minutos", view, digit, theme) + off_stats
		var div_at := layouts.position_of(layout_name, "tiempo_separador", view, digit, theme) + off_stats
		var sec_at := layouts.position_of(layout_name, "tiempo_segundos", view, digit, theme) + off_stats
		var text := format_time_original(_target_int(target, "act_time"))
		var rewrite := text != time_text
		time_text = text
		_write_original_time(text, min_at, div_at, sec_at, rewrite)
		return
	var at := layouts.position_of(layout_name, "tiempo", view, digit, theme) + off_stats
	var text := format_time(_target_int(target, "act_time"))
	var rewrite := text != time_text
	time_text = text
	_write(time_node, "tiempo", text, at.x, rewrite)
	time_node.position = Vector2(0, at.y)


func _write_original_time(text: String, min_at: Vector2i, div_at: Vector2i,
		sec_at: Vector2i, rewrite: bool) -> void:
	time_node.position = Vector2(0, min_at.y)
	var parts := text.split("\"")
	var mins := parts[0]
	var secs := parts[1]
	var positions := [
		Vector2(min_at.x - mins.length() * DIGIT_WIDTH, 0),
		Vector2(div_at.x - DIVIDER_HOTSPOT.x, div_at.y - DIVIDER_HOTSPOT.y - min_at.y),
		Vector2(sec_at.x - secs.length() * DIGIT_WIDTH, sec_at.y - min_at.y),
		Vector2(sec_at.x - (secs.length() - 1) * DIGIT_WIDTH, sec_at.y - min_at.y),
	]
	if rewrite:
		while time_node.get_child_count() < text.length():
			_new_sprite(time_node, "Glyph%d" % time_node.get_child_count())
	for i in time_node.get_child_count():
		var sprite := time_node.get_child(i) as Sprite2D
		sprite.visible = i < text.length()
		if not sprite.visible:
			continue
		sprite.position = positions[i]
		if rewrite:
			var c := text[i]
			sprite.texture = _quote if c == "\"" else _digits["tiempo"][c.to_int()]


func _theme_has_plates() -> bool:
	return layouts == null or bool(layouts.theme_spec(theme).get("placas", true))


func _theme_allows_character_spikes() -> bool:
	return layouts == null or bool(layouts.theme_spec(theme).get("puas_personaje", true))


## Imagen del rótulo con anillos: de ella sale la púa de la fila compacta.
func _recolored_spike_panel() -> Texture2D:
	return _recolored_texture(_panel_data.get_direction(PANEL_ANIM_NORMAL, 0).textures[0],
			_character_name())


## Botón de pausa a la vista: el del HUD o el táctil, donde se dibuje de verdad.
func _pause_rect() -> Rect2i:
	if pause_button.visible:
		return pause_button.rect
	var touch := _touch_controls()
	if touch == null:
		return Rect2i()
	# Oculto por la tarjeta de acto sigue contando: la fila no salta al acabar.
	var hidden := not touch.visible \
			and not (touch.suppressed and TouchAvailability.should_show_controls())
	if hidden or not touch.is_button_visible(TouchControls.PAUSE_ID):
		return Rect2i()
	var sprite := touch.button_sprite(TouchControls.PAUSE_ID)
	return _enclosing(sprite.get_transform() * sprite.get_rect())


func _touch_controls() -> TouchControls:
	if not is_instance_valid(_touch) and get_parent() != null:
		for node: Node in get_parent().get_children():
			if node is TouchControls:
				_touch = node as TouchControls
	return _touch if is_instance_valid(_touch) else null


## Lo que la fila compacta no puede tapar.
func _occupied_rects(pause: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var overlap := -EffectHud.compact_bounds(layouts).position.y
	if _theme_has_plates():
		for row: String in ROW_PIECES:
			var plate: HudPlate = plates[row]
			if plate.visible:
				# Las púas montan sobre la fila de encima, como en el rótulo.
				out.append(plate.rect.grow_individual(0, 0, 0, -overlap))
	else:
		var stats := group_rect("stats")
		if stats.has_area():
			out.append(stats.grow_individual(0, 0, 0, -overlap))
	for area: Rect2i in [pause, group_rect("lives"), _enclosing(ScreenOverlay.shown_rect)]:
		if area.has_area():
			out.append(area)
	return out


static func _enclosing(area: Rect2) -> Rect2i:
	var from := Vector2i(area.position.floor())
	return Rect2i(from, Vector2i(area.end.ceil()) - from)


## Tamaño de vista del nivel para el HUD: hud_view_size() si existe, o
## camera.screen_size() en Level. Devuelve Vector2i.ZERO si no es válido.
static func _level_view_size(p_level: Node) -> Vector2i:
	if p_level == null:
		return Vector2i.ZERO
	if p_level.has_method("hud_view_size"):
		var s: Variant = p_level.call("hud_view_size")
		if s is Vector2i and (s as Vector2i).x > 0 and (s as Vector2i).y > 0:
			return s as Vector2i
	var cam: Variant = p_level.get("camera")
	if cam != null and cam.has_method("screen_size"):
		var cs: Variant = cam.call("screen_size")
		if cs is Vector2i and (cs as Vector2i).x > 0 and (cs as Vector2i).y > 0:
			return cs as Vector2i
	return Vector2i.ZERO


static func _target_int(p_target: Object, prop: String) -> int:
	if p_target == null:
		return 0
	var val: Variant = p_target.get(prop)
	return int(val) if val != null else 0


## Ids de los efectos que el jugador tiene activos. Solo lee su estado.
static func active_effects(p: Object) -> Array[String]:
	return EffectHud.active_effects(p)


## La placa mide lo que dice la disposición y crece (a un lado o al otro) lo que
## haga falta para que el número quede dentro, con "relleno" de margen.
func _place_plate(plate: HudPlate, row: String, field: Node2D, view: Vector2i, offset := Vector2i.ZERO) -> void:
	var spec := layouts.piece(layout_name, "placa_%s" % row)
	var at := layouts.position_of(layout_name, "placa_%s" % row, view) + offset
	var left := at.x
	var right := at.x + int(spec["ancho"])
	var padding := int(spec["relleno"])
	for sprite: Sprite2D in field.get_children():
		if sprite.visible:
			left = mini(left, int(sprite.position.x) - padding)
			right = maxi(right, int(sprite.position.x + sprite.texture.get_size().x) + padding)
	plate.rect = Rect2i(left, at.y, right - left, int(spec["alto"]))


## Dibuja text (dígitos, ' y ") de izquierda a derecha desde x, dentro de field.
## Si rewrite es false, solo recoloca los glifos cuando x ha cambiado.
func _write(field: Node2D, piece: String, text: String, x: int, rewrite := true) -> void:
	if not rewrite:
		if field.get_child_count() == 0:
			return
		var first := field.get_child(0) as Sprite2D
		var delta_x := float(x) - first.position.x
		if delta_x == 0.0:
			return
		for i in field.get_child_count():
			var sprite := field.get_child(i) as Sprite2D
			if sprite.visible:
				sprite.position.x += delta_x
		return
	while field.get_child_count() < text.length():
		_new_sprite(field, "Glyph%d" % field.get_child_count())
	var cursor := x
	for i in field.get_child_count():
		var sprite := field.get_child(i) as Sprite2D
		sprite.visible = i < text.length()
		if not sprite.visible:
			continue
		var c := text[i]
		sprite.position = Vector2(cursor, 0)
		if c == "'":
			sprite.texture = _apostrophe
			cursor += int(_apostrophe.get_size().x)
		elif c == "\"":
			sprite.texture = _quote
			cursor += QUOTE_WIDTH
		else:
			sprite.texture = _digits[piece][c.to_int()]
			cursor += DIGIT_WIDTH


## Recolorea en la carga (A583) todo lo que el marcador puede mostrar del
## personaje: el icono y los cuadros del rótulo, con y sin anillos. Va también
## en CLASSIC, porque el estilo puede pasar a PLUS en plena partida.
func _prepare_recolors() -> void:
	var who := clampi(character, 0, CHARACTER_NAMES.size() - 1)
	_swapped_texture(_icon_data.get_direction(CHARACTER_ICON_ANIMS[who], 0).textures[0],
			_character_name())
	for anim: int in [PANEL_ANIM_NORMAL, PANEL_ANIM_NO_RINGS]:
		for texture: Texture2D in _panel_data.get_direction(anim, 0).textures:
			_swapped_texture(texture, _character_name())


func _character_name() -> String:
	return str(CHARACTER_NAMES[clampi(character, 0, CHARACTER_NAMES.size() - 1)])


## Devuelve `texture` con las púas recoloreadas al personaje según
## `layouts.emblem_swap` (PLUS), o la misma textura intacta (CLASSIC, o un
## personaje sin swap, p. ej. Sonic).
func _recolored_texture(texture: Texture2D, character_name: String) -> Texture2D:
	if style == Style.CLASSIC or not _theme_allows_character_spikes():
		return texture
	return _swapped_texture(texture, character_name)


## La versión recoloreada, sea cual sea el estilo. Cada textura se calcula una
## sola vez por (personaje, imagen base) y nunca se recalcula por tick.
func _swapped_texture(texture: Texture2D, character_name: String) -> Texture2D:
	var swap := layouts.emblem_swap(character_name)
	if swap.is_empty():
		return texture
	# La textura de load() es la misma instancia en toda la sesión
	# (PlayerAnimationData la comparte): su instance_id sirve de clave.
	var key := "%s::%d" % [character_name, texture.get_instance_id()]
	if _recolored.has(key):
		return _recolored[key]
	# Se recolorea una copia: la imagen de la textura base queda intacta, así que
	# CLASSIC sigue viéndose azul después de haber pasado por PLUS.
	var image := texture.get_image().duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.0:
				var html: String = c.to_html(false)
				if swap.has(html):
					var replacement: Color = swap[html]
					replacement.a = c.a
					image.set_pixel(x, y, replacement)
	var out := ImageTexture.create_from_image(image)
	_recolored[key] = out
	return out


## pos es el hotspot. Si se pasa `texture`, se usa en lugar de d.textures[frame]
## (mismo tamaño y hotspot: las púas ya recoloreadas).
func _show_frame(sprite: Sprite2D, d: PlayerAnimationData.Direction, frame: int, pos: Vector2i, texture: Texture2D = null) -> void:
	sprite.texture = texture if texture != null else d.textures[frame]
	sprite.position = Vector2(pos - d.hotspots[frame])


func _new_field(node_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	add_child(node)
	return node


func _new_plate(node_name: String, style_name: String) -> HudPlate:
	var plate := HudPlate.new()
	plate.name = node_name
	plate.set_style(layouts.style(style_name))
	add_child(plate)
	return plate


func _new_sprite(parent: Node, node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
	return sprite


func _load_image(id: int) -> Texture2D:
	var tex: Texture2D = load(IMAGES_DIR.path_join("%d.png" % id))
	if tex == null:
		push_error("LevelHud: no se pudo cargar %d.png" % id)
	return tex


## PNG del HUD por ruta de recurso (arte de B9).
func _load_texture(path: String) -> Texture2D:
	var tex: Texture2D = load(path) if not path.is_empty() else null
	if tex == null:
		push_error("LevelHud: no se pudo cargar %s" % path)
	return tex
