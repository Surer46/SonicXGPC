class_name AirBubbler
extends ZoneObject
## Respiradero de burbujas bajo el agua (A491; F12 #2176-#2199).
##
## Emite burbujas pequeñas ("Bubble Small", 1146, solo adorno) cada 60 ticks y
## burbujas grandes respirables ("Bubble Small 2", 1154) cada 240 ticks cuando
## hay un jugador bajo el agua a menos de 300 px en X y 200 px en Y.
##
## La lista de burbujas es fija por respiradero; un respiradero lejos o
## apagado no crea, mueve ni dibuja nada.

const TRIGGER_TYPES: Array[String] = []

## Tamaños y hotspots exactos de "Bubble Small 2" (manifest.json):
## anim 0 (9 imágenes: 1857..1850, 1848) y anim 1 (2 imágenes: 1849, 1848).
const LARGE_ANIM0_SIZES: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(5, 5), Vector2i(8, 8),
	Vector2i(12, 11), Vector2i(15, 14), Vector2i(18, 18),
	Vector2i(22, 21), Vector2i(25, 24), Vector2i(28, 27),
]
const LARGE_ANIM0_HOTS: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(2, 2), Vector2i(4, 3),
	Vector2i(6, 5), Vector2i(7, 6), Vector2i(9, 8),
	Vector2i(11, 10), Vector2i(12, 11), Vector2i(14, 13),
]
const LARGE_ANIM1_SIZE := Vector2i(29, 29)
const LARGE_ANIM1_HOT := Vector2i(14, 14)


class Bubble:
	extends RefCounted
	var active := false
	var base_x := 0
	var x := 0
	var y_sub := 0
	var rise_sub := 0
	var phase := 0
	var phase_step := 0
	var amp := 0.0
	var age := 0
	var anim := 0
	var frame := 0
	var accum := 0


var layer := 1
var _small_timer := 0
var _large_timer := 0
var _small: Array[Bubble] = []
var _large: Array[Bubble] = []
var _has_active_bubbles := false
## Azar propio de dibujo para las burbujas pequeñas (nunca toca la simulación).
var _visual_rng := RandomNumberGenerator.new()


func _init() -> void:
	for i in C.AIR_BUBBLER_MAX_SMALL:
		_small.append(Bubble.new())
	for i in C.AIR_BUBBLER_MAX_LARGE:
		_large.append(Bubble.new())


static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var own: Dictionary = params.get(int(e["id"]), {})
		if str(own.get("behavior", "")) != C.AIR_BUBBLER_BEHAVIOR:
			keep.append(e)
			continue
		var px := int(e["x"])
		var py := int(e["y"])
		# Plantillas fuera del mapa (capa de composición) no se instancian.
		if px < 0 or py < 0:
			keep.append(e)
			continue
		var bub := AirBubbler.new()
		bub.id = int(e["id"])
		bub.object_name = str(e["object"])
		bub.kind = str(e["kind"])
		bub.x = px
		bub.y = py
		bub.spawn_x = px
		bub.spawn_y = py
		bub.layer = int(e.get("layer", 1))
		bub._visual_rng.seed = bub.id + 1
		out.append(bub)
	inert.assign(keep)
	return out


func gone_is_static() -> bool:
	return true


func extra_handles() -> Array:
	return [C.AIR_BUBBLER_HANDLE_SMALL, C.AIR_BUBBLER_HANDLE_LARGE]


func reset_spawn() -> void:
	super.reset_spawn()
	_small_timer = 0
	_large_timer = 0
	for b: Bubble in _small:
		b.active = false
	for b: Bubble in _large:
		b.active = false
	_has_active_bubbles = false


func active_large_count() -> int:
	var n := 0
	for b: Bubble in _large:
		if b.active:
			n += 1
	return n


func active_small_count() -> int:
	var n := 0
	for b: Bubble in _small:
		if b.active:
			n += 1
	return n


func step(level: Node) -> void:
	if not loaded or not active:
		return
	var lv := level as Level
	if lv == null:
		return
	var in_range := _has_underwater_player_in_range(lv)
	if in_range:
		_small_timer += 1
		if _small_timer >= C.AIR_BUBBLER_SMALL_INTERVAL:
			_small_timer = 0
			_spawn_small()
		_large_timer += 1
		if _large_timer >= C.AIR_BUBBLER_LARGE_INTERVAL:
			_large_timer = 0
			_spawn_large(lv)
	if not _has_active_bubbles:
		return
	var surface_y := lv.water_level.level_y + C.AIR_BUBBLER_SURFACE_MARGIN \
			if lv.water_level != null else -1000000
	var any_alive := false
	for b: Bubble in _small:
		if not b.active:
			continue
		if _step_bubble(b, surface_y, false):
			any_alive = true
	for b: Bubble in _large:
		if not b.active:
			continue
		if not _step_bubble(b, surface_y, true):
			continue
		if _try_breathe(lv, b):
			continue
		any_alive = true
	_has_active_bubbles = any_alive


func visible_parts() -> Array:
	if not near_view:
		return []
	var base_key := get_instance_id()
	var parts: Array = [{"key": base_key, "id": id, "x": x, "y": y, "shown": active}]
	if not _has_active_bubbles:
		return parts
	for i in _small.size():
		var b := _small[i]
		if not b.active:
			continue
		parts.append({
			"key": base_key * 100 + i + 1,
			"handle": C.AIR_BUBBLER_HANDLE_SMALL,
			"layer": layer,
			"x": b.x,
			"y": b.y_sub >> C.SUBPIXEL_SHIFT,
			"anim": 0,
			"shown": true,
		})
	for i in _large.size():
		var b := _large[i]
		if not b.active:
			continue
		parts.append({
			"key": base_key * 100 + 50 + i,
			"handle": C.AIR_BUBBLER_HANDLE_LARGE,
			"layer": layer,
			"x": b.x,
			"y": b.y_sub >> C.SUBPIXEL_SHIFT,
			"anim": b.anim,
			"shown": true,
		})
	return parts


func _has_underwater_player_in_range(lv: Level) -> bool:
	for p: Player in lv.players:
		if not is_instance_valid(p) or p.dead or p.gone or not p.underwater:
			continue
		if absi(p.pixel_x() - x) < C.AIR_BUBBLER_RANGE_X \
				and absi(p.pixel_y() - y) < C.AIR_BUBBLER_RANGE_Y:
			return true
	return false


func _spawn_small() -> void:
	for b: Bubble in _small:
		if b.active:
			continue
		b.active = true
		b.base_x = x
		b.x = x
		b.y_sub = y << C.SUBPIXEL_SHIFT
		b.rise_sub = (C.AIR_BUBBLER_SPEED_BASE
				+ _visual_rng.randi_range(0, C.AIR_BUBBLER_SPEED_SPREAD - 1)) * C.AIR_BUBBLER_SPEED_SUBPX
		b.phase = 0
		b.phase_step = C.AIR_BUBBLER_PHASE_STEP_BASE \
				+ _visual_rng.randi_range(0, C.AIR_BUBBLER_PHASE_STEP_SPREAD - 1)
		b.amp = float(C.AIR_BUBBLER_AMP_BASE
				+ _visual_rng.randi_range(0, C.AIR_BUBBLER_AMP_SPREAD - 1))
		b.age = 0
		b.anim = 0
		b.frame = 0
		b.accum = 0
		_has_active_bubbles = true
		return


func _spawn_large(lv: Level) -> void:
	for b: Bubble in _large:
		if b.active:
			continue
		b.active = true
		b.base_x = x
		b.x = x
		b.y_sub = y << C.SUBPIXEL_SHIFT
		b.rise_sub = (C.AIR_BUBBLER_SPEED_BASE
				+ lv.next_random(C.AIR_BUBBLER_SPEED_SPREAD)) * C.AIR_BUBBLER_SPEED_SUBPX
		b.phase = 0
		b.phase_step = C.AIR_BUBBLER_PHASE_STEP_BASE \
				+ lv.next_random(C.AIR_BUBBLER_PHASE_STEP_SPREAD)
		b.amp = float(C.AIR_BUBBLER_AMP_BASE
				+ lv.next_random(C.AIR_BUBBLER_AMP_SPREAD))
		b.age = 0
		b.anim = 0
		b.frame = 0
		b.accum = 0
		_has_active_bubbles = true
		return


func _step_bubble(b: Bubble, surface_y: int, grow: bool) -> bool:
	b.age += 1
	b.y_sub -= b.rise_sub
	var by := b.y_sub >> C.SUBPIXEL_SHIFT
	if by <= surface_y or b.age >= C.AIR_BUBBLER_MAX_LIFE:
		b.active = false
		return false
	b.phase = (b.phase + b.phase_step) % 360
	b.x = b.base_x + int(round(sin(deg_to_rad(float(b.phase))) * b.amp))
	if grow and b.anim == 0:
		b.accum += C.AIR_BUBBLER_GROW_SPEED
		while b.accum >= C.AIR_BUBBLER_FRAME_STEP:
			b.accum -= C.AIR_BUBBLER_FRAME_STEP
			b.frame += 1
			if b.frame >= C.AIR_BUBBLER_GROW_FRAMES:
				b.anim = 1
				b.frame = 0
				b.accum = 0
				break
	return true


func _bubble_rect(b: Bubble) -> Rect2i:
	var by := b.y_sub >> C.SUBPIXEL_SHIFT
	if b.anim == 0:
		var idx := clampi(b.frame, 0, LARGE_ANIM0_SIZES.size() - 1)
		return Rect2i(Vector2i(b.x, by) - LARGE_ANIM0_HOTS[idx], LARGE_ANIM0_SIZES[idx])
	return Rect2i(Vector2i(b.x, by) - LARGE_ANIM1_HOT, LARGE_ANIM1_SIZE)


func _try_breathe(lv: Level, b: Bubble) -> bool:
	var brect := _bubble_rect(b)
	for p: Player in lv.players:
		if not is_instance_valid(p) or not PlayerWater.can_breathe(p):
			continue
		var prect := Rect2i(
			p.pixel_x() - p.width_radius,
			p.pixel_y() - p.height_radius,
			p.width_radius * 2 + 1,
			p.height_radius * 2 + 1)
		if brect.intersects(prect):
			b.active = false
			PlayerWater.breathe(p)
			return true
	return false
