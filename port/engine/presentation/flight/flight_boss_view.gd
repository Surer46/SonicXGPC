class_name FlightBossView
extends Node2D
## Vista del jefe de vuelo, cohetes, humo, explosiones, láser y derrota (A95).
##
## SOLO DIBUJO: lee FlightLevel/FlightBoss y usa su propio RandomNumberGenerator;
## nunca modifica la simulación.

const ANIM_BOSS_IDLE := 0
const ANIM_BOSS_HIT := 12
const FRAME_STEP := 100

const LASER_ALPHA_TRACKING := 0.2
const LASER_ALPHA_WARNING := 0.5
const LASER_ALPHA_ACTIVE := 1.0

const SMOKE_INTERVAL_TICKS := 3
const ROCKET_EXPLOSION_SPREAD_PX := 14.0

const PIECE_GRAVITY := 0.22
const PIECE_EXPLOSION_INTERVAL := 6
const PIECE_DESPAWN_MARGIN := 120.0
const EMERALD_GRAVITY := 0.05
const EMERALD_MAX_VY := 1.5

const Z_LASER := 8
const Z_BOSS := 12
const Z_ROCKETS := 14
const Z_EFFECTS := 18

var level: FlightLevel = null
var boss: FlightBoss = null
var view_size: Vector2i = Vector2i(427, 240)

var boss_sprite: Sprite2D = null
var boss_current_anim: int = ANIM_BOSS_IDLE
var rocket_sprites: Dictionary = {} # id -> Sprite2D
var laser_nodes: Dictionary = {} # id -> {root: Node2D, tiles: Array[Sprite2D], frame: int, accum: int}
var smoke_entries: Array[Dictionary] = []
var explosion_entries: Array[Dictionary] = []
var defeat_piece_entries: Array[Dictionary] = []
var emerald_entry: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _boss_anims: Dictionary = {} # anim_id -> {textures, hotspots, speed, loop}
var _boss_frame: int = 0
var _boss_accum: int = 0
var _rocket_anim: Dictionary = {}
var _smoke_anim: Dictionary = {}
var _explosion_anim: Dictionary = {}
var _laser_anim: Dictionary = {}
var _piece_anims: Array[Dictionary] = []
var _emerald_anim: Dictionary = {}
var _smoke_tick: int = 0
var _piece_explosion_tick: int = 0


## Config esperada:
##   boss_handle: int (728)
##   rocket_handle: int (749)
##   smoke_handle: int (743)
##   explosion_handle: int (765)
##   laser_handle: int (762)
##   debris_handles: Array[int] ([742, 757, 774, 794, 794])
##   emerald_handle: int (740)
func setup(
	p_assets: FlightSceneAssets,
	p_level: FlightLevel,
	p_config: Dictionary,
	p_seed: int = 95
) -> bool:
	if p_assets == null or not p_assets.is_valid() or p_level == null or p_level.boss == null:
		return false
	level = p_level
	boss = p_level.boss
	view_size = p_level.view_size
	_rng = RandomNumberGenerator.new()
	_rng.seed = p_seed

	var boss_handle := int(p_config.get("boss_handle", -1))
	_boss_anims.clear()
	for anim_id in [ANIM_BOSS_IDLE, ANIM_BOSS_HIT]:
		var raw := p_assets.object_animation(boss_handle, anim_id, 0)
		var loaded := _load_raw_anim(p_assets, raw, 100)
		if loaded.is_empty():
			if anim_id == ANIM_BOSS_IDLE:
				return false
			continue
		_boss_anims[anim_id] = loaded

	_rocket_anim = _load_first_anim(p_assets, int(p_config.get("rocket_handle", -1)), 100)
	_smoke_anim = _load_first_anim(p_assets, int(p_config.get("smoke_handle", -1)), 55)
	_explosion_anim = _load_first_anim(p_assets, int(p_config.get("explosion_handle", -1)), 70)
	_laser_anim = _load_first_anim(p_assets, int(p_config.get("laser_handle", -1)), 100)
	_emerald_anim = _load_first_anim(p_assets, int(p_config.get("emerald_handle", -1)), 59)
	if _rocket_anim.is_empty() or _smoke_anim.is_empty() or _explosion_anim.is_empty() \
			or _laser_anim.is_empty() or _emerald_anim.is_empty():
		return false

	_piece_anims.clear()
	for dh in p_config.get("debris_handles", []):
		var pa := _load_first_anim(p_assets, int(dh), 50)
		if pa.is_empty():
			return false
		_piece_anims.append(pa)
	if _piece_anims.is_empty():
		return false

	if boss_sprite == null:
		var idle_tex: Texture2D = (_boss_anims[ANIM_BOSS_IDLE]["textures"] as Array)[0]
		boss_sprite = _make_sprite("BossSprite", idle_tex, Z_BOSS)

	_connect_signals()
	_sync_boss()
	return true


func _load_first_anim(p_assets: FlightSceneAssets, handle: int, default_speed: int) -> Dictionary:
	if handle < 0:
		return {}
	return _load_raw_anim(p_assets, p_assets.object_first_animation(handle), default_speed)


func _load_raw_anim(p_assets: FlightSceneAssets, raw: Dictionary, default_speed: int) -> Dictionary:
	if raw.is_empty():
		return {}
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2i] = []
	for img_id in raw.get("frames", []):
		var tex := p_assets.load_image_texture(int(img_id))
		if tex == null:
			return {}
		textures.append(tex)
		hotspots.append(p_assets.image_hotspot(int(img_id)))
	if textures.is_empty():
		return {}
	return {
		"textures": textures,
		"hotspots": hotspots,
		"speed": maxi(1, int(raw.get("speed", default_speed))),
		"loop": bool(raw.get("loop", true)),
	}


func _connect_signals() -> void:
	if not boss.rocket_spawned.is_connected(_on_rocket_spawned):
		boss.rocket_spawned.connect(_on_rocket_spawned)
	if not boss.rocket_exploded.is_connected(_on_rocket_exploded):
		boss.rocket_exploded.connect(_on_rocket_exploded)
	if not boss.rocket_removed.is_connected(_on_rocket_removed):
		boss.rocket_removed.connect(_on_rocket_removed)
	if not boss.laser_started.is_connected(_on_laser_started):
		boss.laser_started.connect(_on_laser_started)
	if not boss.laser_ended.is_connected(_on_laser_ended):
		boss.laser_ended.connect(_on_laser_ended)
	if not boss.boss_defeated.is_connected(_on_boss_defeated):
		boss.boss_defeated.connect(_on_boss_defeated)
	if not level.level_restarted.is_connected(clear_visuals):
		level.level_restarted.connect(clear_visuals)


func clear_visuals() -> void:
	for id in rocket_sprites.keys():
		var sp: Sprite2D = rocket_sprites[id]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	rocket_sprites.clear()
	for id in laser_nodes.keys():
		var entry: Dictionary = laser_nodes[id]
		var root: Node2D = entry["root"]
		if is_instance_valid(root):
			remove_child(root)
			root.free()
	laser_nodes.clear()
	_free_entries(smoke_entries)
	_free_entries(explosion_entries)
	_free_entries(defeat_piece_entries)
	if not emerald_entry.is_empty():
		var esp: Sprite2D = emerald_entry["sprite"]
		if is_instance_valid(esp):
			remove_child(esp)
			esp.free()
		emerald_entry.clear()
	boss_current_anim = ANIM_BOSS_IDLE
	_boss_frame = 0
	_boss_accum = 0
	_smoke_tick = 0
	_piece_explosion_tick = 0
	_sync_boss()


func _free_entries(arr: Array[Dictionary]) -> void:
	for e in arr:
		var sp: Sprite2D = e["sprite"]
		if is_instance_valid(sp):
			remove_child(sp)
			sp.free()
	arr.clear()


func _on_rocket_spawned(id: int, x_px: float, y_px: float, angle_deg: int) -> void:
	var tex: Texture2D = (_rocket_anim["textures"] as Array)[0]
	var hs: Vector2i = (_rocket_anim["hotspots"] as Array)[0]
	var sp := _make_sprite("Rocket_%d" % id, tex, Z_ROCKETS)
	sp.offset = Vector2(-hs.x, -hs.y)
	sp.position = Vector2(roundi(x_px), roundi(y_px))
	sp.rotation_degrees = float(-angle_deg)
	rocket_sprites[id] = sp


func _on_rocket_exploded(id: int, x_px: float, y_px: float, explosion_count: int) -> void:
	_on_rocket_removed(id)
	for _i in explosion_count:
		var ox := _rng.randf_range(-ROCKET_EXPLOSION_SPREAD_PX, ROCKET_EXPLOSION_SPREAD_PX)
		var oy := _rng.randf_range(-ROCKET_EXPLOSION_SPREAD_PX, ROCKET_EXPLOSION_SPREAD_PX)
		_spawn_explosion(x_px + ox, y_px + oy)


func _on_rocket_removed(id: int) -> void:
	if not rocket_sprites.has(id):
		return
	var sp: Sprite2D = rocket_sprites[id]
	rocket_sprites.erase(id)
	if is_instance_valid(sp):
		remove_child(sp)
		sp.free()


func _on_laser_started(id: int, y_px: float) -> void:
	var tex: Texture2D = (_laser_anim["textures"] as Array)[0]
	var tile_w := maxi(1, tex.get_width())
	var count := maxi(1, int(ceil(float(view_size.x) / float(tile_w))))
	var root := Node2D.new()
	root.name = "Laser_%d" % id
	root.z_index = Z_LASER
	root.position = Vector2(0.0, roundi(y_px))
	root.modulate = Color(1.0, 1.0, 1.0, LASER_ALPHA_TRACKING)
	add_child(root)
	var tiles: Array[Sprite2D] = []
	for i in count:
		var sp := Sprite2D.new()
		sp.name = "Tile_%d" % i
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture = tex
		sp.position = Vector2(float(i * tile_w), 0.0)
		root.add_child(sp)
		tiles.append(sp)
	laser_nodes[id] = {
		"root": root,
		"tiles": tiles,
		"frame": 0,
		"accum": 0,
	}


func _on_laser_ended(id: int) -> void:
	if not laser_nodes.has(id):
		return
	var entry: Dictionary = laser_nodes[id]
	laser_nodes.erase(id)
	var root: Node2D = entry["root"]
	if is_instance_valid(root):
		remove_child(root)
		root.free()


func _on_boss_defeated(x_px: float, y_px: float) -> void:
	if boss_sprite != null:
		boss_sprite.visible = false
	var spread_vx := [-1.4, 0.8, -0.6, 1.5, -1.8]
	var spread_vy := [-2.6, -2.0, -1.4, -2.3, -1.0]
	for i in _piece_anims.size():
		var anim: Dictionary = _piece_anims[i]
		var tex: Texture2D = (anim["textures"] as Array)[0]
		var hs: Vector2i = (anim["hotspots"] as Array)[0]
		var sp := _make_sprite("BossPiece_%d" % i, tex, Z_BOSS)
		sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
		defeat_piece_entries.append({
			"sprite": sp,
			"hotspot": hs,
			"x": x_px,
			"y": y_px,
			"vx": spread_vx[i % spread_vx.size()],
			"vy": spread_vy[i % spread_vy.size()],
		})
	var etex: Texture2D = (_emerald_anim["textures"] as Array)[0]
	var ehs: Vector2i = (_emerald_anim["hotspots"] as Array)[0]
	var esp := _make_sprite("MasterEmerald", etex, Z_BOSS + 1)
	var ex := x_px - 24.0
	esp.position = Vector2(roundi(ex) - ehs.x, roundi(y_px) - ehs.y)
	emerald_entry = {
		"sprite": esp,
		"x": ex,
		"y": y_px,
		"vy": 0.0,
		"frame": 0,
		"accum": 0,
	}
	_piece_explosion_tick = 0


func _spawn_smoke(x_px: float, y_px: float) -> void:
	var tex: Texture2D = (_smoke_anim["textures"] as Array)[0]
	var hs: Vector2i = (_smoke_anim["hotspots"] as Array)[0]
	var sp := _make_sprite("RocketSmoke", tex, Z_EFFECTS - 2)
	sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
	smoke_entries.append({
		"sprite": sp,
		"x": x_px,
		"y": y_px,
		"frame": 0,
		"accum": 0,
	})


func _spawn_explosion(x_px: float, y_px: float) -> void:
	var tex: Texture2D = (_explosion_anim["textures"] as Array)[0]
	var hs: Vector2i = (_explosion_anim["hotspots"] as Array)[0]
	var sp := _make_sprite("BossExplosion", tex, Z_EFFECTS)
	sp.position = Vector2(roundi(x_px) - hs.x, roundi(y_px) - hs.y)
	explosion_entries.append({
		"sprite": sp,
		"x": x_px,
		"y": y_px,
		"frame": 0,
		"accum": 0,
	})


## Avanza un tick de dibujo (60 Hz).
func tick() -> void:
	if boss == null:
		return
	_sync_boss()
	_sync_rockets()
	_sync_lasers()
	_step_oneshot_entries(smoke_entries, _smoke_anim)
	_step_oneshot_entries(explosion_entries, _explosion_anim)
	_step_defeat_pieces()
	_step_emerald()


func _sync_boss() -> void:
	if boss_sprite == null or boss == null:
		return
	if not boss.enabled or boss.state == FlightBoss.State.DEFEATED:
		boss_sprite.visible = false
		return
	boss_sprite.visible = true
	var desired := ANIM_BOSS_HIT if (boss.hit_anim_timer > 0 and _boss_anims.has(ANIM_BOSS_HIT)) else ANIM_BOSS_IDLE
	if desired != boss_current_anim:
		boss_current_anim = desired
		_boss_frame = 0
		_boss_accum = 0
	else:
		var anim: Dictionary = _boss_anims[boss_current_anim]
		var textures: Array = anim["textures"]
		if textures.size() > 1:
			_boss_accum += int(anim["speed"])
			while _boss_accum >= FRAME_STEP:
				_boss_accum -= FRAME_STEP
				_boss_frame = (_boss_frame + 1) % textures.size()
	var cur: Dictionary = _boss_anims[boss_current_anim]
	var idx := clampi(_boss_frame, 0, (cur["textures"] as Array).size() - 1)
	boss_sprite.texture = (cur["textures"] as Array)[idx] as Texture2D
	var hs: Vector2i = (cur["hotspots"] as Array)[idx]
	boss_sprite.position = Vector2(roundi(boss.x_px()) - hs.x, roundi(boss.collision_y_px()) - hs.y)


func _sync_rockets() -> void:
	_smoke_tick += 1
	var sub_f := float(PhysicsConstants.SUBPIXELS_PER_PIXEL)
	for r in boss.rockets:
		var id := int(r["id"])
		if not rocket_sprites.has(id):
			continue
		var sp: Sprite2D = rocket_sprites[id]
		var rx := float(int(r["x_sub"])) / sub_f
		var ry := float(int(r["y_sub"])) / sub_f
		sp.position = Vector2(roundi(rx), roundi(ry))
		sp.rotation_degrees = float(-int(r["angle_deg"]))
		if _smoke_tick % SMOKE_INTERVAL_TICKS == 0:
			_spawn_smoke(rx + 12.0, ry)


func _sync_lasers() -> void:
	var textures: Array = _laser_anim["textures"]
	var speed := int(_laser_anim["speed"])
	for l in boss.lasers:
		var id := int(l["id"])
		if not laser_nodes.has(id):
			continue
		var entry: Dictionary = laser_nodes[id]
		var root: Node2D = entry["root"]
		root.position = Vector2(0.0, roundi(float(l["y_px"])))
		var phase := int(l["phase"])
		var alpha := LASER_ALPHA_TRACKING
		if phase == FlightBoss.LaserPhase.WARNING:
			alpha = LASER_ALPHA_WARNING
		elif phase == FlightBoss.LaserPhase.ACTIVE:
			alpha = LASER_ALPHA_ACTIVE
		root.modulate = Color(1.0, 1.0, 1.0, alpha)
		if textures.size() > 1:
			var frame := int(entry["frame"])
			var accum := int(entry["accum"]) + speed
			while accum >= FRAME_STEP:
				accum -= FRAME_STEP
				frame = (frame + 1) % textures.size()
			entry["frame"] = frame
			entry["accum"] = accum
			var tex: Texture2D = textures[frame] as Texture2D
			for tile in entry["tiles"] as Array:
				(tile as Sprite2D).texture = tex


func _step_oneshot_entries(arr: Array[Dictionary], anim: Dictionary) -> void:
	if arr.is_empty():
		return
	var textures: Array = anim["textures"]
	var hotspots: Array = anim["hotspots"]
	var speed := int(anim["speed"])
	var keep: Array[Dictionary] = []
	for e in arr:
		var frame := int(e["frame"])
		var accum := int(e["accum"]) + speed
		while accum >= FRAME_STEP:
			accum -= FRAME_STEP
			frame += 1
		var sp: Sprite2D = e["sprite"]
		if frame >= textures.size():
			remove_child(sp)
			sp.free()
			continue
		e["frame"] = frame
		e["accum"] = accum
		sp.texture = textures[frame] as Texture2D
		var hs: Vector2i = hotspots[frame]
		sp.position = Vector2(roundi(float(e["x"])) - hs.x, roundi(float(e["y"])) - hs.y)
		keep.append(e)
	arr.assign(keep)


func _step_defeat_pieces() -> void:
	if defeat_piece_entries.is_empty():
		return
	_piece_explosion_tick += 1
	var despawn_y := float(view_size.y) + PIECE_DESPAWN_MARGIN
	var keep: Array[Dictionary] = []
	for e in defeat_piece_entries:
		var x := float(e["x"]) + float(e["vx"])
		var vy := float(e["vy"]) + PIECE_GRAVITY
		var y := float(e["y"]) + vy
		var sp: Sprite2D = e["sprite"]
		if y > despawn_y:
			remove_child(sp)
			sp.free()
			continue
		e["x"] = x
		e["y"] = y
		e["vy"] = vy
		var hs: Vector2i = e["hotspot"]
		sp.position = Vector2(roundi(x) - hs.x, roundi(y) - hs.y)
		keep.append(e)
	defeat_piece_entries = keep
	if not defeat_piece_entries.is_empty() and _piece_explosion_tick % PIECE_EXPLOSION_INTERVAL == 0:
		var pick: Dictionary = defeat_piece_entries[_rng.randi_range(0, defeat_piece_entries.size() - 1)]
		_spawn_explosion(float(pick["x"]), float(pick["y"]))


func _step_emerald() -> void:
	if emerald_entry.is_empty():
		return
	var vy := minf(float(emerald_entry["vy"]) + EMERALD_GRAVITY, EMERALD_MAX_VY)
	var y := float(emerald_entry["y"]) + vy
	var sp: Sprite2D = emerald_entry["sprite"]
	if y > float(view_size.y) + PIECE_DESPAWN_MARGIN:
		remove_child(sp)
		sp.free()
		emerald_entry.clear()
		return
	emerald_entry["vy"] = vy
	emerald_entry["y"] = y
	var textures: Array = _emerald_anim["textures"]
	var hotspots: Array = _emerald_anim["hotspots"]
	var frame := int(emerald_entry["frame"])
	var accum := int(emerald_entry["accum"]) + int(_emerald_anim["speed"])
	while accum >= FRAME_STEP:
		accum -= FRAME_STEP
		frame = (frame + 1) % textures.size()
	emerald_entry["frame"] = frame
	emerald_entry["accum"] = accum
	sp.texture = textures[frame] as Texture2D
	var hs: Vector2i = hotspots[frame]
	sp.position = Vector2(roundi(float(emerald_entry["x"])) - hs.x, roundi(y) - hs.y)


func _make_sprite(node_name: String, tex: Texture2D, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	sp.z_index = z
	add_child(sp)
	return sp
