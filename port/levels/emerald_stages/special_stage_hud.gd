class_name SpecialStageHud
extends CanvasLayer
## HUD de la fase especial: presentación (SpecialStageCard) y marcador
## intercambiable por estilo (hud/special_stage_hud_demo.gd y
## hud/special_stage_hud_classic.gd), anclados a los bordes de la zona segura.
## Solo lectura de SpecialStageRun; nunca modifica la simulación.

const DEFAULT_STYLE: StringName = &"demo"
const _STYLES := {
	&"demo": preload("res://levels/emerald_stages/hud/special_stage_hud_demo.gd"),
	&"classic": preload("res://levels/emerald_stages/hud/special_stage_hud_classic.gd"),
}

@export var style: StringName = DEFAULT_STYLE:
	set(value):
		var resolved := value if _STYLES.has(value) else DEFAULT_STYLE
		if resolved == style:
			return
		style = resolved
		_apply_active_drawer()
		if _run != null and _root != null:
			_active_drawer().layout(view_size, _safe_rect, _run)
			sync()

var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _run: SpecialStageRun = null
var _results: SpecialStageResults = null
var _safe_rect := Rect2i()

var _root: Node2D = null
var _drawers: Dictionary = {}
var _card: SpecialStageCard = null


func _init() -> void:
	name = "SpecialStageHud"
	layer = SpecialStageConstants.HUD_LAYER


func setup(
	p_run: SpecialStageRun,
	p_results: SpecialStageResults,
	p_view_size: Vector2i
) -> void:
	_run = p_run
	_results = p_results
	view_size = p_view_size
	_ensure_nodes()
	for drawer: RefCounted in _drawers.values():
		drawer.reset()
	style = UserSettings.hud_theme_name(UserSettings.active().hud_special)
	UserSettings.subscribe(self, _apply_settings_from_user)
	_apply_active_drawer()
	set_view_size(view_size)
	sync()


func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	_safe_rect = ScreenMode.safe_rect(view_size)
	for drawer: RefCounted in _drawers.values():
		drawer.layout(view_size, _safe_rect, _run)
	_update_card()


func sync() -> void:
	if _run == null or _root == null:
		return
	var hide_all := _results != null and _results.active
	_active_drawer().sync(_run, hide_all, view_size, _safe_rect)
	_update_card()


func is_card_visible() -> bool:
	return _card != null and _card.visible


func rings_counter_rect() -> Rect2:
	return _active_drawer().rings_counter_rect() if not _drawers.is_empty() else Rect2()


func time_counter_rect() -> Rect2:
	return _active_drawer().time_counter_rect() if not _drawers.is_empty() else Rect2()


func card_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	return out if _card == null else _card.rects()


func _ensure_nodes() -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "HudRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	_drawers.clear()
	for style_id: StringName in _STYLES:
		var drawer: RefCounted = (_STYLES[style_id] as GDScript).new()
		drawer.setup(_root)
		_drawers[style_id] = drawer

	_card = SpecialStageCard.new()
	_root.add_child(_card)


func _active_drawer() -> RefCounted:
	return _drawers.get(style, _drawers[DEFAULT_STYLE])


func _apply_active_drawer() -> void:
	for style_id: StringName in _drawers:
		_drawers[style_id].set_active(style_id == style)


func _apply_settings_from_user() -> void:
	style = UserSettings.hud_theme_name(UserSettings.active().hud_special)


func _update_card() -> void:
	if _card == null or _run == null:
		return
	_card.view_size = view_size
	_card.apply_tick(_run.roads.start_fade_ticks)
