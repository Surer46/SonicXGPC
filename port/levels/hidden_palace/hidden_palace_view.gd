extends Node2D
## Presentación de la sala Hidden Palace (frame 4 del .mfa, A314).
##
## Solo dibujo: lee HiddenPalaceRoom y UserSettings.active().doomsday_form y
## nunca modifica la simulación. Dibuja:
## - El teletransportador del anillo, bajo el altar.
## - Las 7 Super Emeralds: apagadas las pendientes; las ganadas, de piedra en
##   HYPER y en color en SUPER.
## - El resplandor (Green Emerald 2, opacidad 0.5) y los destellos (starl 4,
##   mezcla aditiva, azar propio) del pedestal activo (#1450-#1458).
## - El rayo de la llegada, por delante de todo.
## - La entrada desde el blanco del anillo y el fundido de salida a blanco (#1433).

const Data := preload("res://levels/hidden_palace/hidden_palace_data.gd")
const Room := preload("res://levels/hidden_palace/hidden_palace_room.gd")
const Beam := preload("res://levels/hidden_palace/hidden_palace_beam.gd")

## Capa Middle del decorado (-2): detrás del jugador (z = 0).
const EMERALD_Z := -2
## Capa de los fundidos de entrada y salida (encima de los controles táctiles).
const FADE_LAYER := 130
## Rayo de la llegada: por delante del jugador (z = 0) y del decorado.
const BEAM_Z := 60


class _AnimSprite:
	extends RefCounted
	var sprite: Sprite2D = null
	var data: PlayerAnimationData = null
	var anchor := Vector2i.ZERO
	var anim := -1
	var frame := 0
	var accumulator := 0
	var loops := 0
	var finished := false


var _room: Room = null
var _super_sprites := {}
var _stone: Texture2D = null
var _beam: Beam = null
var _glow: _AnimSprite = null
var _sparkles: Array[_AnimSprite] = []
var _sparkle_data: PlayerAnimationData = null
var _sparkle_timer := 0
var _rng := RandomNumberGenerator.new()
var _add_material: CanvasItemMaterial = null

var _fade_layer: CanvasLayer = null
var _entry_fade: ColorRect = null
var _exit_fade: ColorRect = null
var _entry_tick := 0


func setup(p_room: Room, start_entry_fade := true) -> void:
	_room = p_room
	_rng.seed = 0x48503134
	_add_material = CanvasItemMaterial.new()
	_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	z_index = EMERALD_Z
	_stone = load(Data.STONE_PATH)
	_build_teleporter()
	_build_beam()
	_build_pedestals()
	_build_glow()
	_sparkle_data = PlayerAnimationData.for_object(
		Data.SPARKLE_HANDLE, Data.ANIMATIONS_PATH, Data.MANIFEST_PATH)
	_build_fades(start_entry_fade)
	_sync_pedestals(false)
	_sync_glow(false)
	_sync_fades()


func _build_teleporter() -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Teleporter"
	sprite.texture = load(Data.TELEPORTER_PATH)
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var size := sprite.texture.get_size()
	sprite.position = Vector2(Data.TELEPORTER_POSITION) - Vector2(size.x * 0.5, size.y)
	add_child(sprite)


func _build_beam() -> void:
	_beam = Beam.new()
	_beam.name = "ArrivalBeam"
	_beam.z_as_relative = false
	_beam.z_index = BEAM_Z
	_beam.position = Vector2(Data.TELEPORTER_POSITION)
	_beam.visible = false
	add_child(_beam)


func _sync_beam() -> void:
	var span := _room.beam_span()
	_beam.show_span(-span.x, -span.y)


func _build_pedestals() -> void:
	for ped: Dictionary in _room.pedestals:
		var stage: int = ped["stage"]
		var pos: Vector2i = ped["emerald_pos"]
		var data := PlayerAnimationData.for_object(
			int(ped["emerald_handle"]), Data.ANIMATIONS_PATH, Data.MANIFEST_PATH)
		var entry := _make_anim_sprite("SuperEmerald%d" % stage, data, pos)
		_super_sprites[stage] = entry


func _build_glow() -> void:
	var data := PlayerAnimationData.for_object(
		Data.GLOW_HANDLE, Data.ANIMATIONS_PATH, Data.MANIFEST_PATH)
	_glow = _make_anim_sprite("ActiveGlow", data, Vector2i.ZERO)
	_glow.sprite.modulate = Color(1.0, 1.0, 1.0, Data.GLOW_OPACITY)
	_glow.sprite.visible = false


func _make_anim_sprite(node_name: String, data: PlayerAnimationData, anchor: Vector2i) -> _AnimSprite:
	var entry := _AnimSprite.new()
	entry.data = data
	entry.anchor = anchor
	entry.sprite = Sprite2D.new()
	entry.sprite.name = node_name
	entry.sprite.centered = false
	entry.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(entry.sprite)
	return entry


func _build_fades(start_entry_fade: bool) -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "RoomFadeLayer"
	_fade_layer.layer = FADE_LAYER
	add_child(_fade_layer)
	_entry_fade = _make_fade_rect("EntryFade", Color.WHITE)
	_entry_fade.material = _add_material
	_exit_fade = _make_fade_rect("ExitFade", Color(1.0, 1.0, 1.0, 0.0))
	_entry_tick = 0 if start_entry_fade else Data.FADE_IN_TICKS


func _make_fade_rect(node_name: String, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(rect)
	return rect


func tick() -> void:
	if _room == null:
		return
	if _entry_tick < Data.FADE_IN_TICKS:
		_entry_tick += 1
	_sync_pedestals(true)
	_sync_glow(true)
	_step_sparkles()
	_sync_beam()
	_sync_fades()


func _is_hyper_mode() -> bool:
	return UserSettings.active().doomsday_form == UserSettings.DoomsdayForm.HYPER


func _sync_pedestals(advance: bool) -> void:
	var hyper := _is_hyper_mode()
	for ped: Dictionary in _room.pedestals:
		var stage: int = ped["stage"]
		var won := _room.is_stage_won(stage)
		var entry: _AnimSprite = _super_sprites.get(stage)
		if entry != null:
			var desired_anim: int = int(ped["anim_color"]) if (not hyper and won) else int(ped["anim_gris"])
			_update_anim_sprite(entry, desired_anim, advance)
			if hyper and won:
				entry.sprite.texture = _stone
				entry.sprite.position = Vector2(entry.anchor - Data.STONE_HOTSPOT)


func _sync_glow(advance: bool) -> void:
	if _glow == null:
		return
	var stage := _room.active_stage()
	if stage <= 0:
		_glow.sprite.visible = false
		return
	var ped := _room.pedestal_for(stage)
	if ped.is_empty():
		_glow.sprite.visible = false
		return
	_glow.anchor = ped["emerald_pos"]
	_glow.sprite.visible = true
	_update_anim_sprite(_glow, 0, advance)


func _step_sparkles() -> void:
	var stage := _room.active_stage()
	if stage > 0 and not _room.is_exiting():
		_sparkle_timer += 1
		if _sparkle_timer >= Data.SPARKLE_INTERVAL_TICKS:
			_sparkle_timer = 0
			_spawn_sparkle(stage)
	else:
		_sparkle_timer = 0
	var keep: Array[_AnimSprite] = []
	for sp: _AnimSprite in _sparkles:
		_update_anim_sprite(sp, 0, true)
		if sp.finished:
			remove_child(sp.sprite)
			sp.sprite.free()
		else:
			keep.append(sp)
	_sparkles = keep


func _spawn_sparkle(stage: int) -> void:
	if _sparkle_data == null:
		return
	var ped := _room.pedestal_for(stage)
	if ped.is_empty():
		return
	var base: Vector2i = ped["emerald_pos"]
	var pos := Vector2i(
		base.x + _rng.randi_range(Data.SPARKLE_OFFSET_X.x, Data.SPARKLE_OFFSET_X.y),
		base.y + _rng.randi_range(Data.SPARKLE_OFFSET_Y.x, Data.SPARKLE_OFFSET_Y.y)
	)
	var sp := _make_anim_sprite("Sparkle%d" % _sparkles.size(), _sparkle_data, pos)
	sp.sprite.material = _add_material
	_update_anim_sprite(sp, 0, false)
	_sparkles.append(sp)


func _update_anim_sprite(entry: _AnimSprite, desired_anim: int, advance: bool) -> void:
	if entry.data == null:
		return
	if entry.anim != desired_anim:
		entry.anim = desired_anim
		entry.frame = 0
		entry.accumulator = 0
		entry.loops = 0
		entry.finished = false
	var d := entry.data.get_direction(entry.anim, 0)
	if d == null or d.frame_count() == 0:
		return
	if advance and not entry.finished and d.frame_count() > 1 and d.speed > 0:
		_advance_direction(entry, d)
	var idx := clampi(entry.frame, 0, d.frame_count() - 1)
	entry.sprite.texture = d.textures[idx]
	var hs := d.hotspots[idx]
	entry.sprite.position = Vector2(entry.anchor.x - hs.x, entry.anchor.y - hs.y)


func _advance_direction(entry: _AnimSprite, d: PlayerAnimationData.Direction) -> void:
	entry.accumulator += clampi(d.speed, 0, PlayerAnimator.SPEED_MAX)
	var steps := entry.accumulator / PlayerAnimator.FRAME_STEP
	entry.accumulator %= PlayerAnimator.FRAME_STEP
	var count := d.frame_count()
	for _i in steps:
		if entry.frame + 1 < count:
			entry.frame += 1
		elif d.repeat == 0:
			entry.frame = clampi(d.repeat_frame, 0, count - 1)
		else:
			entry.loops += 1
			if entry.loops >= d.repeat:
				entry.frame = count - 1
				entry.finished = true
				entry.accumulator = 0
				break
			entry.frame = clampi(d.repeat_frame, 0, count - 1)


func _sync_fades() -> void:
	# Se suma a la sala: 3 = blanco; cada tercio apaga un color.
	var light := 3.0 * (1.0 - float(_entry_tick) / float(Data.FADE_IN_TICKS))
	_entry_fade.color = Color(clampf(light, 0.0, 1.0), clampf(light - 1.0, 0.0, 1.0),
			clampf(light - 2.0, 0.0, 1.0))
	_entry_fade.visible = light > 0.0
	var exit_alpha := _room.exit_fade_progress()
	_exit_fade.color = Color(1.0, 1.0, 1.0, exit_alpha)
	_exit_fade.visible = exit_alpha > 0.0


# --- Lectura para pruebas (solo estado visible) ------------------------------

func super_emerald_sprite(stage: int) -> Sprite2D:
	var entry: _AnimSprite = _super_sprites.get(stage)
	return null if entry == null else entry.sprite


func glow_sprite() -> Sprite2D:
	return null if _glow == null else _glow.sprite


func sparkle_sprites() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for sp: _AnimSprite in _sparkles:
		out.append(sp.sprite)
	return out


func entry_fade_rect() -> ColorRect:
	return _entry_fade


func exit_fade_rect() -> ColorRect:
	return _exit_fade
