class_name BoostBurst
extends Node2D
## Estallido (Sunburst) y destello de pantalla del Boost de la demo de 2007 (A634).
## SOLO DIBUJO: no modifica la simulación ni el azar del nivel.
##
## Secuencia tras nacer (driven por tick(), se congela en pausa):
## 1. Sunburst fijo en el punto del mundo donde nació Sonic: 5 imágenes, 1 por tick.
## 2. Al acabar el estallido: un solo destello de pantalla completo (cualquier ancho),
##    fijo en pantalla, por debajo del HUD (10) y los controles táctiles (15),
##    5 pasos a velocidad Fusion 66 con grises 255, 188, 123, 58 y 0.
## Todo con mezcla aditiva (BlendTable.shared_add_material()). Se libera al terminar.

const SUNBURST_DIR := "res://assets/boost/"
const SUNBURST_COUNT := 5
const SUNBURST_HOTSPOT := Vector2(-180, -140)
const STAR_COUNT := 4
const STAR_HOTSPOT := Vector2(-14, -14)
const STAR_SPEED := 43

## Velocidad Fusion del destello (100 = 1 paso por tick, misma fórmula que _steps).
const FLASH_SPEED := 66
## Grises de los 5 pasos del destello de la demo de 2007.
const FLASH_GRAYS: Array[int] = [255, 188, 123, 58, 0]
## Por debajo de LevelHud.HUD_LAYER (10) y TouchControls.TOUCH_LAYER (15).
const FLASH_LAYER := 9

static var _sunburst_textures: Array[Texture2D] = []
static var _star_textures: Array[Texture2D] = []

var owner_id := 0
var _world_pos := Vector2.ZERO
var _z := 0
var _sunburst_age := 0
var _flash_age := 0
var _flash_started := false
var _finished := false

var _sprite: Sprite2D = null
var _flash_layer: CanvasLayer = null
var _flash_rect: ColorRect = null


## Precarga las texturas del estallido y las estrellas grandes (evita tirones).
static func preload_textures() -> void:
	sunburst_textures()
	star_textures()


## Texturas del estallido Sunburst (sunburst_0..4.png), cacheadas.
static func sunburst_textures() -> Array[Texture2D]:
	if _sunburst_textures.size() == SUNBURST_COUNT:
		return _sunburst_textures
	_sunburst_textures.clear()
	for i in SUNBURST_COUNT:
		var path := "%ssunburst_%d.png" % [SUNBURST_DIR, i]
		var tex := _load_texture(path)
		if tex != null:
			_sunburst_textures.append(tex)
	return _sunburst_textures


## Texturas de las estrellas grandes (star_0..3.png), cacheadas.
static func star_textures() -> Array[Texture2D]:
	if _star_textures.size() == STAR_COUNT:
		return _star_textures
	_star_textures.clear()
	for i in STAR_COUNT:
		var path := "%sstar_%d.png" % [SUNBURST_DIR, i]
		var tex := _load_texture(path)
		if tex != null:
			_star_textures.append(tex)
	return _star_textures


static func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path) as Texture2D
		if res != null:
			return res
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	push_error("BoostBurst: no se pudo cargar %s" % path)
	return null


## Misma fórmula de avance por velocidad Fusion que PlayerEffects._steps().
static func steps_for(speed: int, ticks: int) -> int:
	return clampi(speed, 0, PlayerAnimator.SPEED_MAX) * ticks / PlayerAnimator.FRAME_STEP


## Crea un Sprite2D para una estrella grande del Boost (mezcla aditiva, sin añadir al árbol).
static func make_star_sprite(z: int) -> Sprite2D:
	var texs := star_textures()
	if texs.is_empty():
		return null
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.material = BlendTable.shared_add_material()
	sp.z_index = z
	sp.texture = texs[0]
	sp.offset = STAR_HOTSPOT
	sp.visible = false
	return sp


## Actualiza el cuadro de la estrella grande según age (1 en el primer tick).
## Devuelve false cuando completó una vuelta y debe liberarse.
static func step_star_sprite(sprite: Sprite2D, age: int) -> bool:
	var texs := star_textures()
	var step := steps_for(STAR_SPEED, age - 1)
	if step >= texs.size():
		return false
	sprite.texture = texs[step]
	sprite.offset = STAR_HOTSPOT
	return true


## Inicializa el estallido en el punto del mundo indicado.
func setup(p_owner_id: int, world_pos: Vector2i, z: int) -> void:
	owner_id = p_owner_id
	_world_pos = Vector2(world_pos)
	_z = z
	_sunburst_age = 0
	_flash_age = 0
	_flash_started = false
	_finished = false
	var texs := sunburst_textures()
	if texs.is_empty():
		_finished = true
		return
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.material = BlendTable.shared_add_material()
	_sprite.z_index = _z
	_sprite.position = _world_pos
	_sprite.offset = SUNBURST_HOTSPOT
	_sprite.texture = texs[0]
	_sprite.visible = false
	add_child(_sprite)


## Avanza un tick de la secuencia. Devuelve false cuando terminó y puede liberarse.
func tick(near_rect: Rect2i, culling: bool, screen_size: Vector2i = Vector2i.ZERO) -> bool:
	if _finished:
		return false
	if not _flash_started:
		_sunburst_age += 1
		var texs := sunburst_textures()
		if _sunburst_age <= texs.size():
			_sprite.texture = texs[_sunburst_age - 1]
			_sprite.position = _world_pos
			_sprite.offset = SUNBURST_HOTSPOT
			if not culling:
				_sprite.visible = true
			else:
				var sz := _sprite.texture.get_size()
				var reach := int(maxf(sz.x, sz.y))
				_sprite.visible = near_rect.grow(reach).has_point(Vector2i(_world_pos))
			return true
		_release_sprite()
		_start_flash(screen_size)
		return _step_flash(screen_size)
	return _step_flash(screen_size)


func _start_flash(screen_size: Vector2i) -> void:
	if _flash_started:
		return
	_flash_started = true
	_flash_age = 0
	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "BoostFlashLayer"
	_flash_layer.layer = FLASH_LAYER
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.name = "BoostFlash"
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.material = BlendTable.shared_add_material()
	_flash_layer.add_child(_flash_rect)
	_fit_flash_rect(screen_size)


func _step_flash(screen_size: Vector2i) -> bool:
	_flash_age += 1
	var step := steps_for(FLASH_SPEED, _flash_age - 1)
	if step >= FLASH_GRAYS.size():
		_release_flash()
		_finished = true
		return false
	var g := float(FLASH_GRAYS[step]) / 255.0
	_flash_rect.color = Color(g, g, g, 1.0)
	_fit_flash_rect(screen_size)
	return true


func _fit_flash_rect(screen_size: Vector2i) -> void:
	if _flash_rect == null:
		return
	if is_inside_tree():
		_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif screen_size.x > 0 and screen_size.y > 0:
		_flash_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_flash_rect.position = Vector2.ZERO
		_flash_rect.size = Vector2(screen_size)


func is_finished() -> bool:
	return _finished


func is_sunburst_active() -> bool:
	return _sprite != null and is_instance_valid(_sprite)


func is_flash_active() -> bool:
	return _flash_rect != null and is_instance_valid(_flash_rect)


func sunburst_sprite() -> Sprite2D:
	return _sprite


func flash_layer() -> CanvasLayer:
	return _flash_layer


func flash_rect() -> ColorRect:
	return _flash_rect


func flash_gray() -> int:
	if not is_flash_active():
		return -1
	var step := steps_for(FLASH_SPEED, _flash_age - 1)
	if step < 0 or step >= FLASH_GRAYS.size():
		return -1
	return FLASH_GRAYS[step]


func sunburst_frame() -> int:
	if not is_sunburst_active():
		return -1
	return _sunburst_age - 1


func _release_sprite() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		if _sprite.get_parent() == self:
			remove_child(_sprite)
		_sprite.free()
	_sprite = null


func _release_flash() -> void:
	if _flash_rect != null and is_instance_valid(_flash_rect):
		if _flash_rect.get_parent() != null:
			_flash_rect.get_parent().remove_child(_flash_rect)
		_flash_rect.free()
	_flash_rect = null
	if _flash_layer != null and is_instance_valid(_flash_layer):
		if _flash_layer.get_parent() == self:
			remove_child(_flash_layer)
		_flash_layer.free()
	_flash_layer = null


func _exit_tree() -> void:
	_release_sprite()
	_release_flash()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _sprite != null and is_instance_valid(_sprite):
			_sprite.free()
			_sprite = null
		if _flash_rect != null and is_instance_valid(_flash_rect):
			_flash_rect.free()
			_flash_rect = null
		if _flash_layer != null and is_instance_valid(_flash_layer):
			_flash_layer.free()
			_flash_layer = null
