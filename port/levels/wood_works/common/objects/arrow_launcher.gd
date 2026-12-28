extends ZoneObject
## Emisores de flechas (`arrowrightspawn`, `arrowrightspawn 2`), sus máscaras
## (`arrowrightmask`, `arrowleftmask`) y proyectiles (`arrowright`, `arrowleft`)
## de Wood Works (A446; guía §5; A1 #125-#165; A2 #98-#138).
##
## Cada emisor toma su máscara pareada del layout para:
## 1) dibujar las flechas detrás de la máscara (#130 `code=58`), y
## 2) suprimir el daño mientras la flecha solapa su máscara (#136 / #153).
## Cada flecha hereda de `LevelObject` (con `x`, `y` en el centro de su caja
## 32 x 6) para actuar como plataforma atravesable por abajo (`Q15`) al clavarse.

const TRIGGER_TYPES: Array[String] = []
const SPAWN_RIGHT := "arrowrightspawn"
const SPAWN_LEFT := "arrowrightspawn 2"
const MASK_RIGHT := "arrowrightmask"
const MASK_LEFT := "arrowleftmask"


class Arrow:
	extends LevelObject
	## Dirección horizontal: +1 (`arrowright`) o -1 (`arrowleft`).
	var dir := 1
	var serial := 0
	var emerge_ticks := 0       # AltVal A (flag 3 off)
	var wait_ticks := 0         # AltVal B (flag 3 on)
	var stuck_ticks := 0        # AltVal F (flag 2 on)
	var d_tenths := 0           # AltVal D en décimas de px
	var fall_speed_tenths := 0  # AltVal E en décimas de px/tick
	var emerged := false        # flag 3
	var flying := false         # flag 1
	var stuck := false          # flag 2
	var falling := false        # flag 0
	var _land_sounded := false

	func setup(p_dir: int, p_serial: int, hot_x: int, hot_y: int) -> void:
		dir = p_dir
		serial = p_serial
		width_pixels = C.ARROW_HALF_W
		x = hot_x + _hot_dx()
		y = hot_y + _hot_dy()
		spawn_x = x
		spawn_y = y

	func _hot_dx() -> int:
		var hot_x := C.ARROW_HOT_RIGHT_X if dir > 0 else C.ARROW_HOT_LEFT_X
		return C.ARROW_HALF_W - hot_x

	func _hot_dy() -> int:
		return C.ARROW_HALF_H - C.ARROW_HOT_Y

	func hotspot_x() -> int:
		return x - _hot_dx()

	func hotspot_y() -> int:
		return y - _hot_dy()

	func rect() -> Rect2i:
		return Rect2i(x - C.ARROW_HALF_W, y - C.ARROW_HALF_H, C.ARROW_WIDTH, C.ARROW_HEIGHT)

	func tip_x() -> int:
		return x + C.ARROW_HALF_W - 1 if dir > 0 else x - C.ARROW_HALF_W

	func handle() -> int:
		return C.ARROW_HANDLE_RIGHT if dir > 0 else C.ARROW_HANDLE_LEFT

	func step_arrow(level: Level, launcher: ZoneObject, mask_rect: Rect2i) -> bool:
		if not emerged:
			emerge_ticks += 1
			x += dir
		if emerge_ticks > C.ARROW_EMERGE_TICKS:
			emerged = true
		if emerged:
			wait_ticks += 1
		if wait_ticks > C.ARROW_WAIT_TICKS:
			flying = true
		if wait_ticks > C.ARROW_WAIT_TICKS and not stuck:
			_hurt_players(level, mask_rect)
		if flying and not stuck:
			_fly(level)
		if not stuck and _hits_terrain(level):
			stuck = true
		if stuck:
			_step_stuck(level, launcher)
		return not _should_despawn(level)

	func _hurt_players(level: Level, mask_rect: Rect2i) -> void:
		var my_rect := rect()
		if mask_rect.size.x > 0 and my_rect.intersects(mask_rect):
			return
		for p: Player in level.players:
			if TouchResponse.player_box(p).intersects(my_rect):
				PlayerHealth.touch_chk_hurt(p, x, level)

	func _fly(level: Level) -> void:
		var underwater := level.water_level != null and hotspot_y() >= level.water_level.level_y
		var steps := C.ARROW_SPEED_WATER if underwater else C.ARROW_SPEED_AIR
		for _i in steps:
			if _hits_terrain(level):
				break
			x += dir

	func _step_stuck(level: Level, launcher: ZoneObject) -> void:
		if not _land_sounded:
			_land_sounded = true
			launcher.request_sound(level, C.ARROW_SOUND_LAND)
			d_tenths = hotspot_y() * C.ARROW_FALL_TENTHS_SCALE
		stuck_ticks += 1
		@warning_ignore("integer_division")
		y = (d_tenths / C.ARROW_FALL_TENTHS_SCALE) + _hot_dy()
		if stuck_ticks > C.ARROW_STUCK_TICKS:
			if fall_speed_tenths < C.ARROW_FALL_MAX_TENTHS:
				fall_speed_tenths += C.ARROW_FALL_ACCEL_TENTHS
				falling = true
			d_tenths += fall_speed_tenths
		for p: Player in level.players:
			SolidObject.top_solid(self, p, C.ARROW_HALF_W, C.ARROW_HALF_H, C.ARROW_HALF_H)

	func _hits_terrain(level: Level) -> bool:
		var map := level.collision_map
		if map == null:
			return false
		var tx := tip_x()
		for dy: int in [-2, 0, 2]:
			if _solid_at(map, tx, y + dy):
				return true
		return false

	static func _solid_at(map: LevelCollisionMap, px: int, py: int) -> bool:
		var t := map.get_cell_at(LevelCollisionMap.Layer.A, px, py)
		if t == null or not t.is_solid_all_sides():
			return false
		var rx := px & C.TILE_MASK
		var ry := py & C.TILE_MASK
		var w := t.width_at(ry)
		if w > 0 and rx >= C.TILE_SIZE - w:
			return true
		if w < 0 and rx < -w:
			return true
		var h := t.height_at(rx)
		if h > 0 and ry >= C.TILE_SIZE - h:
			return true
		if h < 0 and ry < -h:
			return true
		return false

	func _should_despawn(level: Level) -> bool:
		if level.camera == null:
			return false
		var hy := hotspot_y()
		var top := level.camera.view_y()
		var bottom := top + level.camera.screen_size().y
		if hy < top - C.ARROW_DESPAWN_TOP_MARGIN:
			return true
		return stuck_ticks > C.ARROW_STUCK_TICKS and hy > bottom + C.ARROW_DESPAWN_BOTTOM_MARGIN

	func release_players(level: Level) -> void:
		for p: Player in level.players:
			if is_standing(p):
				if p.standing_on == self:
					p.on_object = false
					p.standing_on = null
					p.grounded = false
				set_standing(p, false)


var dir := 1
var mask_id := -1
var mask_x := 0
var mask_y := 0
var counter := 0
var arrows: Array[Arrow] = []
var _serial := 0


static func claim(inert: Array, _params: Dictionary) -> Array:
	var spawners: Array[Dictionary] = []
	var masks: Array[Dictionary] = []
	var keep: Array = []
	for e: Dictionary in inert:
		var name := str(e["object"])
		if name == SPAWN_RIGHT or name == SPAWN_LEFT:
			spawners.append(e)
		elif name == MASK_RIGHT or name == MASK_LEFT:
			masks.append(e)
		else:
			keep.append(e)
	inert.assign(keep)
	var used_masks := {}
	var out: Array = []
	for e: Dictionary in spawners:
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = str(e["object"])
		o.kind = str(e.get("kind", "active"))
		o.dir = 1 if o.object_name == SPAWN_RIGHT else -1
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		o._pair_mask(masks, used_masks)
		o.reset_spawn()
		out.append(o)
	return out


func _pair_mask(masks: Array[Dictionary], used: Dictionary) -> void:
	var want := MASK_RIGHT if dir > 0 else MASK_LEFT
	var best_idx := -1
	var best_dist := C.ARROW_MASK_PAIR_RADIUS * C.ARROW_MASK_PAIR_RADIUS
	for i in masks.size():
		if used.has(i) or str(masks[i]["object"]) != want:
			continue
		var dx := int(masks[i]["x"]) - spawn_x
		var dy := int(masks[i]["y"]) - spawn_y
		var d2 := dx * dx + dy * dy
		if d2 <= best_dist:
			best_dist = d2
			best_idx = i
	if best_idx >= 0:
		used[best_idx] = true
		mask_id = int(masks[best_idx]["id"])
		mask_x = int(masks[best_idx]["x"])
		mask_y = int(masks[best_idx]["y"])


func mask_rect() -> Rect2i:
	if mask_id < 0:
		return Rect2i()
	return Rect2i(mask_x, mask_y, C.ARROW_MASK_WIDTH, C.ARROW_MASK_HEIGHT)


func layout_ids() -> Array:
	return [id, mask_id] if mask_id >= 0 else [id]


func extra_handles() -> Array:
	return [C.ARROW_HANDLE_RIGHT if dir > 0 else C.ARROW_HANDLE_LEFT]


func visible_parts() -> Array:
	var base := get_instance_id()
	var out: Array = []
	# #130: flechas al fondo, detrás de la máscara.
	for arrow: Arrow in arrows:
		out.append({
			"key": "arrow_%d_%d" % [base, arrow.serial],
			"handle": arrow.handle(),
			"layer": C.ARROW_LAYER,
			"x": arrow.hotspot_x(),
			"y": arrow.hotspot_y(),
			"shown": active,
		})
	out.append({"key": base, "id": id, "x": x, "y": y, "shown": active})
	if mask_id >= 0:
		out.append({
			"key": "arrowmask_%d" % base,
			"id": mask_id,
			"x": mask_x,
			"y": mask_y,
			"shown": active,
			"front": true,
		})
	return out


func reset_spawn() -> void:
	super.reset_spawn()
	counter = C.ARROW_SPAWN_INIT
	arrows.clear()
	_serial = 0


func step(level: Node) -> void:
	if not active:
		return
	var lv := level as Level
	if loaded:
		if _player_in_range(lv):
			counter += 1
		if counter > C.ARROW_SPAWN_PERIOD:
			counter = 0
			request_sound(lv, C.ARROW_SOUND_LAUNCH)
			var arrow := Arrow.new()
			_serial += 1
			arrow.setup(dir, _serial, x - dir * C.ARROW_SPAWN_OFFSET_X, y)
			arrows.append(arrow)
	if arrows.is_empty():
		return
	var mrect := mask_rect()
	var i := arrows.size() - 1
	while i >= 0:
		var arrow: Arrow = arrows[i]
		if not arrow.step_arrow(lv, self, mrect):
			arrow.release_players(lv)
			arrows.remove_at(i)
		i -= 1


func _player_in_range(level: Level) -> bool:
	for p: Player in level.players:
		if p.dead:
			continue
		var px := p.pixel_x()
		var py := p.pixel_y()
		if x > px - C.ARROW_SPAWN_RANGE_X and x < px + C.ARROW_SPAWN_RANGE_X \
				and y > py - C.ARROW_SPAWN_RANGE_Y and y < py + C.ARROW_SPAWN_RANGE_Y:
			return true
	return false
