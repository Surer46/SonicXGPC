class_name FlightBackdrop
extends Node2D
## Fondo animado de un nivel de vuelo (A93): cielo, estrellas con paralaje,
## objeto cayendo al horizonte con explosiones al hundirse, y capas de mar en
## bucle continuo.
##
## SOLO DIBUJO: usa su propio RandomNumberGenerator (nunca toca la simulación)
## y no nombra ninguna zona (recibe los identificadores de objetos en config).

const FRAME_STEP := 100
const STAR_WRAP_LEFT_X := -10.0
const STAR_SPEED_BASE := 60.0
const STAR_SPEED_Y_DIV := 3.0
const STAR_SPEED_DIV := 8.0

## Ticks hasta tocar el mar (30 s a 60 Hz) y velocidad de hundimiento (ESTIMADO).
const FALL_TOUCH_TICKS := 30 * 60
const SINK_SPEED_PX := 0.25
const EXPLOSION_INTERVAL_TICKS := 8
const EXPLOSION_SPREAD_X := 18
const EXPLOSION_SPREAD_Y := 14

const Z_SKY := -40
const Z_STARS := -30
const Z_FALLING := -20
const Z_SEA := -10
const Z_EXPLOSIONS := -5

var view_size: Vector2i = Vector2i(427, 240)
var tick_count: int = 0

## Nodos expuestos para inspección y pruebas sin acoplar al árbol interno.
var sky_sprites: Array[Sprite2D] = []
var star_entries: Array[Dictionary] = []
var sea_layers: Array[Dictionary] = []
var falling_sprite: Sprite2D = null
var falling_pos: Vector2 = Vector2.ZERO
var falling_state: String = "falling" # "falling", "sinking", "gone"
var explosions_spawned: int = 0

var _assets: FlightSceneAssets = null
var _rng := RandomNumberGenerator.new()
var _falling_hotspot: Vector2i = Vector2i.ZERO
var _falling_height: int = 0
var _falling_fall_speed: float = 0.0
var _sea_horizon_y: int = 179
var _explosion_frames: Array[Texture2D] = []
var _explosion_hotspots: Array[Vector2i] = []
var _explosion_speed: int = 20
var _explosion_cooldown: int = 0
var _active_explosions: Array[Dictionary] = []


## Construye el fondo a partir de assets y config:
##   sky_handle: int
##   star_specs: [{handle: int, speed_bias: float}]
##   sea_specs: [{handle: int, speed: float, src_x: int, src_y: int, width: int, height: int, dest_y: int}]
##   falling_handle: int, falling_right_margin: int, falling_start_y: float
##   explosion_handle: int
func setup(p_assets: FlightSceneAssets, p_config: Dictionary, p_view_size: Vector2i, p_seed: int = 93) -> bool:
	if p_assets == null or not p_assets.is_valid():
		return false
	_assets = p_assets
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else Vector2i(427, 240)
	tick_count = 0
	explosions_spawned = 0
	_rng = RandomNumberGenerator.new()
	_rng.seed = p_seed

	if not _build_sky(int(p_config.get("sky_handle", -1))):
		return false
	if not _build_stars(p_config.get("star_specs", [])):
		return false
	if not _build_sea(p_config.get("sea_specs", [])):
		return false
	if not _build_falling(p_config):
		return false
	_load_explosion(int(p_config.get("explosion_handle", -1)))
	return true


func _build_sky(sky_handle: int) -> bool:
	var img_id := _assets.object_first_image(sky_handle)
	var tex := _assets.load_image_texture(img_id)
	if tex == null:
		return false
	var w := int(tex.get_size().x)
	if w <= 0:
		return false
	var copies := maxi(1, ceili(float(view_size.x) / float(w)))
	# Coloca el cielo en y = 0 para eliminar la franja negra superior de 13 px
	# del original (en el .mfa y = -41 con hotspot_y = -53 dejaba y = +12).
	for i in copies:
		var sp := _make_sprite("Sky%d" % i, tex, Z_SKY)
		sp.position = Vector2(i * w, 0)
		sky_sprites.append(sp)
	return true


func _build_stars(star_specs: Variant) -> bool:
	if typeof(star_specs) != TYPE_ARRAY:
		return false
	for spec_var in star_specs as Array:
		if typeof(spec_var) != TYPE_DICTIONARY:
			continue
		var spec := spec_var as Dictionary
		var handle := int(spec.get("handle", -1))
		var bias := float(spec.get("speed_bias", 0.0))
		var img_id := _assets.object_first_image(handle)
		var tex := _assets.load_image_texture(img_id)
		if tex == null:
			return false
		var hs := _assets.image_hotspot(img_id)
		var insts := _assets.instances_of(handle)
		for idx in insts.size():
			var inst: Dictionary = insts[idx]
			var sx := float(inst.get("x", 0))
			var sy := float(inst.get("y", 0))
			var speed := (STAR_SPEED_BASE - sy / STAR_SPEED_Y_DIV + bias) / STAR_SPEED_DIV
			var sp := _make_sprite("Star_%d_%d" % [handle, idx], tex, Z_STARS)
			sp.position = Vector2(roundi(sx) - hs.x, roundi(sy) - hs.y)
			star_entries.append({
				"sprite": sp,
				"x": sx,
				"y": sy,
				"speed": speed,
				"hotspot": hs,
			})
	return true


func _build_sea(sea_specs: Variant) -> bool:
	if typeof(sea_specs) != TYPE_ARRAY or (sea_specs as Array).is_empty():
		return false
	_sea_horizon_y = int((sea_specs[0] as Dictionary).get("dest_y", 179))
	for layer_idx in (sea_specs as Array).size():
		var spec: Dictionary = sea_specs[layer_idx]
		var handle := int(spec.get("handle", -1))
		var speed := float(spec.get("speed", 0.0))
		var src_x := int(spec.get("src_x", 0))
		var src_y := int(spec.get("src_y", 0))
		var strip_w := int(spec.get("width", 320))
		var strip_h := int(spec.get("height", 16))
		var dest_y := int(spec.get("dest_y", 179))
		var img_id := _assets.object_first_image(handle)
		var tex := _assets.load_image_texture(img_id)
		if tex == null or strip_w <= 0 or strip_h <= 0:
			return false
		var copies := ceili(float(view_size.x) / float(strip_w)) + 1
		var sprites: Array[Sprite2D] = []
		for c in copies:
			var sp := _make_sprite("Sea_%d_%d" % [layer_idx, c], tex, Z_SEA + layer_idx)
			sp.region_enabled = true
			sp.region_rect = Rect2(src_x, src_y, strip_w, strip_h)
			sp.position = Vector2(c * strip_w, dest_y)
			sprites.append(sp)
		sea_layers.append({
			"sprites": sprites,
			"speed": speed,
			"width": strip_w,
			"height": strip_h,
			"dest_y": dest_y,
			"scroll": 0.0,
		})
	return true


func _build_falling(config: Dictionary) -> bool:
	var handle := int(config.get("falling_handle", -1))
	if handle < 0:
		falling_state = "gone"
		return true
	var img_id := _assets.object_first_image(handle)
	var tex := _assets.load_image_texture(img_id)
	if tex == null:
		return false
	_falling_hotspot = _assets.image_hotspot(img_id)
	_falling_height = int(tex.get_size().y)
	var right_margin := int(config.get("falling_right_margin", 35))
	var start_y := float(config.get("falling_start_y", 34.0))
	falling_pos = Vector2(float(view_size.x - right_margin), start_y)
	var bottom_offset := float(_falling_height - _falling_hotspot.y)
	var touch_center_y := float(_sea_horizon_y) - bottom_offset
	_falling_fall_speed = maxf(0.0, (touch_center_y - start_y) / float(FALL_TOUCH_TICKS))
	falling_state = "falling"
	falling_sprite = _make_sprite("FallingBody", tex, Z_FALLING)
	falling_sprite.position = Vector2(roundi(falling_pos.x) - _falling_hotspot.x, roundi(falling_pos.y) - _falling_hotspot.y)
	return true


func _load_explosion(handle: int) -> void:
	if handle < 0:
		return
	var anim := _assets.object_animation(handle, 0, 0)
	if anim.is_empty():
		return
	_explosion_speed = maxi(1, int(anim.get("speed", 20)))
	for img_id in anim.get("frames", []):
		var tex := _assets.load_image_texture(int(img_id))
		if tex != null:
			_explosion_frames.append(tex)
			_explosion_hotspots.append(_assets.image_hotspot(int(img_id)))


## Avanza un tick (60 Hz) del fondo.
func tick() -> void:
	tick_count += 1
	_step_stars()
	_step_sea()
	_step_falling()
	_step_explosions()


func _step_stars() -> void:
	var wrap_span := float(view_size.x) - STAR_WRAP_LEFT_X
	for entry in star_entries:
		var x := float(entry["x"]) - float(entry["speed"])
		if x < STAR_WRAP_LEFT_X:
			x += wrap_span
		entry["x"] = x
		var hs: Vector2i = entry["hotspot"]
		var sp: Sprite2D = entry["sprite"]
		sp.position = Vector2(roundi(x) - hs.x, roundi(float(entry["y"])) - hs.y)


func _step_sea() -> void:
	for layer in sea_layers:
		var speed := float(layer["speed"])
		if speed == 0.0:
			continue
		var w := int(layer["width"])
		var scroll := fposmod(float(layer["scroll"]) + speed, float(w))
		layer["scroll"] = scroll
		var base_x := -roundi(scroll)
		var dest_y := int(layer["dest_y"])
		var sprites: Array = layer["sprites"]
		for i in sprites.size():
			(sprites[i] as Sprite2D).position = Vector2(base_x + i * w, dest_y)


func _step_falling() -> void:
	if falling_sprite == null or falling_state == "gone":
		return
	var bottom_offset := float(_falling_height - _falling_hotspot.y)
	var touch_center_y := float(_sea_horizon_y) - bottom_offset
	var vanish_center_y := float(_sea_horizon_y) + float(_falling_hotspot.y)

	if falling_state == "falling":
		falling_pos.y += _falling_fall_speed
		if falling_pos.y >= touch_center_y or tick_count >= FALL_TOUCH_TICKS:
			falling_pos.y = maxf(falling_pos.y, touch_center_y)
			falling_state = "sinking"
			_explosion_cooldown = 0
	elif falling_state == "sinking":
		falling_pos.y += SINK_SPEED_PX
		if _explosion_cooldown <= 0:
			_spawn_explosion()
			_explosion_cooldown = EXPLOSION_INTERVAL_TICKS
		else:
			_explosion_cooldown -= 1
		if falling_pos.y >= vanish_center_y:
			falling_state = "gone"
			falling_sprite.visible = false
			return

	falling_sprite.position = Vector2(
		roundi(falling_pos.x) - _falling_hotspot.x,
		roundi(falling_pos.y) - _falling_hotspot.y
	)


func _spawn_explosion() -> void:
	if _explosion_frames.is_empty():
		return
	var dx := _rng.randi_range(-EXPLOSION_SPREAD_X, EXPLOSION_SPREAD_X)
	var dy := _rng.randi_range(-EXPLOSION_SPREAD_Y, EXPLOSION_SPREAD_Y)
	var pos := Vector2(falling_pos.x + float(dx), minf(falling_pos.y + float(dy), float(_sea_horizon_y)))
	var sp := _make_sprite("Explosion%d" % explosions_spawned, _explosion_frames[0], Z_EXPLOSIONS)
	var hs := _explosion_hotspots[0]
	sp.position = Vector2(roundi(pos.x) - hs.x, roundi(pos.y) - hs.y)
	_active_explosions.append({
		"sprite": sp,
		"pos": pos,
		"frame": 0,
		"accum": 0,
	})
	explosions_spawned += 1


func _step_explosions() -> void:
	if _active_explosions.is_empty():
		return
	var keep: Array[Dictionary] = []
	for ex in _active_explosions:
		var accum := int(ex["accum"]) + _explosion_speed
		var frame := int(ex["frame"])
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame += 1
		var sp: Sprite2D = ex["sprite"]
		if frame >= _explosion_frames.size():
			remove_child(sp)
			sp.free()
			continue
		ex["accum"] = accum
		ex["frame"] = frame
		sp.texture = _explosion_frames[frame]
		var hs := _explosion_hotspots[frame]
		var pos: Vector2 = ex["pos"]
		sp.position = Vector2(roundi(pos.x) - hs.x, roundi(pos.y) - hs.y)
		keep.append(ex)
	_active_explosions = keep


## Comprueba si cielo + mar cubren todo el rectángulo [0, view_size) sin huecos.
## Devuelve "" si está cubierto, o un mensaje indicando el primer hueco hallado.
func check_coverage() -> String:
	# 1. Cielo cubre x in [0, view_size.x) e y in [0, _sea_horizon_y).
	var sky_min_x := 999999
	var sky_max_x := -999999
	var sky_min_y := 999999
	var sky_max_y := -999999
	for sp in sky_sprites:
		if not sp.visible or sp.texture == null:
			continue
		var sx := int(sp.position.x)
		var sy := int(sp.position.y)
		var sz := Vector2i(sp.texture.get_size())
		sky_min_x = mini(sky_min_x, sx)
		sky_max_x = maxi(sky_max_x, sx + sz.x)
		sky_min_y = mini(sky_min_y, sy)
		sky_max_y = maxi(sky_max_y, sy + sz.y)
	if sky_min_x > 0 or sky_max_x < view_size.x or sky_min_y > 0 or sky_max_y < _sea_horizon_y:
		return "cielo no cubre [0..%d, 0..%d): (%d..%d, %d..%d)" % [
			view_size.x, _sea_horizon_y, sky_min_x, sky_max_x, sky_min_y, sky_max_y
		]

	# 2. Capas del mar cubren x in [0, view_size.x) sin huecos entre copias y
	#    en y desde _sea_horizon_y hasta view_size.y sin huecos verticales.
	var covered_y := _sea_horizon_y
	for idx in sea_layers.size():
		var layer := sea_layers[idx]
		var dest_y := int(layer["dest_y"])
		var h := int(layer["height"])
		if dest_y > covered_y:
			return "hueco vertical en mar antes de capa %d: covered_y=%d dest_y=%d" % [idx, covered_y, dest_y]
		var w := int(layer["width"])
		var intervals: Array[Vector2i] = []
		for sp_var in layer["sprites"]:
			var sp := sp_var as Sprite2D
			intervals.append(Vector2i(int(sp.position.x), int(sp.position.x) + w))
		intervals.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		var cur_x := 0
		for seg in intervals:
			if seg.y <= 0:
				continue
			if seg.x > cur_x:
				return "hueco horizontal en mar capa %d: cur_x=%d seg=%s" % [idx, cur_x, str(seg)]
			cur_x = maxi(cur_x, seg.y)
			if cur_x >= view_size.x:
				break
		if cur_x < view_size.x:
			return "mar capa %d no llega al borde derecho: cur_x=%d view_x=%d" % [idx, cur_x, view_size.x]
		covered_y = maxi(covered_y, dest_y + h)

	if covered_y < view_size.y:
		return "mar no llega al borde inferior: covered_y=%d view_y=%d" % [covered_y, view_size.y]
	return ""


func _make_sprite(node_name: String, tex: Texture2D, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	sp.z_index = z
	add_child(sp)
	return sp
