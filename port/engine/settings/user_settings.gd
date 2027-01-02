class_name UserSettings
extends RefCounted
## Ajustes del usuario (A77): lectura, validación, guardado y aplicación.
##
## Único módulo que lee y guarda la configuración en ScreenMode.config_path,
## conservando las claves existentes (video/aspect, video/hud). Un valor
## inválido o un archivo dañado se ignoran usando los valores de fábrica.
##
## No conoce la simulación ni afecta replays: solo ajusta pantalla, InputMap
## y presentación (HUD, animador, capa de scanlines/FPS) mediante suscriptores.

enum HudStyle { PLUS, CLASSIC }
## Estilo visual del marcador por modo (A631). Preparado para añadir nuevos
## estilos en el enum y en HUD_THEME_NAMES sin tocar condiciones.
enum HudTheme { DEMO, CLASSIC, CUSTOM }
enum AnimationStyle { SMOOTH, CLASSIC }
enum CameraStyle { SONIC_CD, STATIC }
enum BackgroundStyle { ORIGINAL, REMAKE }
enum SpriteStyle { CLASSIC, REMAKE }
enum JumpStyle { CLASSIC, DEMO }
enum DoomsdayForm { HYPER, SUPER }
## Qué interfaz de menús usar con un mando en el móvil (A221).
enum InterfaceMode { AUTO, TOUCH, CLASSIC }
## Esquina del contador de FPS (A243).
enum FpsPosition { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }
## Cómo se ven los efectos del HUD y en qué lado va la fila compacta (A566).
enum EffectHudStyle { CLASSIC, COMPACT, NO_HUD }
enum EffectHudSide { TOP_LEFT, TOP_RIGHT }

const EFFECT_HUD_STYLE_NAMES := {
	"classic": EffectHudStyle.CLASSIC,
	"compact": EffectHudStyle.COMPACT,
	"no_hud": EffectHudStyle.NO_HUD,
}
const EFFECT_HUD_SIDE_NAMES := {
	"top_left": EffectHudSide.TOP_LEFT,
	"top_right": EffectHudSide.TOP_RIGHT,
}

const FPS_POSITION_NAMES := {
	"top_left": FpsPosition.TOP_LEFT,
	"top_right": FpsPosition.TOP_RIGHT,
	"bottom_left": FpsPosition.BOTTOM_LEFT,
	"bottom_right": FpsPosition.BOTTOM_RIGHT,
}

const SECTION_VIDEO := ScreenMode.CONFIG_SECTION
const SECTION_GAME := "game"
const SECTION_CONTROLS := "controls"
const SECTION_TOUCH := "touch"
const SECTION_HUD_OFFSETS := "hud_offsets"

const KEY_ASPECT := ScreenMode.CONFIG_KEY
const KEY_FULLSCREEN := "fullscreen"
const KEY_SCALING := "scaling"
const KEY_SCANLINES := "scanlines"
const KEY_FPS_COUNTER := "fps_counter"
const KEY_FPS_POSITION := "fps_position"
## Más el nombre de la esquina.
const KEY_FPS_OFFSET := "fps_offset_"
const KEY_HUD_STYLE := "hud_style"
const KEY_EFFECT_HUD_STYLE := "effect_hud_style"
const KEY_EFFECT_HUD_SIDE := "effect_hud_side"
const KEY_ANIMATION := "animation"
const KEY_CAMERA := "camera"
const KEY_BACKGROUND_STYLE := "background_style"
const KEY_SPRITE_STYLE := "sprite_style"
const KEY_JUMP_STYLE := "jump_style"
const KEY_DOOMSDAY_FORM := "doomsday_form"
const KEY_SUPER_STARS := "super_stars"
const KEY_SUPER_CANCEL := "super_cancel"
const KEY_TAILS_FLIGHT_CANCEL := "tails_flight_cancel"
const KEY_MUSIC_VOLUME := "music_volume"
const KEY_SFX_VOLUME := "sfx_volume"
const MIN_VOLUME := 0
const MAX_VOLUME := 10
const DEFAULT_VOLUME := 10
const KEY_TOUCH_BUTTON_SIZE := "button_size"
const KEY_TOUCH_OPACITY := "opacity"
const KEY_TOUCH_STICK_MODE := "stick_mode"
const KEY_TOUCH_STYLE := "style"
const KEY_INTERFACE := "interface"

const CAMERA_NAMES := {
	"sonic_cd": CameraStyle.SONIC_CD,
	"static": CameraStyle.STATIC,
}

const INTERFACE_NAMES := {
	"auto": InterfaceMode.AUTO,
	"touch": InterfaceMode.TOUCH,
	"classic": InterfaceMode.CLASSIC,
}
const HUD_STYLE_NAMES := {
	"plus": HudStyle.PLUS,
	"classic": HudStyle.CLASSIC,
}
const HUD_THEME_NAMES := {
	"demo": HudTheme.DEMO,
	"classic": HudTheme.CLASSIC,
}
const HUD_MODE_PROPERTIES := ["hud_levels", "hud_special", "hud_bonus"]
const ANIMATION_NAMES := {
	"smooth": AnimationStyle.SMOOTH,
	"classic": AnimationStyle.CLASSIC,
}
const DOOMSDAY_FORM_NAMES := {
	"hyper": DoomsdayForm.HYPER,
	"super": DoomsdayForm.SUPER,
}
const BACKGROUND_STYLE_NAMES := {
	"original": BackgroundStyle.ORIGINAL,
	"remake": BackgroundStyle.REMAKE,
}
const SPRITE_STYLE_NAMES := {
	"classic": SpriteStyle.CLASSIC,
	"remake": SpriteStyle.REMAKE,
}
const JUMP_STYLE_NAMES := {
	"classic": JumpStyle.CLASSIC,
	"demo": JumpStyle.DEMO,
}

## Definición ordenada de las acciones reasignables (CONTROLS).
const CONTROL_SLOTS := [
	{"id": "up", "label": "UP", "action": &"move_up", "slot": 0},
	{"id": "down", "label": "DOWN", "action": &"move_down", "slot": 0},
	{"id": "left", "label": "LEFT", "action": &"move_left", "slot": 0},
	{"id": "right", "label": "RIGHT", "action": &"move_right", "slot": 0},
	{"id": "jump", "label": "JUMP", "action": &"jump", "slot": 0},
	{"id": "jump_2", "label": "JUMP 2", "action": &"jump", "slot": 1},
	# "swap": la fila solo se enseña si algún personaje elegible usa el botón.
	{"id": "swap", "label": "SWITCH", "action": &"character_swap", "slot": 0, "swap": true},
]

const CONTROL_ACTIONS := [&"move_up", &"move_down", &"move_left", &"move_right", &"jump",
		&"character_swap"]

## Número de personajes jugables disponibles hoy (solo Sonic).
## La condición de visibilidad de HUD STYLE vive aquí en un solo lugar.
const PLAYABLE_CHARACTER_COUNT := 1
static var playable_character_count: int = PLAYABLE_CHARACTER_COUNT

static var _active: UserSettings = null
## Lista de {"owner": WeakRef, "callback": Callable} notificados al cambiar ajustes.
static var _subscribers: Array[Dictionary] = []

var aspect: ScreenMode.Aspect = ScreenMode.DEFAULT_ASPECT
var fullscreen: bool = false
var scaling: ScreenMode.Scaling = ScreenMode.DEFAULT_SCALING
var scanlines: bool = false
var fps_counter: bool = false
var fps_position: FpsPosition = FpsPosition.BOTTOM_RIGHT
## Cuánto se movió el contador desde cada esquina (A343): FpsPosition -> Vector2i.
var fps_offsets: Dictionary = {}
var hud_style: HudStyle = HudStyle.PLUS
var hud_levels: HudTheme = HudTheme.DEMO
var hud_special: HudTheme = HudTheme.DEMO
var hud_bonus: HudTheme = HudTheme.DEMO
var effect_hud_style: EffectHudStyle = EffectHudStyle.CLASSIC
var effect_hud_side: EffectHudSide = EffectHudSide.TOP_RIGHT
var animation: AnimationStyle = AnimationStyle.CLASSIC
var camera: CameraStyle = CameraStyle.SONIC_CD
var background_style: BackgroundStyle = BackgroundStyle.ORIGINAL
var sprite_style: SpriteStyle = SpriteStyle.CLASSIC
var jump_style: JumpStyle = JumpStyle.CLASSIC
## Forma en juego. No es una opción: la fija la partida al abrir un nivel (A334).
var doomsday_form: DoomsdayForm = DoomsdayForm.HYPER
var super_stars: bool = true
## El botón Super deja la forma Super en un salto (A520).
var super_cancel: bool = false
## El botón de cambio corta el vuelo de Tails (A341).
var tails_flight_cancel: bool = true
var music_volume: int = DEFAULT_VOLUME
var sfx_volume: int = DEFAULT_VOLUME
var interface_mode: InterfaceMode = InterfaceMode.AUTO

## slot_id -> physical_keycode (int)
var key_bindings: Dictionary = {}
## slot_id -> JoyButton (int)
var joy_bindings: Dictionary = {}

## Ajustes de controles táctiles y desplazamientos del HUD (A78 / A87).
var touch_button_size: int = TouchLayout.DEFAULT_BUTTON_SIZE
var touch_opacity: int = TouchLayout.DEFAULT_OPACITY
var touch_stick_mode: TouchLayout.StickMode = TouchLayout.DEFAULT_STICK_MODE
## Id de TouchStyle.STYLES (A506).
var touch_style: String = TouchStyle.DEFAULT
## aspect_key (ScreenMode.NAMES) -> {piece_id -> Vector2i}
var touch_offsets: Dictionary = {}
## aspect_key (ScreenMode.NAMES) -> {piece_id -> int (50..200)}
var touch_piece_sizes: Dictionary = {}
## aspect_key -> {layout_name ("pc" / "movil") -> {group_id -> Vector2i}}
var hud_offsets: Dictionary = {}


func _init() -> void:
	reset_to_defaults()


static func has_multiple_playable_characters() -> bool:
	return playable_character_count > 1


static func active() -> UserSettings:
	if _active == null:
		_active = UserSettings.new()
	return _active


static func is_classic_animation() -> bool:
	return active().animation == AnimationStyle.CLASSIC


static func is_static_camera() -> bool:
	return active().camera == CameraStyle.STATIC


static func is_classic_hud() -> bool:
	return active().hud_style == HudStyle.CLASSIC


static func hud_theme_name(value: HudTheme) -> StringName:
	var found: Variant = HUD_THEME_NAMES.find_key(value)
	return StringName(str(found)) if found != null else &"demo"


func global_hud_style() -> HudTheme:
	var first: HudTheme = hud_levels
	for key: String in HUD_MODE_PROPERTIES:
		if get(key) != first:
			return HudTheme.CUSTOM
	return first


func set_global_hud_style(value: HudTheme) -> void:
	if HUD_THEME_NAMES.find_key(value) == null:
		return
	for key: String in HUD_MODE_PROPERTIES:
		set(key, value)


static func is_super_stars_enabled() -> bool:
	return active().super_stars


static func is_remake_sprites() -> bool:
	return active().sprite_style == SpriteStyle.REMAKE


static func is_demo_jump_style() -> bool:
	return active().jump_style == JumpStyle.DEMO


static func sanitize_volume(value: int) -> int:
	return clampi(value, MIN_VOLUME, MAX_VOLUME)


static func subscribe(owner: Object, callback: Callable) -> void:
	if owner == null or not callback.is_valid():
		return
	_prune_subscribers()
	for entry in _subscribers:
		var ref: WeakRef = entry["owner"]
		if ref.get_ref() == owner and entry["callback"] == callback:
			return
	_subscribers.append({"owner": weakref(owner), "callback": callback})


static func notify_subscribers() -> void:
	_prune_subscribers()
	var snapshot := _subscribers.duplicate()
	for entry in snapshot:
		var ref: WeakRef = entry["owner"]
		if ref.get_ref() == null:
			continue
		var cb: Callable = entry["callback"]
		if cb.is_valid():
			cb.call()


static func _prune_subscribers() -> void:
	var kept: Array[Dictionary] = []
	for entry in _subscribers:
		var ref: WeakRef = entry["owner"]
		if ref.get_ref() != null and (entry["callback"] as Callable).is_valid():
			kept.append(entry)
	_subscribers = kept


## Restaura todos los ajustes a sus valores de fábrica.
func reset_to_defaults() -> void:
	aspect = ScreenMode.default_aspect()
	fullscreen = false
	scaling = ScreenMode.DEFAULT_SCALING
	scanlines = false
	fps_counter = false
	fps_position = FpsPosition.BOTTOM_RIGHT
	fps_offsets.clear()
	hud_style = HudStyle.PLUS
	set_global_hud_style(HudTheme.DEMO)
	effect_hud_style = EffectHudStyle.CLASSIC
	effect_hud_side = EffectHudSide.TOP_RIGHT
	animation = AnimationStyle.CLASSIC
	camera = CameraStyle.SONIC_CD
	background_style = BackgroundStyle.ORIGINAL
	sprite_style = SpriteStyle.CLASSIC
	jump_style = JumpStyle.CLASSIC
	doomsday_form = DoomsdayForm.HYPER
	super_stars = true
	super_cancel = false
	tails_flight_cancel = true
	music_volume = DEFAULT_VOLUME
	sfx_volume = DEFAULT_VOLUME
	interface_mode = InterfaceMode.AUTO
	reset_controls()
	reset_touch_and_hud()


## Restaura tamaño, opacidad, modo de palanca y desplazamientos de controles táctiles y HUD.
func reset_touch_and_hud() -> void:
	touch_button_size = TouchLayout.DEFAULT_BUTTON_SIZE
	touch_opacity = TouchLayout.DEFAULT_OPACITY
	touch_stick_mode = TouchLayout.DEFAULT_STICK_MODE
	touch_style = TouchStyle.DEFAULT
	touch_offsets = {}
	touch_piece_sizes = {}
	hud_offsets = {}
	var piece_ids := TouchLayout.editable_piece_ids()
	for aspect_name in ScreenMode.NAMES.keys():
		var t_map := {}
		var s_map := {}
		for piece_id in piece_ids:
			t_map[piece_id] = Vector2i.ZERO
			s_map[piece_id] = TouchLayout.DEFAULT_PIECE_SIZE
		touch_offsets[aspect_name] = t_map
		touch_piece_sizes[aspect_name] = s_map

		var l_map := {}
		for layout_name in HudLayout.NAMES:
			var g_map := {}
			for group_id in HudLayout.HUD_GROUPS:
				g_map[group_id] = Vector2i.ZERO
			l_map[layout_name] = g_map
		hud_offsets[aspect_name] = l_map


func touch_piece_size(p_aspect: ScreenMode.Aspect, piece_id: String) -> int:
	var key := str(ScreenMode.NAMES.find_key(p_aspect))
	var by_aspect: Variant = touch_piece_sizes.get(key, {})
	if typeof(by_aspect) == TYPE_DICTIONARY:
		var v: Variant = (by_aspect as Dictionary).get(piece_id, TouchLayout.DEFAULT_PIECE_SIZE)
		if typeof(v) == TYPE_INT:
			return TouchLayout.sanitize_piece_size(int(v))
	return TouchLayout.DEFAULT_PIECE_SIZE


func set_touch_piece_size(p_aspect: ScreenMode.Aspect, piece_id: String, size_pct: int) -> void:
	var key := str(ScreenMode.NAMES.find_key(p_aspect))
	if not touch_piece_sizes.has(key):
		touch_piece_sizes[key] = {}
	var sanitized := TouchLayout.sanitize_piece_size(size_pct)
	(touch_piece_sizes[key] as Dictionary)[piece_id] = sanitized


func effective_touch_size(p_aspect: ScreenMode.Aspect, piece_id: String) -> int:
	return TouchLayout.effective_size_percent(touch_button_size, touch_piece_size(p_aspect, piece_id))


func touch_offset(p_aspect: ScreenMode.Aspect, piece_id: String) -> Vector2i:
	var key := str(ScreenMode.NAMES.find_key(p_aspect))
	var by_aspect: Variant = touch_offsets.get(key, {})
	if typeof(by_aspect) == TYPE_DICTIONARY:
		var v: Variant = (by_aspect as Dictionary).get(piece_id, Vector2i.ZERO)
		if typeof(v) == TYPE_VECTOR2I:
			return v
	return Vector2i.ZERO


func set_touch_offset(p_aspect: ScreenMode.Aspect, piece_id: String, offset: Vector2i) -> void:
	var key := str(ScreenMode.NAMES.find_key(p_aspect))
	if not touch_offsets.has(key):
		touch_offsets[key] = {}
	# No se recorta al guardar para conservar posiciones en franjas negras si
	# cambia el tamaño o el escalado; se ajusta al dibujar con controls_rect.
	(touch_offsets[key] as Dictionary)[piece_id] = offset


func fps_offset(corner: FpsPosition) -> Vector2i:
	return fps_offsets.get(corner, Vector2i.ZERO)


func set_fps_offset(corner: FpsPosition, offset: Vector2i) -> void:
	fps_offsets[corner] = offset


func hud_offset(p_aspect: ScreenMode.Aspect, layout_name: String, group_id: String) -> Vector2i:
	var key := str(ScreenMode.NAMES.find_key(p_aspect))
	var by_aspect: Variant = hud_offsets.get(key, {})
	if typeof(by_aspect) == TYPE_DICTIONARY:
		var by_layout: Variant = (by_aspect as Dictionary).get(layout_name, {})
		if typeof(by_layout) == TYPE_DICTIONARY:
			var v: Variant = (by_layout as Dictionary).get(group_id, Vector2i.ZERO)
			if typeof(v) == TYPE_VECTOR2I:
				return v
	return Vector2i.ZERO


func set_hud_offset(p_aspect: ScreenMode.Aspect, layout_name: String, group_id: String, offset: Vector2i) -> void:
	var key := str(ScreenMode.NAMES.find_key(p_aspect))
	if not hud_offsets.has(key):
		hud_offsets[key] = {}
	var by_aspect: Dictionary = hud_offsets[key]
	if not by_aspect.has(layout_name):
		by_aspect[layout_name] = {}
	var view := ScreenMode.storage_size(p_aspect)
	var hl := HudLayout.shared_default()
	var base := hl.group_base_rect(layout_name, group_id, view, effect_hud_style, effect_hud_side) \
			if hl != null else Rect2i()
	var clamped := TouchLayout.clamp_offset(base, offset, Rect2i(Vector2i.ZERO, view)) if base.size != Vector2i.ZERO else Vector2i.ZERO
	(by_aspect[layout_name] as Dictionary)[group_id] = clamped


## Restaura solo los controles a los definidos en project.godot.
func reset_controls() -> void:
	var defaults := read_project_default_controls()
	key_bindings = (defaults["keys"] as Dictionary).duplicate()
	joy_bindings = (defaults["joy"] as Dictionary).duplicate()


## Lee las teclas físicas y botones de mando de fábrica desde project.godot.
static func read_project_default_controls() -> Dictionary:
	var keys := {}
	var joy := {}
	for slot_def in CONTROL_SLOTS:
		var id := str(slot_def["id"])
		var action := String(slot_def["action"])
		var slot_idx := int(slot_def["slot"])
		var raw: Variant = ProjectSettings.get_setting("input/" + action, null)
		var action_keys: Array[int] = []
		var action_joys: Array[int] = []
		if typeof(raw) == TYPE_DICTIONARY:
			var events: Variant = (raw as Dictionary).get("events", [])
			if typeof(events) == TYPE_ARRAY:
				for ev in events:
					if ev is InputEventKey:
						var k := ev as InputEventKey
						var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
						if code != KEY_NONE:
							action_keys.append(int(code))
					elif ev is InputEventJoypadButton:
						action_joys.append(int((ev as InputEventJoypadButton).button_index))
		keys[id] = action_keys[slot_idx] if slot_idx < action_keys.size() else _fallback_key(id)
		joy[id] = action_joys[slot_idx] if slot_idx < action_joys.size() else _fallback_joy(id)
	return {"keys": keys, "joy": joy}


static func _fallback_key(slot_id: String) -> int:
	match slot_id:
		"up": return KEY_UP
		"down": return KEY_DOWN
		"left": return KEY_LEFT
		"right": return KEY_RIGHT
		"jump": return KEY_Z
		"jump_2": return KEY_SPACE
		"swap": return KEY_X
		_: return KEY_NONE


static func _fallback_joy(slot_id: String) -> int:
	match slot_id:
		"up": return JOY_BUTTON_DPAD_UP
		"down": return JOY_BUTTON_DPAD_DOWN
		"left": return JOY_BUTTON_DPAD_LEFT
		"right": return JOY_BUTTON_DPAD_RIGHT
		"jump": return JOY_BUTTON_A
		"jump_2": return JOY_BUTTON_X
		"swap": return JOY_BUTTON_B
		_: return JOY_BUTTON_INVALID


## Carga desde path (por defecto ScreenMode.config_path).
## Si el archivo no existe o está dañado, deja valores de fábrica y devuelve false.
func load_from(path: String = ScreenMode.config_path) -> bool:
	reset_to_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false

	if cfg.has_section_key(SECTION_VIDEO, KEY_ASPECT):
		var raw_aspect: Variant = cfg.get_value(SECTION_VIDEO, KEY_ASPECT)
		if typeof(raw_aspect) == TYPE_STRING and ScreenMode.NAMES.has(raw_aspect):
			aspect = ScreenMode.NAMES[raw_aspect]

	if cfg.has_section_key(SECTION_VIDEO, KEY_FULLSCREEN):
		var raw_fullscreen: Variant = cfg.get_value(SECTION_VIDEO, KEY_FULLSCREEN)
		if typeof(raw_fullscreen) == TYPE_BOOL:
			fullscreen = raw_fullscreen

	if cfg.has_section_key(SECTION_VIDEO, KEY_SCALING):
		var raw_scaling: Variant = cfg.get_value(SECTION_VIDEO, KEY_SCALING)
		if typeof(raw_scaling) == TYPE_STRING and ScreenMode.SCALING_NAMES.has(raw_scaling):
			scaling = ScreenMode.SCALING_NAMES[raw_scaling]

	if cfg.has_section_key(SECTION_VIDEO, KEY_SCANLINES):
		var raw_scanlines: Variant = cfg.get_value(SECTION_VIDEO, KEY_SCANLINES)
		if typeof(raw_scanlines) == TYPE_BOOL:
			scanlines = raw_scanlines

	_load_fps_from(cfg)

	if cfg.has_section_key(SECTION_VIDEO, KEY_HUD_STYLE):
		var raw_hud_style: Variant = cfg.get_value(SECTION_VIDEO, KEY_HUD_STYLE)
		if typeof(raw_hud_style) == TYPE_STRING and HUD_STYLE_NAMES.has(raw_hud_style):
			hud_style = HUD_STYLE_NAMES[raw_hud_style]

	for key: String in HUD_MODE_PROPERTIES:
		if cfg.has_section_key(SECTION_VIDEO, key):
			var raw_theme: Variant = cfg.get_value(SECTION_VIDEO, key)
			if typeof(raw_theme) == TYPE_STRING and HUD_THEME_NAMES.has(raw_theme):
				set(key, HUD_THEME_NAMES[raw_theme])

	_load_effect_hud_from(cfg)
	_load_game_from(cfg)
	_load_controls_from(cfg)
	_load_touch_and_hud_from(cfg)
	return true


func _load_effect_hud_from(cfg: ConfigFile) -> void:
	var raw_style: Variant = cfg.get_value(SECTION_VIDEO, KEY_EFFECT_HUD_STYLE, "")
	if typeof(raw_style) == TYPE_STRING and EFFECT_HUD_STYLE_NAMES.has(raw_style):
		effect_hud_style = EFFECT_HUD_STYLE_NAMES[raw_style]

	var raw_side: Variant = cfg.get_value(SECTION_VIDEO, KEY_EFFECT_HUD_SIDE, "")
	if typeof(raw_side) == TYPE_STRING and EFFECT_HUD_SIDE_NAMES.has(raw_side):
		effect_hud_side = EFFECT_HUD_SIDE_NAMES[raw_side]


func _load_fps_from(cfg: ConfigFile) -> void:
	if cfg.has_section_key(SECTION_VIDEO, KEY_FPS_COUNTER):
		var raw_fps: Variant = cfg.get_value(SECTION_VIDEO, KEY_FPS_COUNTER)
		if typeof(raw_fps) == TYPE_BOOL:
			fps_counter = raw_fps

	if cfg.has_section_key(SECTION_VIDEO, KEY_FPS_POSITION):
		var raw_corner: Variant = cfg.get_value(SECTION_VIDEO, KEY_FPS_POSITION)
		if typeof(raw_corner) == TYPE_STRING and FPS_POSITION_NAMES.has(raw_corner):
			fps_position = FPS_POSITION_NAMES[raw_corner]

	for corner: String in FPS_POSITION_NAMES:
		var raw_offset: Variant = cfg.get_value(SECTION_VIDEO, KEY_FPS_OFFSET + corner, Vector2i.ZERO)
		if typeof(raw_offset) == TYPE_VECTOR2I:
			set_fps_offset(FPS_POSITION_NAMES[corner], raw_offset)


func _load_game_from(cfg: ConfigFile) -> void:
	var raw_camera: Variant = cfg.get_value(SECTION_GAME, KEY_CAMERA, "")
	if typeof(raw_camera) == TYPE_STRING and CAMERA_NAMES.has(raw_camera):
		camera = CAMERA_NAMES[raw_camera]

	# Un archivo sin cámara es anterior a A344: su SMOOTH era el de fábrica, no
	# una elección, y se queda el nuevo.
	if cfg.has_section_key(SECTION_GAME, KEY_ANIMATION) \
			and cfg.has_section_key(SECTION_GAME, KEY_CAMERA):
		var raw_anim: Variant = cfg.get_value(SECTION_GAME, KEY_ANIMATION)
		if typeof(raw_anim) == TYPE_STRING and ANIMATION_NAMES.has(raw_anim):
			animation = ANIMATION_NAMES[raw_anim]

	if cfg.has_section_key(SECTION_GAME, KEY_DOOMSDAY_FORM):
		var raw_form: Variant = cfg.get_value(SECTION_GAME, KEY_DOOMSDAY_FORM)
		if typeof(raw_form) == TYPE_STRING and DOOMSDAY_FORM_NAMES.has(raw_form):
			doomsday_form = DOOMSDAY_FORM_NAMES[raw_form]

	if cfg.has_section_key(SECTION_GAME, KEY_BACKGROUND_STYLE):
		var raw_bg: Variant = cfg.get_value(SECTION_GAME, KEY_BACKGROUND_STYLE)
		if typeof(raw_bg) == TYPE_STRING and BACKGROUND_STYLE_NAMES.has(raw_bg):
			background_style = BACKGROUND_STYLE_NAMES[raw_bg]

	if cfg.has_section_key(SECTION_GAME, KEY_SPRITE_STYLE):
		var raw_sprites: Variant = cfg.get_value(SECTION_GAME, KEY_SPRITE_STYLE)
		if typeof(raw_sprites) == TYPE_STRING and SPRITE_STYLE_NAMES.has(raw_sprites):
			sprite_style = SPRITE_STYLE_NAMES[raw_sprites]

	if cfg.has_section_key(SECTION_GAME, KEY_JUMP_STYLE):
		var raw_jump: Variant = cfg.get_value(SECTION_GAME, KEY_JUMP_STYLE)
		if typeof(raw_jump) == TYPE_STRING and JUMP_STYLE_NAMES.has(raw_jump):
			jump_style = JUMP_STYLE_NAMES[raw_jump]

	if cfg.has_section_key(SECTION_GAME, KEY_SUPER_STARS):
		var raw_super_stars: Variant = cfg.get_value(SECTION_GAME, KEY_SUPER_STARS)
		if typeof(raw_super_stars) == TYPE_BOOL:
			super_stars = raw_super_stars

	if cfg.has_section_key(SECTION_GAME, KEY_SUPER_CANCEL):
		var raw_super_cancel: Variant = cfg.get_value(SECTION_GAME, KEY_SUPER_CANCEL)
		if typeof(raw_super_cancel) == TYPE_BOOL:
			super_cancel = raw_super_cancel

	if cfg.has_section_key(SECTION_GAME, KEY_TAILS_FLIGHT_CANCEL):
		var raw_flight_cancel: Variant = cfg.get_value(SECTION_GAME, KEY_TAILS_FLIGHT_CANCEL)
		if typeof(raw_flight_cancel) == TYPE_BOOL:
			tails_flight_cancel = raw_flight_cancel

	if cfg.has_section_key(SECTION_GAME, KEY_MUSIC_VOLUME):
		var raw_music_vol: Variant = cfg.get_value(SECTION_GAME, KEY_MUSIC_VOLUME)
		if typeof(raw_music_vol) == TYPE_INT:
			music_volume = sanitize_volume(int(raw_music_vol))

	if cfg.has_section_key(SECTION_GAME, KEY_SFX_VOLUME):
		var raw_sfx_vol: Variant = cfg.get_value(SECTION_GAME, KEY_SFX_VOLUME)
		if typeof(raw_sfx_vol) == TYPE_INT:
			sfx_volume = sanitize_volume(int(raw_sfx_vol))

	if cfg.has_section_key(SECTION_GAME, KEY_INTERFACE):
		var raw_interface: Variant = cfg.get_value(SECTION_GAME, KEY_INTERFACE)
		if typeof(raw_interface) == TYPE_STRING and INTERFACE_NAMES.has(raw_interface):
			interface_mode = INTERFACE_NAMES[raw_interface]


func _load_touch_and_hud_from(cfg: ConfigFile) -> void:
	if cfg.has_section_key(SECTION_TOUCH, KEY_TOUCH_BUTTON_SIZE):
		var raw_sz: Variant = cfg.get_value(SECTION_TOUCH, KEY_TOUCH_BUTTON_SIZE)
		if typeof(raw_sz) == TYPE_INT:
			touch_button_size = clampi(int(raw_sz), TouchLayout.MIN_BUTTON_SIZE, TouchLayout.MAX_BUTTON_SIZE)

	if cfg.has_section_key(SECTION_TOUCH, KEY_TOUCH_OPACITY):
		var raw_op: Variant = cfg.get_value(SECTION_TOUCH, KEY_TOUCH_OPACITY)
		if typeof(raw_op) == TYPE_INT:
			touch_opacity = clampi(int(raw_op), TouchLayout.MIN_OPACITY, TouchLayout.MAX_OPACITY)

	if cfg.has_section_key(SECTION_TOUCH, KEY_TOUCH_STICK_MODE):
		var raw_sm: Variant = cfg.get_value(SECTION_TOUCH, KEY_TOUCH_STICK_MODE)
		if typeof(raw_sm) == TYPE_STRING and TouchLayout.STICK_MODE_NAMES.has(raw_sm):
			touch_stick_mode = TouchLayout.STICK_MODE_NAMES[raw_sm]

	if cfg.has_section_key(SECTION_TOUCH, KEY_TOUCH_STYLE):
		var raw_style: Variant = cfg.get_value(SECTION_TOUCH, KEY_TOUCH_STYLE)
		if typeof(raw_style) == TYPE_STRING:
			touch_style = TouchStyle.sanitize(raw_style)

	var piece_ids := TouchLayout.editable_piece_ids()
	var hl := HudLayout.shared_default()
	for aspect_name in ScreenMode.NAMES.keys():
		var p_aspect: ScreenMode.Aspect = ScreenMode.NAMES[aspect_name]
		var safe_aspect := str(aspect_name).replace(":", "_")
		var view := ScreenMode.storage_size(p_aspect)
		var bounds := Rect2i(Vector2i.ZERO, view)

		for piece_id in piece_ids:
			var s_key := "size_%s_%s" % [safe_aspect, piece_id]
			if cfg.has_section_key(SECTION_TOUCH, s_key):
				var raw_ps: Variant = cfg.get_value(SECTION_TOUCH, s_key)
				if typeof(raw_ps) == TYPE_INT:
					(touch_piece_sizes[aspect_name] as Dictionary)[piece_id] = TouchLayout.sanitize_piece_size(int(raw_ps))

		for piece_id in piece_ids:
			var t_key := "offset_%s_%s" % [safe_aspect, piece_id]
			if cfg.has_section_key(SECTION_TOUCH, t_key):
				var raw_off: Variant = cfg.get_value(SECTION_TOUCH, t_key)
				if typeof(raw_off) == TYPE_VECTOR2I:
					(touch_offsets[aspect_name] as Dictionary)[piece_id] = raw_off as Vector2i

		for layout_name in HudLayout.NAMES:
			for group_id in HudLayout.HUD_GROUPS:
				var h_key := "offset_%s_%s_%s" % [safe_aspect, layout_name, group_id]
				if cfg.has_section_key(SECTION_HUD_OFFSETS, h_key):
					var raw_hoff: Variant = cfg.get_value(SECTION_HUD_OFFSETS, h_key)
					if typeof(raw_hoff) == TYPE_VECTOR2I:
						var base := hl.group_base_rect(layout_name, group_id, view,
								effect_hud_style, effect_hud_side) if hl != null else Rect2i()
						((hud_offsets[aspect_name] as Dictionary)[layout_name] as Dictionary)[group_id] = (
							TouchLayout.clamp_offset(base, raw_hoff as Vector2i, bounds)
							if base.size != Vector2i.ZERO
							else Vector2i.ZERO
						)


func _load_controls_from(cfg: ConfigFile) -> void:
	var loaded_keys := key_bindings.duplicate()
	var seen_keys := {}
	var keys_valid := true
	for slot_def in CONTROL_SLOTS:
		var id := str(slot_def["id"])
		if not cfg.has_section_key(SECTION_CONTROLS, "key_" + id):
			continue
		var raw_k: Variant = cfg.get_value(SECTION_CONTROLS, "key_" + id)
		if typeof(raw_k) != TYPE_INT or int(raw_k) <= 0 or int(raw_k) == KEY_ESCAPE:
			keys_valid = false
			break
		loaded_keys[id] = int(raw_k)
	if keys_valid:
		_free_unsaved_slots(cfg, "key_", loaded_keys)
		for slot_def in CONTROL_SLOTS:
			var code := int(loaded_keys[str(slot_def["id"])])
			if seen_keys.has(code):
				keys_valid = false
				break
			seen_keys[code] = true
	if keys_valid:
		key_bindings = loaded_keys

	var loaded_joy := joy_bindings.duplicate()
	var seen_joy := {}
	var joy_valid := true
	for slot_def in CONTROL_SLOTS:
		var id := str(slot_def["id"])
		if not cfg.has_section_key(SECTION_CONTROLS, "joy_" + id):
			continue
		var raw_j: Variant = cfg.get_value(SECTION_CONTROLS, "joy_" + id)
		if typeof(raw_j) != TYPE_INT or int(raw_j) < 0:
			joy_valid = false
			break
		loaded_joy[id] = int(raw_j)
	if joy_valid:
		_free_unsaved_slots(cfg, "joy_", loaded_joy)
		for slot_def in CONTROL_SLOTS:
			var btn := int(loaded_joy[str(slot_def["id"])])
			if seen_joy.has(btn):
				joy_valid = false
				break
			seen_joy[btn] = true
	if joy_valid:
		joy_bindings = loaded_joy


## Una casilla que el archivo no tiene (guardado anterior a ella) no puede anular
## lo reasignado: si su valor de fábrica ya está ocupado, toma otro de fábrica que
## haya quedado libre.
static func _free_unsaved_slots(cfg: ConfigFile, prefix: String, bindings: Dictionary) -> void:
	var factory := bindings.duplicate()
	var defaults: Dictionary = read_project_default_controls()["keys" if prefix == "key_" else "joy"]
	var used := {}
	var unsaved: Array[String] = []
	for slot_def in CONTROL_SLOTS:
		var id := str(slot_def["id"])
		if cfg.has_section_key(SECTION_CONTROLS, prefix + id):
			used[int(bindings[id])] = true
		else:
			unsaved.append(id)
	for id in unsaved:
		var value := int(factory[id])
		if used.has(value):
			for other: int in defaults.values():
				if not used.has(other):
					value = other
					break
		bindings[id] = value
		used[value] = true


## Guarda todos los ajustes en path sin borrar otras claves existentes (como video/hud).
func save_to(path: String = ScreenMode.config_path) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION_VIDEO, KEY_ASPECT, ScreenMode.NAMES.find_key(aspect))
	cfg.set_value(SECTION_VIDEO, KEY_FULLSCREEN, fullscreen)
	cfg.set_value(SECTION_VIDEO, KEY_SCALING, ScreenMode.SCALING_NAMES.find_key(scaling))
	cfg.set_value(SECTION_VIDEO, KEY_SCANLINES, scanlines)
	cfg.set_value(SECTION_VIDEO, KEY_FPS_COUNTER, fps_counter)
	cfg.set_value(SECTION_VIDEO, KEY_FPS_POSITION, FPS_POSITION_NAMES.find_key(fps_position))
	for corner: String in FPS_POSITION_NAMES:
		cfg.set_value(SECTION_VIDEO, KEY_FPS_OFFSET + corner, fps_offset(FPS_POSITION_NAMES[corner]))
	cfg.set_value(SECTION_VIDEO, KEY_HUD_STYLE, HUD_STYLE_NAMES.find_key(hud_style))
	for key: String in HUD_MODE_PROPERTIES:
		cfg.set_value(SECTION_VIDEO, key, HUD_THEME_NAMES.find_key(get(key)))
	cfg.set_value(SECTION_VIDEO, KEY_EFFECT_HUD_STYLE,
			EFFECT_HUD_STYLE_NAMES.find_key(effect_hud_style))
	cfg.set_value(SECTION_VIDEO, KEY_EFFECT_HUD_SIDE,
			EFFECT_HUD_SIDE_NAMES.find_key(effect_hud_side))
	cfg.set_value(SECTION_GAME, KEY_ANIMATION, ANIMATION_NAMES.find_key(animation))
	cfg.set_value(SECTION_GAME, KEY_CAMERA, CAMERA_NAMES.find_key(camera))
	cfg.set_value(SECTION_GAME, KEY_BACKGROUND_STYLE,
			BACKGROUND_STYLE_NAMES.find_key(background_style))
	cfg.set_value(SECTION_GAME, KEY_SPRITE_STYLE,
			SPRITE_STYLE_NAMES.find_key(sprite_style))
	cfg.set_value(SECTION_GAME, KEY_JUMP_STYLE,
			JUMP_STYLE_NAMES.find_key(jump_style))
	cfg.set_value(SECTION_GAME, KEY_DOOMSDAY_FORM, DOOMSDAY_FORM_NAMES.find_key(doomsday_form))
	cfg.set_value(SECTION_GAME, KEY_SUPER_STARS, super_stars)
	cfg.set_value(SECTION_GAME, KEY_SUPER_CANCEL, super_cancel)
	cfg.set_value(SECTION_GAME, KEY_TAILS_FLIGHT_CANCEL, tails_flight_cancel)
	cfg.set_value(SECTION_GAME, KEY_MUSIC_VOLUME, sanitize_volume(music_volume))
	cfg.set_value(SECTION_GAME, KEY_SFX_VOLUME, sanitize_volume(sfx_volume))
	cfg.set_value(SECTION_GAME, KEY_INTERFACE, INTERFACE_NAMES.find_key(interface_mode))
	for slot_def in CONTROL_SLOTS:
		var id := str(slot_def["id"])
		cfg.set_value(SECTION_CONTROLS, "key_" + id, int(key_bindings[id]))
		cfg.set_value(SECTION_CONTROLS, "joy_" + id, int(joy_bindings[id]))
	cfg.set_value(SECTION_TOUCH, KEY_TOUCH_BUTTON_SIZE, touch_button_size)
	cfg.set_value(SECTION_TOUCH, KEY_TOUCH_OPACITY, touch_opacity)
	cfg.set_value(SECTION_TOUCH, KEY_TOUCH_STICK_MODE, TouchLayout.STICK_MODE_NAMES.find_key(touch_stick_mode))
	cfg.set_value(SECTION_TOUCH, KEY_TOUCH_STYLE, touch_style)
	var piece_ids := TouchLayout.editable_piece_ids()
	for aspect_name in ScreenMode.NAMES.keys():
		var safe_aspect := str(aspect_name).replace(":", "_")
		var t_map: Dictionary = touch_offsets.get(aspect_name, {})
		var s_map: Dictionary = touch_piece_sizes.get(aspect_name, {})
		for piece_id in piece_ids:
			var off: Vector2i = t_map.get(piece_id, Vector2i.ZERO)
			cfg.set_value(SECTION_TOUCH, "offset_%s_%s" % [safe_aspect, piece_id], off)
			var psz: int = int(s_map.get(piece_id, TouchLayout.DEFAULT_PIECE_SIZE))
			cfg.set_value(SECTION_TOUCH, "size_%s_%s" % [safe_aspect, piece_id], TouchLayout.sanitize_piece_size(psz))
		var l_map: Dictionary = hud_offsets.get(aspect_name, {})
		for layout_name in HudLayout.NAMES:
			var g_map: Dictionary = l_map.get(layout_name, {})
			for group_id in HudLayout.HUD_GROUPS:
				var hoff: Vector2i = g_map.get(group_id, Vector2i.ZERO)
				cfg.set_value(SECTION_HUD_OFFSETS, "offset_%s_%s_%s" % [safe_aspect, layout_name, group_id], hoff)
	return cfg.save(path) == OK


## Asigna una tecla física a slot_id; si otra acción la usaba, se intercambian.
func rebind_key(slot_id: String, physical_keycode: int) -> bool:
	if not key_bindings.has(slot_id) or physical_keycode <= 0 or physical_keycode == KEY_ESCAPE:
		return false
	var old_code := int(key_bindings[slot_id])
	if old_code == physical_keycode:
		return true
	for other_id in key_bindings.keys():
		if str(other_id) != slot_id and int(key_bindings[other_id]) == physical_keycode:
			key_bindings[other_id] = old_code
			break
	key_bindings[slot_id] = physical_keycode
	return true


## Asigna un botón de mando a slot_id; si otra acción lo usaba, se intercambian.
func rebind_joy(slot_id: String, button_index: int) -> bool:
	if not joy_bindings.has(slot_id) or button_index < 0:
		return false
	var old_btn := int(joy_bindings[slot_id])
	if old_btn == button_index:
		return true
	for other_id in joy_bindings.keys():
		if str(other_id) != slot_id and int(joy_bindings[other_id]) == button_index:
			joy_bindings[other_id] = old_btn
			break
	joy_bindings[slot_id] = button_index
	return true


## Aplica las teclas y botones configurados al InputMap de Godot.
func apply_controls_to_input_map() -> void:
	for action in CONTROL_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var existing := InputMap.action_get_events(action)
		for ev in existing:
			if ev is InputEventKey or ev is InputEventJoypadButton:
				InputMap.action_erase_event(action, ev)
	for slot_def in CONTROL_SLOTS:
		var id := str(slot_def["id"])
		var action: StringName = slot_def["action"]
		var k_code := int(key_bindings.get(id, KEY_NONE))
		if k_code > 0:
			var kev := InputEventKey.new()
			kev.physical_keycode = k_code as Key
			InputMap.action_add_event(action, kev)
		var j_btn := int(joy_bindings.get(id, JOY_BUTTON_INVALID))
		if j_btn >= 0:
			var jev := InputEventJoypadButton.new()
			jev.button_index = j_btn as JoyButton
			InputMap.action_add_event(action, jev)


## Aplica pantalla, controles y notifica a los suscriptores (HUD, animador, overlay).
func apply_all(window: Window = null, args := PackedStringArray(), is_mobile := false) -> void:
	_active = self
	apply_controls_to_input_map()
	if window != null:
		var effective_aspect := _effective_aspect(args)
		ScreenMode.select(effective_aspect)
		var size := ScreenMode.size_of(effective_aspect)
		ScreenMode.apply_display(window, size, fullscreen, scaling, is_mobile)
	notify_subscribers()


func _effective_aspect(args: PackedStringArray) -> ScreenMode.Aspect:
	var i := args.find(ScreenMode.ARGUMENT)
	if i >= 0:
		var value := args[i + 1] if i + 1 < args.size() else ""
		if ScreenMode.NAMES.has(value):
			return ScreenMode.NAMES[value]
	return aspect


## Nombre corto legible para UiText (solo caracteres presentes en fuente.json).
static func key_display_name(physical_keycode: int) -> String:
	match physical_keycode:
		KEY_UP: return "UP"
		KEY_DOWN: return "DOWN"
		KEY_LEFT: return "LEFT"
		KEY_RIGHT: return "RIGHT"
		KEY_SPACE: return "SPACE"
		KEY_ENTER, KEY_KP_ENTER: return "ENTER"
		KEY_SHIFT: return "SHIFT"
		KEY_CTRL: return "CTRL"
		KEY_ALT: return "ALT"
		KEY_TAB: return "TAB"
		KEY_BACKSPACE: return "BACK"
		KEY_CAPSLOCK: return "CAPS"
		_:
			var raw := OS.get_keycode_string(physical_keycode as Key).to_upper()
			var clean := _sanitize_ui_text(raw)
			return clean if clean != "" else "KEY %d" % physical_keycode


static func joy_display_name(button_index: int) -> String:
	match button_index:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_BACK: return "BACK"
		JOY_BUTTON_GUIDE: return "GUIDE"
		JOY_BUTTON_START: return "START"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_DPAD_UP: return "UP"
		JOY_BUTTON_DPAD_DOWN: return "DOWN"
		JOY_BUTTON_DPAD_LEFT: return "LEFT"
		JOY_BUTTON_DPAD_RIGHT: return "RIGHT"
		_:
			return "BTN %d" % button_index


static func _sanitize_ui_text(raw: String) -> String:
	var out := ""
	for i in raw.length():
		var ch := raw.substr(i, 1)
		if ch == " " or UiStyle.has_glyph(ch):
			out += ch
	return out.strip_edges()
