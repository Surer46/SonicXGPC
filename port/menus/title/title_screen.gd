class_name TitleScreen
extends Node2D
## Pantalla de título con su menú (A76).
##
## Determinista por ticks mediante step(), sin Tween. Usa únicamente los
## componentes de port/engine/presentation/ui (UiText, UiStyle), ScreenMode y
## MenuRoutes.

signal scene_requested(scene_path: String)

enum Phase {
	FADE_IN,
	PROMPT,
	MENU,
	FADE_OUT,
}

const TITLE_DIR := "res://assets/ui/titulo/"
const TITLE_JSON_PATH := TITLE_DIR + "imagenes.json"
const LOGO_DIR := "res://assets/ui/logo/"
const LOGO_JSON_PATH := LOGO_DIR + "logo.json"
const LOGO_FULL_PATH := LOGO_DIR + "logo_full.png"

const VIEW_WIDE := Vector2i(427, 240)
const VIEW_CLASSIC := Vector2i(320, 224)
const CLASSIC_CENTER_SHIFT_X := -53

const FADE_IN_TICKS := 30
const FADE_OUT_TICKS := 25
const BLINK_TICKS := 25

## Coordenadas de objeto en 427x240 (antes de restar el hotspot).
const CIELO_POSITIONS := [Vector2i(0, 0), Vector2i(320, 0), Vector2i(640, 0)]
const NUBES_GRANDES_OBJ_POS := Vector2i(-3, -4)
const NUBES_MEDIANAS_OBJ_POS := Vector2i(320, 54)
const NUBES_CHICAS_OBJ_POS := Vector2i(0, 83)

const MAR_5_OBJ_POS := Vector2i(0, 110)
const MAR_4_OBJ_POS := Vector2i(0, 115)
const MAR_3_OBJ_POS := Vector2i(0, 132)
const MAR_2_OBJ_POS := Vector2i(0, 136)
const MAR_1_OBJ_POS := Vector2i(0, 165)

## Extensión del mar para las filas 224..240 repitiendo la franja 200..216 de mar_1.
const SEA_EXT_Y := 224
const SEA_EXT_SRC_Y := 200
const SEA_EXT_HEIGHT := 16

const EMBLEMA_OBJ_POS := Vector2i(69, -7)
const SONIC_OBJ_POS := Vector2i(134, 0)
const TAILS_OBJ_POS := Vector2i(153, 59)
const KNUCKLES_OBJ_POS := Vector2i(189, -4)
const LOGO_OBJ_POS := Vector2i(213, 149)

## Velocidades de nubes (1 px cada N ticks).
const NUBES_GRANDES_DIV := 1
const NUBES_MEDIANAS_DIV := 2
const NUBES_CHICAS_DIV := 6

## Velocidades del mar en subpíxeles de 1/256 px por tick (4/8, 3/8, 2/8, 1/8).
const SEA_SUBPIXEL_SCALE := 256
const SEA_INITIAL_SPEEDS := [128, 96, 64, 32]
## Frenado proporcional de las cuatro capas (32 ticks hasta parar).
const SEA_BRAKE_DECELS := [4, 3, 2, 1]
const SEA_STOP_TRIGGER_X := -760

## Animaciones de las caras (ticks por cuadro = 100 / velocidad).
const ANIM_BASE := 100
const SONIC_FRAMES := [0, 1, 2, 1]
const SONIC_SPEED := 15
const KNUCKLES_FRAMES := [0, 1, 2, 3, 4, 5, 6, 7]
const KNUCKLES_SPEED := 25
const TAILS_SPEED := 25
const TAILS_IDLE_HOLD := 26

## Posiciones del aviso y del menú en 427x240.
const PROMPT_Y_WIDE := 221
const PROMPT_Y_CLASSIC := 213
const MENU_TEXT_X_WIDE := 163
const MENU_ROW_Y_WIDE := [211, 227]
const MENU_LINE_OFFSET := Vector2i(-4, 7)
const MENU_CURSOR_OFFSET := Vector2i(-22, 1)
const MENU_HIT_LEFT_PAD := 24
const MENU_HIT_RIGHT_PAD := 4
const MENU_HIT_TOP_PAD := 2
const MENU_HIT_HEIGHT := 13

const ROW_ID_START := "start_game"
const ROW_ID_OPTIONS := "options"
const ROW_LABEL_START := "START GAME"
const ROW_LABEL_OPTIONS := "OPTIONS"

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		view_size = value
		if _setup_done:
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var start_game_scene_path: String = MenuRoutes.START_GAME_SCENE
var options_scene_path: String = MenuRoutes.OPTIONS_SCENE:
	set(value):
		options_scene_path = value
		if _setup_done:
			_refresh_menu_options()

var phase: Phase = Phase.FADE_IN
var tick: int = 0
var phase_tick: int = 0
var blink_tick: int = 0
var selected_index: int = 0
var pending_scene_path: String = ""
var sea_braking: bool = false
var sea_stopped: bool = false
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _hotspots: Dictionary = {}
var _piece_sizes: Dictionary = {}
var _logo_hotspot := Vector2i.ZERO
var _tails_sequence: Array[int] = []

var _cielo_sprites: Array[Sprite2D] = []
var _nubes_grandes: Array[Sprite2D] = []
var _nubes_medianas: Array[Sprite2D] = []
var _nubes_chicas: Array[Sprite2D] = []
var _mar_5: Sprite2D = null
var _mar_layers: Array[Sprite2D] = [] # [mar_1, mar_2, mar_3, mar_4]
var _mar_1_ext: Sprite2D = null
var _sea_sub_x: Array[int] = [0, 0, 0, 0]
var _sea_speeds: Array[int] = [128, 96, 64, 32]

var _emblema: Sprite2D = null
var _sonic: Sprite2D = null
var _knuckles: Sprite2D = null
var _tails: Sprite2D = null
var _logo: Sprite2D = null

var _sonic_textures: Array[Texture2D] = []
var _knuckles_textures: Array[Texture2D] = []
var _tails_textures: Array[Texture2D] = []

var _prompt_text: UiText = null
var _menu_root: Node2D = null
var _cursor_sprite: Sprite2D = null
var _line_tex: Texture2D = null
var _line_selected_tex: Texture2D = null
var _row_nodes: Array[Dictionary] = []
var _visible_rows: Array[Dictionary] = []

var _fade_rect: ColorRect = null


func _ready() -> void:
	if not _setup_done:
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size)
		ScreenMode.apply(get_window(), size)


func setup(p_size: Vector2i = VIEW_WIDE, p_mobile: Variant = null) -> void:
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else MenuRoutes.is_mobile_platform()
	tick = 0
	phase = Phase.FADE_IN
	phase_tick = 0
	blink_tick = 0
	selected_index = 0
	pending_scene_path = ""
	sea_braking = false
	sea_stopped = false
	missing_assets.clear()
	_sea_sub_x = [0, 0, 0, 0]
	_sea_speeds.assign(SEA_INITIAL_SPEEDS)

	_clear_children()
	_build_tails_sequence()
	_load_metadata()
	_build_nodes()

	_setup_done = true
	_refresh_menu_options()
	_apply_layout()
	_apply_animation()
	_apply_phase_visuals()


func set_mobile(value: bool) -> void:
	_is_mobile = value
	if _prompt_text != null:
		_prompt_text.text = MenuRoutes.title_prompt(_is_mobile)


func is_mobile() -> bool:
	return _is_mobile


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func step() -> void:
	if not _setup_done:
		return
	tick += 1
	_step_sea()
	_apply_layout()
	_apply_animation()
	_step_phase()
	_apply_phase_visuals()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	match phase:
		Phase.FADE_IN, Phase.FADE_OUT:
			return false
		Phase.PROMPT:
			if _is_any_start_input(event):
				phase = Phase.MENU
				phase_tick = 0
				selected_index = 0
				_apply_phase_visuals()
				return true
			return false
		Phase.MENU:
			return _handle_menu_input(event)
	return false


func prompt_node() -> UiText:
	return _prompt_text


func menu_node() -> Node2D:
	return _menu_root


func fade_rect() -> ColorRect:
	return _fade_rect


func visible_row_ids() -> Array[String]:
	var ids: Array[String] = []
	for row in _visible_rows:
		ids.append(str(row["id"]))
	return ids


func row_hit_rect(visible_index: int) -> Rect2:
	if visible_index < 0 or visible_index >= _visible_rows.size():
		return Rect2()
	var row: Dictionary = _visible_rows[visible_index]
	var text_node: UiText = row["text"]
	var line_sprite: Sprite2D = row["line"]
	var line_w := int(line_sprite.texture.get_width()) if line_sprite.texture != null else 126
	var left := line_sprite.position.x - MENU_HIT_LEFT_PAD
	var width := line_w + MENU_HIT_LEFT_PAD + MENU_HIT_RIGHT_PAD
	var top := text_node.position.y - MENU_HIT_TOP_PAD
	return Rect2(left, top, width, MENU_HIT_HEIGHT)


func piece_sprite(piece_name: String) -> Sprite2D:
	match piece_name:
		"emblema":
			return _emblema
		"sonic":
			return _sonic
		"knuckles":
			return _knuckles
		"tails":
			return _tails
		"logo":
			return _logo
		"mar_5":
			return _mar_5
		"mar_4":
			return _mar_layers[3]
		"mar_3":
			return _mar_layers[2]
		"mar_2":
			return _mar_layers[1]
		"mar_1":
			return _mar_layers[0]
		"mar_1_ext":
			return _mar_1_ext
		"cursor":
			return _cursor_sprite
		_:
			return null


func cloud_sprites(layer_name: String) -> Array[Sprite2D]:
	match layer_name:
		"nubes_grandes":
			return _nubes_grandes
		"nubes_medianas":
			return _nubes_medianas
		"nubes_chicas":
			return _nubes_chicas
		"cielo":
			return _cielo_sprites
		_:
			return []


func sonic_frame_index() -> int:
	return SONIC_FRAMES[int(tick * SONIC_SPEED / ANIM_BASE) % SONIC_FRAMES.size()]


func knuckles_frame_index() -> int:
	return KNUCKLES_FRAMES[int(tick * KNUCKLES_SPEED / ANIM_BASE) % KNUCKLES_FRAMES.size()]


func tails_frame_index() -> int:
	return _tails_sequence[int(tick * TAILS_SPEED / ANIM_BASE) % _tails_sequence.size()]


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_cielo_sprites.clear()
	_nubes_grandes.clear()
	_nubes_medianas.clear()
	_nubes_chicas.clear()
	_mar_layers.clear()
	_row_nodes.clear()
	_visible_rows.clear()
	_sonic_textures.clear()
	_knuckles_textures.clear()
	_tails_textures.clear()
	_mar_5 = null
	_mar_1_ext = null
	_emblema = null
	_sonic = null
	_knuckles = null
	_tails = null
	_logo = null
	_prompt_text = null
	_menu_root = null
	_cursor_sprite = null
	_fade_rect = null


func _build_tails_sequence() -> void:
	_tails_sequence = [0, 1, 2, 3, 2, 1]
	for _i in TAILS_IDLE_HOLD:
		_tails_sequence.append(0)


func _load_metadata() -> void:
	_hotspots.clear()
	_piece_sizes.clear()
	if FileAccess.file_exists(TITLE_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TITLE_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var piezas: Variant = (parsed as Dictionary).get("piezas", {})
			if typeof(piezas) == TYPE_DICTIONARY:
				for key in (piezas as Dictionary).keys():
					var info: Variant = (piezas as Dictionary)[key]
					if typeof(info) == TYPE_DICTIONARY:
						var d: Dictionary = info
						var hs: Array = d.get("hotspot", [0, 0])
						_hotspots[str(key)] = Vector2i(int(hs[0]), int(hs[1]))
						_piece_sizes[str(key)] = Vector2i(int(d.get("ancho", 0)), int(d.get("alto", 0)))

	_logo_hotspot = Vector2i(85, 35)
	if FileAccess.file_exists(LOGO_JSON_PATH):
		var parsed_logo: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOGO_JSON_PATH))
		if typeof(parsed_logo) == TYPE_DICTIONARY:
			var imgs: Variant = (parsed_logo as Dictionary).get("images", {})
			if typeof(imgs) == TYPE_DICTIONARY and (imgs as Dictionary).has("logo_full"):
				var lf: Dictionary = (imgs as Dictionary)["logo_full"]
				var hs: Array = lf.get("hotspot", [85, 35])
				_logo_hotspot = Vector2i(int(hs[0]), int(hs[1]))


func _hotspot(piece_name: String) -> Vector2i:
	return _hotspots.get(piece_name, Vector2i.ZERO)


func _piece_width(piece_name: String, fallback: int) -> int:
	var sz: Vector2i = _piece_sizes.get(piece_name, Vector2i(fallback, 0))
	return sz.x if sz.x > 0 else fallback


func _build_nodes() -> void:
	# Cielo
	var cielo_tex := _load_texture(TITLE_DIR + "cielo.png")
	for i in CIELO_POSITIONS.size():
		_cielo_sprites.append(_make_sprite(self, "Cielo%d" % i, cielo_tex))

	# Nubes (fondo a frente: chicas, medianas, grandes)
	var nubes_chicas_tex := _load_texture(TITLE_DIR + "nubes_chicas.png")
	for i in 3:
		_nubes_chicas.append(_make_sprite(self, "NubesChicas%d" % i, nubes_chicas_tex))

	var nubes_medianas_tex := _load_texture(TITLE_DIR + "nubes_medianas.png")
	for i in 2:
		_nubes_medianas.append(_make_sprite(self, "NubesMedianas%d" % i, nubes_medianas_tex))

	var nubes_grandes_tex := _load_texture(TITLE_DIR + "nubes_grandes.png")
	for i in 2:
		_nubes_grandes.append(_make_sprite(self, "NubesGrandes%d" % i, nubes_grandes_tex))

	# Mar (de lejos a cerca: mar_5, mar_4, mar_3, mar_2, mar_1 + franja inferior 224..240)
	_mar_5 = _make_sprite(self, "Mar5", _load_texture(TITLE_DIR + "mar_5.png"))
	var mar_4 := _make_sprite(self, "Mar4", _load_texture(TITLE_DIR + "mar_4.png"))
	var mar_3 := _make_sprite(self, "Mar3", _load_texture(TITLE_DIR + "mar_3.png"))
	var mar_2 := _make_sprite(self, "Mar2", _load_texture(TITLE_DIR + "mar_2.png"))
	var mar_1_tex := _load_texture(TITLE_DIR + "mar_1.png")
	var mar_1 := _make_sprite(self, "Mar1", mar_1_tex)
	_mar_layers = [mar_1, mar_2, mar_3, mar_4]

	_mar_1_ext = _make_sprite(self, "Mar1Ext", mar_1_tex)
	_mar_1_ext.region_enabled = true
	var mar_1_w := _piece_width("mar_1", 1280)
	var ext_src_y := SEA_EXT_SRC_Y - (MAR_1_OBJ_POS.y - _hotspot("mar_1").y)
	_mar_1_ext.region_rect = Rect2(0, ext_src_y, mar_1_w, SEA_EXT_HEIGHT)

	# Emblema, personajes y logo
	_emblema = _make_sprite(self, "Emblema", _load_texture(TITLE_DIR + "emblema.png"))
	for i in 3:
		_sonic_textures.append(_load_texture(TITLE_DIR + "sonic_%d.png" % i))
	for i in 8:
		_knuckles_textures.append(_load_texture(TITLE_DIR + "knuckles_%d.png" % i))
	for i in 4:
		_tails_textures.append(_load_texture(TITLE_DIR + "tails_%d.png" % i))

	_sonic = _make_sprite(self, "Sonic", _sonic_textures[0])
	_knuckles = _make_sprite(self, "Knuckles", _knuckles_textures[0])
	_tails = _make_sprite(self, "Tails", _tails_textures[0])
	_logo = _make_sprite(self, "Logo", _load_texture(LOGO_FULL_PATH))

	# Aviso inicial (PC / móvil)
	_prompt_text = UiText.new()
	_prompt_text.name = "PromptText"
	_prompt_text.text = MenuRoutes.title_prompt(_is_mobile)
	_prompt_text.selected = true
	_prompt_text.align = UiText.Align.CENTER
	add_child(_prompt_text)

	# Menú (START GAME / OPTIONS)
	_menu_root = Node2D.new()
	_menu_root.name = "Menu"
	add_child(_menu_root)

	_line_tex = _load_texture(UiStyle.LINE_PATH)
	_line_selected_tex = _load_texture(UiStyle.LINE_SELECTED_PATH)
	_cursor_sprite = _make_sprite(_menu_root, "Cursor", _load_texture(UiStyle.CURSOR_PATH))

	var row_defs := [
		{"id": ROW_ID_START, "label": ROW_LABEL_START},
		{"id": ROW_ID_OPTIONS, "label": ROW_LABEL_OPTIONS},
	]
	for i in row_defs.size():
		var def: Dictionary = row_defs[i]
		var line := _make_sprite(_menu_root, "Line%d" % i, _line_tex)
		var label := UiText.new()
		label.name = "Option%d" % i
		label.text = str(def["label"])
		label.align = UiText.Align.LEFT
		_menu_root.add_child(label)
		_row_nodes.append({
			"id": str(def["id"]),
			"text": label,
			"line": line,
		})

	# Fundido blanco encima de todo
	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _is_classic_view() -> bool:
	return ScreenMode.aspect_for_width(view_size.x) == ScreenMode.Aspect.ASPECT_4_3


func _has_options_scene() -> bool:
	if options_scene_path == "":
		return false
	return FileAccess.file_exists(options_scene_path) or ResourceLoader.exists(options_scene_path)


func _refresh_menu_options() -> void:
	_visible_rows.clear()
	var show_options := _has_options_scene()
	for row in _row_nodes:
		var is_opt := str(row["id"]) == ROW_ID_OPTIONS
		var active := (not is_opt) or show_options
		(row["text"] as UiText).visible = active
		(row["line"] as Sprite2D).visible = active
		if active:
			_visible_rows.append(row)
	if _visible_rows.is_empty():
		selected_index = 0
	else:
		selected_index = clampi(selected_index, 0, _visible_rows.size() - 1)
	_apply_menu_selection_visuals()


func _step_sea() -> void:
	if sea_stopped:
		return
	for i in _sea_sub_x.size():
		_sea_sub_x[i] -= _sea_speeds[i]

	if not sea_braking and _sea_pixel_x(0) <= SEA_STOP_TRIGGER_X:
		sea_braking = true

	if sea_braking:
		var all_zero := true
		for i in _sea_speeds.size():
			_sea_speeds[i] = maxi(0, _sea_speeds[i] - SEA_BRAKE_DECELS[i])
			if _sea_speeds[i] > 0:
				all_zero = false
		if all_zero:
			sea_stopped = true


func _sea_pixel_x(layer_index: int) -> int:
	return int(floorf(float(_sea_sub_x[layer_index]) / float(SEA_SUBPIXEL_SCALE)))


func _step_phase() -> void:
	match phase:
		Phase.FADE_IN:
			phase_tick += 1
			if phase_tick >= FADE_IN_TICKS:
				phase = Phase.PROMPT
				phase_tick = 0
				blink_tick = 0
		Phase.PROMPT:
			blink_tick += 1
		Phase.MENU:
			phase_tick += 1
		Phase.FADE_OUT:
			phase_tick += 1
			if phase_tick == FADE_OUT_TICKS:
				var target := pending_scene_path
				scene_requested.emit(target)
				if auto_change_scene and target != "" and is_inside_tree():
					var tree := get_tree()
					if tree != null:
						tree.change_scene_to_file(target)


func _apply_layout() -> void:
	var classic := _is_classic_view()
	var center_dx := CLASSIC_CENTER_SHIFT_X if classic else 0
	var menu_dy := view_size.y - VIEW_WIDE.y

	# Cielo
	var cielo_hs := _hotspot("cielo")
	for i in _cielo_sprites.size():
		_cielo_sprites[i].position = Vector2(CIELO_POSITIONS[i] - cielo_hs)

	# Nubes con repetición sin salto
	var w_grandes := _piece_width("nubes_grandes", 640)
	var base_grandes := NUBES_GRANDES_OBJ_POS - _hotspot("nubes_grandes")
	var off_grandes := int(tick / NUBES_GRANDES_DIV) % w_grandes
	for i in _nubes_grandes.size():
		_nubes_grandes[i].position = Vector2(base_grandes.x - off_grandes + i * w_grandes, base_grandes.y)

	var w_medianas := _piece_width("nubes_medianas", 640)
	var base_medianas := NUBES_MEDIANAS_OBJ_POS - _hotspot("nubes_medianas")
	var off_medianas := int(tick / NUBES_MEDIANAS_DIV) % w_medianas
	for i in _nubes_medianas.size():
		_nubes_medianas[i].position = Vector2(base_medianas.x - off_medianas + i * w_medianas, base_medianas.y)

	var w_chicas := _piece_width("nubes_chicas", 320)
	var base_chicas := NUBES_CHICAS_OBJ_POS - _hotspot("nubes_chicas")
	var off_chicas := int(tick / NUBES_CHICAS_DIV) % w_chicas
	for i in _nubes_chicas.size():
		_nubes_chicas[i].position = Vector2(base_chicas.x - off_chicas + i * w_chicas, base_chicas.y)

	# Mar
	_mar_5.position = Vector2(MAR_5_OBJ_POS - _hotspot("mar_5"))
	var mar_obj_pos := [MAR_1_OBJ_POS, MAR_2_OBJ_POS, MAR_3_OBJ_POS, MAR_4_OBJ_POS]
	var mar_names := ["mar_1", "mar_2", "mar_3", "mar_4"]
	for i in _mar_layers.size():
		var base_pos: Vector2i = mar_obj_pos[i] - _hotspot(mar_names[i])
		_mar_layers[i].position = Vector2(base_pos.x + _sea_pixel_x(i), base_pos.y)
	_mar_1_ext.position = Vector2(_mar_layers[0].position.x, SEA_EXT_Y)

	# Emblema, personajes y logo (-53 px en x en 4:3)
	_emblema.position = Vector2(EMBLEMA_OBJ_POS - _hotspot("emblema") + Vector2i(center_dx, 0))
	_sonic.position = Vector2(SONIC_OBJ_POS - _hotspot("sonic_0") + Vector2i(center_dx, 0))
	_tails.position = Vector2(TAILS_OBJ_POS - _hotspot("tails_0") + Vector2i(center_dx, 0))
	_knuckles.position = Vector2(KNUCKLES_OBJ_POS - _hotspot("knuckles_0") + Vector2i(center_dx, 0))
	_logo.position = Vector2(LOGO_OBJ_POS - _logo_hotspot + Vector2i(center_dx, 0))

	# Texto de aviso
	var prompt_y := PROMPT_Y_CLASSIC if classic else PROMPT_Y_WIDE
	_prompt_text.position = Vector2(int(view_size.x / 2), prompt_y)

	# Filas del menú
	var menu_x := MENU_TEXT_X_WIDE + center_dx
	for i in _row_nodes.size():
		var row: Dictionary = _row_nodes[i]
		var row_y: int = MENU_ROW_Y_WIDE[i] + menu_dy
		(row["text"] as UiText).position = Vector2(menu_x, row_y)
		(row["line"] as Sprite2D).position = Vector2(menu_x + MENU_LINE_OFFSET.x, row_y + MENU_LINE_OFFSET.y)

	_apply_menu_selection_visuals()

	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)


func _apply_animation() -> void:
	if not _sonic_textures.is_empty():
		_sonic.texture = _sonic_textures[sonic_frame_index()]
	if not _knuckles_textures.is_empty():
		_knuckles.texture = _knuckles_textures[knuckles_frame_index()]
	if not _tails_textures.is_empty():
		_tails.texture = _tails_textures[tails_frame_index()]


func _apply_phase_visuals() -> void:
	match phase:
		Phase.FADE_IN:
			_prompt_text.visible = false
			_menu_root.visible = false
			_fade_rect.visible = true
			_fade_rect.color.a = clampf(1.0 - float(phase_tick) / float(FADE_IN_TICKS), 0.0, 1.0)
		Phase.PROMPT:
			_prompt_text.visible = (int(blink_tick / BLINK_TICKS) % 2) == 0
			_menu_root.visible = false
			_fade_rect.visible = false
			_fade_rect.color.a = 0.0
		Phase.MENU:
			_prompt_text.visible = false
			_menu_root.visible = true
			_fade_rect.visible = false
			_fade_rect.color.a = 0.0
			_apply_menu_selection_visuals()
		Phase.FADE_OUT:
			_prompt_text.visible = false
			_menu_root.visible = true
			_fade_rect.visible = true
			_fade_rect.color.a = clampf(float(phase_tick) / float(FADE_OUT_TICKS), 0.0, 1.0)


func _apply_menu_selection_visuals() -> void:
	if _visible_rows.is_empty():
		if _cursor_sprite != null:
			_cursor_sprite.visible = false
		return
	var selected_row: Dictionary = _visible_rows[selected_index]
	for row in _visible_rows:
		var is_sel := row == selected_row
		(row["text"] as UiText).selected = is_sel
		(row["line"] as Sprite2D).texture = _line_selected_tex if is_sel else _line_tex
	var sel_text: UiText = selected_row["text"]
	_cursor_sprite.visible = true
	_cursor_sprite.position = Vector2(
		sel_text.position.x + MENU_CURSOR_OFFSET.x,
		sel_text.position.y + MENU_CURSOR_OFFSET.y
	)


func _is_any_start_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		return k.pressed and not k.echo
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	return false


func _handle_menu_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			return _try_touch_row(touch.position)
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return _try_touch_row(mb.position)
		return false

	if event.is_action_pressed("move_up", false):
		_move_selection(-1)
		return true
	if event.is_action_pressed("move_down", false):
		_move_selection(1)
		return true
	if event.is_action_pressed("menu_accept", false) or event.is_action_pressed("jump", false):
		_activate_selected()
		return true
	if event.is_action_pressed("menu_back", false):
		phase = Phase.PROMPT
		phase_tick = 0
		blink_tick = 0
		_apply_phase_visuals()
		return true
	return false


func _try_touch_row(pos: Vector2) -> bool:
	for i in _visible_rows.size():
		if row_hit_rect(i).has_point(pos):
			selected_index = i
			_apply_menu_selection_visuals()
			_activate_selected()
			return true
	return false


func _move_selection(delta: int) -> void:
	if _visible_rows.size() <= 1:
		return
	selected_index = posmod(selected_index + delta, _visible_rows.size())
	_apply_menu_selection_visuals()


func _activate_selected() -> void:
	if _visible_rows.is_empty():
		return
	var row_id := str(_visible_rows[selected_index]["id"])
	if row_id == ROW_ID_START:
		pending_scene_path = start_game_scene_path
	elif row_id == ROW_ID_OPTIONS:
		pending_scene_path = options_scene_path
	else:
		return
	phase = Phase.FADE_OUT
	phase_tick = 0
	_apply_phase_visuals()


func _make_sprite(parent: Node, node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = tex
	parent.add_child(sprite)
	return sprite


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("TitleScreen: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
