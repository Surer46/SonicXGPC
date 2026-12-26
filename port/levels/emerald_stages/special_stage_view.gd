class_name SpecialStageView
extends Node2D
## Vista completa de una fase especial: fondo de estrellas, pistas en perspectiva
## (arriba y abajo) mediante shader y capa de entidades ordenadas por profundidad.
## Lee SpecialStageRun y escucha sus señales; nunca modifica la simulación.

var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
var backdrop: SpecialStageBackdrop = null
var bottom_road: ColorRect = null
var top_road: ColorRect = null
var entities: SpecialStageEntitiesView = null

var _run: SpecialStageRun = null
var _character_id: int = PhysicsConstants.CHARACTER_SONIC
var _road_scroll: float = 0.0
var _bottom_mat: ShaderMaterial = null
var _top_mat: ShaderMaterial = null


func setup(p_run: SpecialStageRun, p_character_id: int, p_view_size: Vector2i) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_disconnect_run()
	_run = p_run
	_character_id = p_character_id
	_road_scroll = 0.0
	view_size = p_view_size
	_ensure_nodes()
	_configure_road_materials()
	backdrop.setup(view_size)
	entities.setup(_run, _character_id, view_size)
	_connect_run()
	set_view_size(view_size)
	sync()


func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	var origin := _compute_origin(view_size)
	var vsize_f := Vector2(float(view_size.x), float(view_size.y))
	if backdrop != null:
		backdrop.set_view_size(view_size)
	if entities != null:
		entities.set_view_size(view_size)
	for road in [bottom_road, top_road]:
		if road != null:
			road.position = Vector2.ZERO
			road.size = vsize_f
	for mat in [_bottom_mat, _top_mat]:
		if mat != null:
			mat.set_shader_parameter("view_size", vsize_f)
			mat.set_shader_parameter("origin", origin)


func step_visual(dt: float) -> void:
	if _run == null:
		return
	if _run.running:
		_road_scroll = fposmod(
			_road_scroll + SpecialStageConstants.MODE7_SCROLL_PER_TICK * dt,
			SpecialStageConstants.MODE7_TEX_HEIGHT
		)
	if backdrop != null:
		backdrop.step_visual(dt)
	if entities != null:
		entities.step_visual(dt)
	sync()


func sync() -> void:
	if _run == null:
		return
	var roads := _run.roads
	_sync_road_material(
		_bottom_mat,
		roads.bottom_fade,
		SpecialStageConstants.ROAD_BOTTOM_BASE_TRANSP,
		roads.bottom_destroying,
		roads.bottom_destroy_timer
	)
	_sync_road_material(
		_top_mat,
		roads.top_fade,
		SpecialStageConstants.ROAD_TOP_BASE_TRANSP,
		roads.top_destroying,
		roads.top_destroy_timer
	)
	if entities != null:
		entities.queue_redraw()


func road_scroll() -> float:
	return _road_scroll


func road_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	if _bottom_mat != null:
		out.append(_bottom_mat)
	if _top_mat != null:
		out.append(_top_mat)
	return out


func _ensure_nodes() -> void:
	if backdrop == null:
		backdrop = SpecialStageBackdrop.new()
		backdrop.name = "Backdrop"
		add_child(backdrop)
	if top_road == null:
		top_road = _create_road_rect("TopRoad")
		_top_mat = top_road.material as ShaderMaterial
		add_child(top_road)
	if bottom_road == null:
		bottom_road = _create_road_rect("BottomRoad")
		_bottom_mat = bottom_road.material as ShaderMaterial
		add_child(bottom_road)
	if entities == null:
		entities = SpecialStageEntitiesView.new()
		entities.name = "Entities"
		add_child(entities)


func _create_road_rect(node_name: String) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = load(SpecialStageConstants.ROAD_SHADER_PATH) as Shader
	rect.material = mat
	return rect


func _configure_road_materials() -> void:
	var stage_idx := _run.stage_number - 1
	var bot_handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_ROAD_BOTTOM, stage_idx, 0)
	var top_handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_ROAD_TOP, stage_idx, 0)
	var bot_tex := SpecialStageAssets.get_texture(bot_handle)
	var top_tex := SpecialStageAssets.get_texture(top_handle)
	var m7_tex := SpecialStageAssets.get_texture(SpecialStageConstants.MODE7_TEX_HANDLE)

	_apply_static_road_params(_bottom_mat, bot_tex, m7_tex, 0.0, SpecialStageConstants.ROAD_BOTTOM_HORIZON_Y)
	_apply_static_road_params(_top_mat, top_tex, m7_tex, 1.0, SpecialStageConstants.ROAD_TOP_HORIZON_Y)


func _apply_static_road_params(
	mat: ShaderMaterial,
	road_tex: Texture2D,
	mode7_tex: Texture2D,
	is_top: float,
	horizon_y: float
) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("road_tex", road_tex)
	mat.set_shader_parameter("mode7_tex", mode7_tex)
	mat.set_shader_parameter("is_top", is_top)
	mat.set_shader_parameter("horizon_y", horizon_y)
	mat.set_shader_parameter("outer_base_hw", SpecialStageConstants.ROAD_OUTER_BASE_HALF_W)
	mat.set_shader_parameter("outer_slope", SpecialStageConstants.ROAD_OUTER_SLOPE)
	mat.set_shader_parameter("inner_slope", SpecialStageConstants.ROAD_INNER_SLOPE)
	mat.set_shader_parameter("mode7_line_center", SpecialStageConstants.MODE7_LINE_CENTER)
	mat.set_shader_parameter("mode7_line_hw", SpecialStageConstants.MODE7_LINE_HALF_W)
	mat.set_shader_parameter("mode7_v_scale", SpecialStageConstants.MODE7_V_SCALE)
	mat.set_shader_parameter("rail_height", SpecialStageConstants.RAIL_HEIGHT)
	mat.set_shader_parameter("rail_inner", SpecialStageConstants.RAIL_INNER_RATIO)
	mat.set_shader_parameter("rail_side", SpecialStageConstants.RAIL_SIDE_SHADE)


func _sync_road_material(
	mat: ShaderMaterial,
	fade: float,
	base_transp: float,
	destroying: bool,
	destroy_timer: float
) -> void:
	if mat == null:
		return
	var r_alpha := clampf(
		(SpecialStageConstants.ROAD_FADE_MAX - (base_transp + fade)) / SpecialStageConstants.ROAD_FADE_MAX,
		0.0,
		1.0
	)
	var m7_alpha := clampf(
		(SpecialStageConstants.ROAD_FADE_MAX - fade) / SpecialStageConstants.ROAD_FADE_MAX,
		0.0,
		1.0
	)
	var w_alpha := 0.0
	if destroying and destroy_timer <= SpecialStageConstants.ROAD_DESTROY_WARNING_TICKS:
		w_alpha = clampf(
			(destroy_timer * SpecialStageConstants.ROAD_WARN_STEP) / SpecialStageConstants.ROAD_FADE_MAX,
			0.0,
			1.0
		)
	mat.set_shader_parameter("road_scroll", _road_scroll)
	mat.set_shader_parameter("road_alpha", r_alpha)
	mat.set_shader_parameter("mode7_alpha", m7_alpha)
	mat.set_shader_parameter("warn_alpha", w_alpha)


func _compute_origin(p_size: Vector2i) -> Vector2:
	return Vector2(
		floorf((float(p_size.x) - SpecialStageConstants.BASE_VIEW_WIDTH) * 0.5),
		floorf((float(p_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	)


func _connect_run() -> void:
	if _run == null:
		return
	if not _run.ring_collected.is_connected(_on_ring_collected):
		_run.ring_collected.connect(_on_ring_collected)
	if not _run.bomb_hit.is_connected(_on_bomb_hit):
		_run.bomb_hit.connect(_on_bomb_hit)


func _disconnect_run() -> void:
	if _run == null:
		return
	if _run.ring_collected.is_connected(_on_ring_collected):
		_run.ring_collected.disconnect(_on_ring_collected)
	if _run.bomb_hit.is_connected(_on_bomb_hit):
		_run.bomb_hit.disconnect(_on_bomb_hit)


func _on_ring_collected(x: float, y: float, _track: int, _total_rings: int) -> void:
	if entities != null:
		entities.spawn_sparkle(x, y)


func _on_bomb_hit(_x: float, _y: float, _track: int, _rings_lost: int, explosions: Array) -> void:
	if entities != null:
		entities.spawn_explosions(explosions)
