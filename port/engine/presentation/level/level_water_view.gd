class_name LevelWaterView
extends Node2D
## El agua a la vista (A479): el tinte que resta color a lo que queda debajo del
## nivel y la superficie animada que suma sobre él.
##
## SOLO DIBUJO: lee level.water_level y la cámara y no escribe en ellos. En el
## original son dos objetos del layout ('General_Water' y
## 'General_Water_Horizon') que los eventos pegan a la cámara en cada tick
## (Peak Panic 1 #1983-#1984, Wood Works 1 #1963); de ellos salen las imágenes,
## la animación y la capa.
##
## Dos nodos por acto, sin crear nada por tick. El tinte es un Polygon2D y no un
## ColorRect: HdLayer toma los ColorRect de pantalla completa por fundidos.

const BODY_NAME := "General_Water"
const SURFACE_NAME := "General_Water_Horizon"
## La superficie avanza a saltos de este ancho: X = borde - (borde mod 32).
const SURFACE_SNAP := 32

var tint: Polygon2D = null
var surface: Sprite2D = null

var _level: Level = null
var _anim: PlayerAnimationData.Direction = null
var _frame := 0
var _accumulator := 0
## Vista para la que están medidos el tinte y la superficie.
var _view := Vector2i.ZERO


## Arma los dos nodos. false si el acto no tiene agua (no crea nada) o si faltan
## sus datos (con aviso).
func setup(level: Level) -> bool:
	if level == null or level.water_level == null:
		return false
	var data: Variant = LevelDataCache.get_json(level.layout_path)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var body_entry := {}
	var surface_entry := {}
	for e: Dictionary in data.get("objects", []):
		match str(e.get("object", "")):
			BODY_NAME:
				body_entry = e
			SURFACE_NAME:
				surface_entry = e
	if body_entry.is_empty() or surface_entry.is_empty():
		push_warning("LevelWaterView: el layout no trae los objetos del agua: %s" % level.layout_path)
		return false
	var assets_dir := LevelDecor.images_source_of(level.layout_path)
	var body_tex := LevelDecor.load_shared_texture(int(body_entry["image"]), assets_dir)
	var anims := PlayerAnimationData.for_object(int(surface_entry["object_handle"]),
			assets_dir.path_join("animations.json"), ZoneRules.manifest_of(assets_dir))
	if body_tex == null or anims == null:
		push_warning("LevelWaterView: faltan las imágenes del agua: %s" % level.layout_path)
		return false
	_level = level
	_anim = anims.get_direction(0, 0)

	tint = Polygon2D.new()
	tint.name = "Tint"
	# El original es un rectángulo liso: basta un píxel de su imagen.
	tint.color = body_tex.get_image().get_pixel(0, 0)
	tint.material = _blend(CanvasItemMaterial.BLEND_MODE_SUB)
	tint.z_index = _layer_z(data, int(body_entry["layer"]))
	add_child(tint)

	surface = Sprite2D.new()
	surface.name = "Surface"
	surface.centered = false
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	surface.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	surface.region_enabled = true
	surface.texture = _anim.textures[0]
	surface.offset = Vector2(-_anim.hotspots[0])
	surface.material = _blend(CanvasItemMaterial.BLEND_MODE_ADD)
	surface.z_index = _layer_z(data, int(surface_entry["layer"]))
	add_child(surface)

	refresh()
	return true


## Un tick de dibujo: avanza la animación de la superficie y recoloca.
func tick() -> void:
	if _level == null:
		return
	_accumulator += clampi(_anim.speed, 0, PlayerAnimator.SPEED_MAX)
	var steps := _accumulator / PlayerAnimator.FRAME_STEP
	_accumulator %= PlayerAnimator.FRAME_STEP
	if steps > 0:
		_frame = (_frame + steps) % _anim.frame_count()
		surface.texture = _anim.textures[_frame]
		surface.offset = Vector2(-_anim.hotspots[_frame])
	refresh()


## Pone los dos nodos donde están ahora la cámara y el agua.
func refresh() -> void:
	if _level == null or _level.water_level == null:
		visible = false
		return
	var camera := _level.camera
	var view := camera.screen_size()
	if view != _view:
		_view = view
		tint.polygon = PackedVector2Array([Vector2.ZERO, Vector2(view.x, 0),
				Vector2(view), Vector2(0, view.y)])
		surface.region_rect = Rect2(0, 0, view.x + SURFACE_SNAP, surface.texture.get_height())
	# Lo que se ve: la cámara dibujada más la sacudida (Camera2D.offset).
	var shake := Vector2i(camera.offset.floor())
	var left := camera.cam_x + shake.x
	var top := camera.view_y() + shake.y
	var bottom := top + view.y
	var level_y := _level.water_level.level_y
	visible = true
	tint.visible = level_y < bottom
	if tint.visible:
		tint.position = Vector2(left, maxi(top, level_y))
	surface.visible = level_y + surface.offset.y < bottom
	if surface.visible:
		surface.position = Vector2(left - posmod(left, SURFACE_SNAP), level_y)


static func _blend(mode: CanvasItemMaterial.BlendMode) -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = mode
	return material


## z_index de la capa index del layout, como la ordena LevelDecor.
static func _layer_z(data: Dictionary, index: int) -> int:
	for l: Dictionary in data.get("layers", []):
		if int(l["index"]) != index:
			continue
		var lname := str(l.get("name", ""))
		var spec: Variant = LevelDecor.LAYER_SPEC.get(lname,
				LevelDecor.DECOR_ONLY_LAYER_SPEC.get(lname))
		if spec != null:
			return int(spec["z"])
	return LevelSpriteLayer.DEFAULT_Z
