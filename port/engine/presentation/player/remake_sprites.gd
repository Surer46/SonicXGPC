class_name RemakeSprites
extends RefCounted
## Sustituciones de sprites de solo dibujo para el ajuste SPRITES = REMAKE (A535).
##
## Para añadir un sprite nuevo en el futuro basta con añadir una entrada a
## ENTRIES: no hace falta tocar el animador ni la simulación. Los datos se
## cargan al montar el nivel (load_for), nunca a mitad de partida.

const ASSETS_DIR := "res://assets/sprites_remake"
## Ángulo de subida (en grados) a partir del cual se usa la pose empinada.
const BOARD_STEEP_UP_DEG := 36.0
## Margen de histéresis en grados para evitar parpadeo en el límite.
const BOARD_STEEP_HYSTERESIS_DEG := 3.0
## Velocidad vertical en el aire (subpíxeles/tick, negativa = subir) que activa la pose empinada.
const BOARD_STEEP_AIR_YSP_ON := -0x400
## Velocidad vertical en el aire por encima de la cual se suelta la pose empinada.
const BOARD_STEEP_AIR_YSP_OFF := -0x300

## Tabla de sustituciones:
## - handle: object_handle del personaje (ficha normal; no Super).
## - anim: índice de animación.
## - direction: dirección de Fusion (0 = derecha).
## - variant: nombre de la variante ("suave", "empinada", ...).
## - files: archivos PNG en ASSETS_DIR, en orden de cuadro.
## - hotspot: Vector2i del hotspot de cada cuadro.
## - min_uphill_deg: (opcional) subida mínima en grados para elegir la variante.
## - hysteresis_deg: (opcional) margen en grados para mantenerla activa.
## - air_ysp_on: (opcional) ysp máxima (negativa = subir) en el aire para activar la variante.
## - air_ysp_off: (opcional) ysp máxima en el aire para mantenerla activa (se suelta si ysp > valor).
const ENTRIES: Array[Dictionary] = [
	{
		"handle": PlayerArt.SONIC_HANDLE,
		"anim": PlayerBoard.POSE_UP,
		"direction": PlayerAnimator.DIR_RIGHT,
		"variant": "suave",
		"files": ["sonic_tabla_suave_0.png", "sonic_tabla_suave_1.png"],
		"hotspot": Vector2i(30, 30),
	},
	{
		"handle": PlayerArt.SONIC_HANDLE,
		"anim": PlayerBoard.POSE_UP,
		"direction": PlayerAnimator.DIR_RIGHT,
		"variant": "empinada",
		"files": ["sonic_tabla_empinada_0.png", "sonic_tabla_empinada_1.png"],
		"hotspot": Vector2i(30, 30),
		"min_uphill_deg": BOARD_STEEP_UP_DEG,
		"hysteresis_deg": BOARD_STEEP_HYSTERESIS_DEG,
		"air_ysp_on": BOARD_STEEP_AIR_YSP_ON,
		"air_ysp_off": BOARD_STEEP_AIR_YSP_OFF,
	},
]

## "handle|anim|direction" -> Array de {entry: Dictionary, dir: PlayerAnimationData.Direction}
var _loaded := {}
## "handle|anim|direction" -> variant (String) elegida en el último tick.
var _active_variants := {}
var enabled := false
var active_dir: PlayerAnimationData.Direction = null


## Lee SPRITES al montar el nivel y precarga las texturas REMAKE para handle.
func load_from_settings(handle: int) -> void:
	enabled = UserSettings.is_remake_sprites()
	active_dir = null
	reset_state()
	if enabled:
		load_for(handle, PlayerAnimationData.for_object(handle))


## Actualiza active_dir según la pendiente del jugador. Devuelve true si cambió
## entre dos variantes REMAKE dentro de la misma animación.
func refresh(p: Player, data: PlayerAnimationData, handle: int, index: int, dir_idx: int) -> bool:
	var prev := active_dir
	if not enabled or data == null:
		active_dir = null
		return false
	var chosen_dir := dir_idx if data.get_direction(index, dir_idx) != null else PlayerAnimator.DIR_RIGHT
	active_dir = select_direction(p, handle, index, chosen_dir)
	return active_dir != prev and active_dir != null and prev != null


## Precarga las entradas de ENTRIES para un objeto. Llamar al montar el nivel.
func load_for(handle: int, base_data: PlayerAnimationData) -> void:
	if base_data == null:
		return
	for entry: Dictionary in ENTRIES:
		if int(entry["handle"]) != handle:
			continue
		var anim_idx := int(entry["anim"])
		var dir_idx := int(entry["direction"])
		var key := _key(handle, anim_idx, dir_idx)
		if _loaded.has(key) and _has_variant(_loaded[key], str(entry["variant"])):
			continue
		var base_dir := base_data.get_direction(anim_idx, dir_idx)
		if base_dir == null:
			continue
		var built := _build_direction(entry, base_dir)
		if built == null:
			continue
		if not _loaded.has(key):
			_loaded[key] = []
		(_loaded[key] as Array).append({"entry": entry, "dir": built})


## Devuelve la Direction de reemplazo para (handle, anim_idx, dir_idx) según la
## pendiente actual del jugador, o null si no hay sustitución cargada.
func select_direction(
	p: Player, handle: int, anim_idx: int, dir_idx: int
) -> PlayerAnimationData.Direction:
	var key := _key(handle, anim_idx, dir_idx)
	if not _loaded.has(key):
		return null
	var variants: Array = _loaded[key]
	if variants.is_empty():
		return null
	var slope := BoardRest.ground_slope(p) if p.grounded else NAN
	var uphill := -slope if not is_nan(slope) else NAN
	var prev_variant := str(_active_variants.get(key, ""))
	var chosen: Dictionary = variants[0]
	var chosen_threshold := -INF
	for item: Dictionary in variants:
		var entry: Dictionary = item["entry"]
		var is_prev := str(entry["variant"]) == prev_variant
		if p.grounded:
			if not entry.has("min_uphill_deg") or is_nan(uphill):
				continue
			var min_deg := float(entry["min_uphill_deg"])
			var hyst := float(entry.get("hysteresis_deg", 0.0))
			var threshold := min_deg - hyst if is_prev else min_deg
			if uphill >= threshold and min_deg >= chosen_threshold:
				chosen = item
				chosen_threshold = min_deg
		else:
			if not entry.has("air_ysp_on"):
				continue
			var ysp_on := int(entry["air_ysp_on"])
			var ysp_off := int(entry.get("air_ysp_off", ysp_on))
			var limit := ysp_off if is_prev else ysp_on
			if p.ysp <= limit and -float(ysp_on) >= chosen_threshold:
				chosen = item
				chosen_threshold = -float(ysp_on)
	_active_variants[key] = str(chosen["entry"]["variant"])
	return chosen["dir"] as PlayerAnimationData.Direction


## Limpia el estado de histéresis (al salir de la animación o recolocar).
func reset_state() -> void:
	_active_variants.clear()
	active_dir = null


func has_loaded(handle: int) -> bool:
	var prefix := "%d|" % handle
	for key: String in _loaded.keys():
		if key.begins_with(prefix):
			return true
	return false


static func _key(handle: int, anim_idx: int, dir_idx: int) -> String:
	return "%d|%d|%d" % [handle, anim_idx, dir_idx]


static func _has_variant(items: Array, variant: String) -> bool:
	for item: Dictionary in items:
		if str(item["entry"]["variant"]) == variant:
			return true
	return false


static func _build_direction(
	entry: Dictionary, base_dir: PlayerAnimationData.Direction
) -> PlayerAnimationData.Direction:
	var files: Array = entry["files"]
	var hs: Vector2i = entry["hotspot"]
	var dd := PlayerAnimationData.Direction.new()
	dd.direction = base_dir.direction
	dd.speed = base_dir.speed
	dd.max_speed = base_dir.max_speed
	dd.repeat = base_dir.repeat
	dd.repeat_frame = base_dir.repeat_frame
	for i in files.size():
		var path := ASSETS_DIR.path_join(str(files[i]))
		var tex: Texture2D = load(path)
		if tex == null:
			push_error("RemakeSprites: no se pudo cargar %s" % path)
			return null
		dd.images.append(-1 - i)
		dd.textures.append(tex)
		dd.hotspots.append(hs)
	return dd
