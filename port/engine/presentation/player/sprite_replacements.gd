class_name SpriteReplacements
extends RefCounted
## Sustituciones de sprites de solo dibujo activadas por ajustes del usuario
## (A535: SPRITES = REMAKE; A639: JUMP STYLE = DEMO).
##
## Para añadir un reemplazo nuevo basta con añadir una entrada a ENTRIES con su
## ajuste ("setting") y carpeta ("dir"): no hace falta duplicar la clase ni
## tocar la simulación. Los datos se cargan al montar el nivel (load_from_settings),
## nunca a mitad de partida.

const SETTING_SPRITES := "sprite_style"
const SETTING_JUMP := "jump_style"

const REMAKE_ASSETS_DIR := "res://assets/sprites_remake"
const JUMP_ASSETS_DIR := "res://assets/jump_style"

## Ángulo de subida (en grados) a partir del cual se usa la pose empinada.
const BOARD_STEEP_UP_DEG := 36.0
## Margen de histéresis en grados para evitar parpadeo en el límite.
const BOARD_STEEP_HYSTERESIS_DEG := 3.0
## Velocidad vertical en el aire (subpíxeles/tick, negativa = subir) que activa la pose empinada.
const BOARD_STEEP_AIR_YSP_ON := -0x400
## Velocidad vertical en el aire por encima de la cual se suelta la pose empinada.
const BOARD_STEEP_AIR_YSP_OFF := -0x300

## Tabla de sustituciones:
## - setting: clave del ajuste que activa la entrada (SETTING_SPRITES / SETTING_JUMP).
## - dir: carpeta con los archivos PNG.
## - handle: object_handle del personaje (ficha normal; no Super).
## - anim: índice de animación.
## - direction: dirección de Fusion (0 = derecha, 16 = izquierda).
## - variant: nombre de la variante ("suave", "empinada", "demo", ...).
## - files: archivos PNG en dir, en orden de cuadro.
## - hotspot: Vector2i del hotspot de cada cuadro en esta dirección.
## - min_uphill_deg: (opcional) subida mínima en grados para elegir la variante.
## - hysteresis_deg: (opcional) margen en grados para mantenerla activa.
## - air_ysp_on: (opcional) ysp máxima (negativa = subir) en el aire para activar la variante.
## - air_ysp_off: (opcional) ysp máxima en el aire para mantenerla activa (se suelta si ysp > valor).
const ENTRIES: Array[Dictionary] = [
	{
		"setting": SETTING_SPRITES,
		"dir": REMAKE_ASSETS_DIR,
		"handle": PlayerArt.SONIC_HANDLE,
		"anim": PlayerBoard.POSE_UP,
		"direction": PlayerAnimator.DIR_RIGHT,
		"variant": "suave",
		"files": ["sonic_tabla_suave_0.png", "sonic_tabla_suave_1.png"],
		"hotspot": Vector2i(30, 30),
	},
	{
		"setting": SETTING_SPRITES,
		"dir": REMAKE_ASSETS_DIR,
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
	{
		"setting": SETTING_JUMP,
		"dir": JUMP_ASSETS_DIR,
		"handle": PlayerArt.SONIC_HANDLE,
		"anim": PlayerAnimator.ANIM_ROLL,
		"direction": PlayerAnimator.DIR_RIGHT,
		"variant": "demo",
		"files": [
			"sonic_1448.png", "sonic_1473.png", "sonic_1408.png", "sonic_1474.png",
			"sonic_1475.png", "sonic_1418.png", "sonic_1476.png", "sonic_1477.png",
			"sonic_1414.png", "sonic_1478.png", "sonic_1479.png", "sonic_1417.png",
		],
		"hotspot": Vector2i(30, 30),
	},
	{
		"setting": SETTING_JUMP,
		"dir": JUMP_ASSETS_DIR,
		"handle": PlayerArt.SONIC_HANDLE,
		"anim": PlayerAnimator.ANIM_ROLL,
		"direction": PlayerAnimator.DIR_LEFT,
		"variant": "demo",
		"files": [
			"sonic_1480.png", "sonic_1481.png", "sonic_1411.png", "sonic_1482.png",
			"sonic_1483.png", "sonic_1421.png", "sonic_1484.png", "sonic_1485.png",
			"sonic_1424.png", "sonic_1487.png", "sonic_1486.png", "sonic_1427.png",
		],
		"hotspot": Vector2i(29, 30),
	},
	{
		"setting": SETTING_JUMP,
		"dir": JUMP_ASSETS_DIR,
		"handle": PlayerArt.KNUCKLES_HANDLE,
		"anim": PlayerAnimator.ANIM_ROLL,
		"direction": PlayerAnimator.DIR_RIGHT,
		"variant": "demo",
		"files": [
			"knuckles_1542.png", "knuckles_1543.png", "knuckles_1542.png", "knuckles_1544.png",
			"knuckles_1542.png", "knuckles_1545.png", "knuckles_1542.png", "knuckles_1546.png",
		],
		"hotspot": Vector2i(30, 30),
	},
	{
		"setting": SETTING_JUMP,
		"dir": JUMP_ASSETS_DIR,
		"handle": PlayerArt.KNUCKLES_HANDLE,
		"anim": PlayerAnimator.ANIM_ROLL,
		"direction": PlayerAnimator.DIR_LEFT,
		"variant": "demo",
		"files": [
			"knuckles_1547.png", "knuckles_1548.png", "knuckles_1547.png", "knuckles_1549.png",
			"knuckles_1547.png", "knuckles_1550.png", "knuckles_1547.png", "knuckles_1551.png",
		],
		"hotspot": Vector2i(29, 30),
	},
]

## "handle|anim|direction" -> Array de {entry: Dictionary, dir: PlayerAnimationData.Direction}
var _loaded := {}
## "handle|anim|direction" -> variant (String) elegida en el último tick.
var _active_variants := {}
## setting -> bool capturado al montar el nivel.
var _enabled_settings := {}
var enabled := false
var active_dir: PlayerAnimationData.Direction = null


## Lee los ajustes al montar el nivel y precarga las texturas activas para handle.
func load_from_settings(handle: int) -> void:
	_loaded.clear()
	_enabled_settings = {
		SETTING_SPRITES: UserSettings.is_remake_sprites(),
		SETTING_JUMP: UserSettings.is_demo_jump_style(),
	}
	enabled = is_setting_enabled(SETTING_SPRITES) or is_setting_enabled(SETTING_JUMP)
	active_dir = null
	reset_state()
	if enabled:
		load_for_enabled(handle, PlayerAnimationData.for_object(handle))


func is_setting_enabled(setting: String) -> bool:
	return bool(_enabled_settings.get(setting, false))


## Carga para handle solo las entradas cuyo ajuste quedó activo en load_from_settings.
func load_for_enabled(handle: int, base_data: PlayerAnimationData) -> void:
	if base_data == null:
		return
	for setting: String in _enabled_settings.keys():
		if is_setting_enabled(setting):
			load_for(handle, base_data, setting)


## Actualiza active_dir según el estado del jugador. Devuelve true si cambió
## entre dos variantes de reemplazo dentro de la misma animación.
func refresh(p: Player, data: PlayerAnimationData, handle: int, index: int, dir_idx: int) -> bool:
	var prev := active_dir
	if not enabled or data == null:
		active_dir = null
		return false
	var chosen_dir := dir_idx if data.get_direction(index, dir_idx) != null else PlayerAnimator.DIR_RIGHT
	active_dir = select_direction(p, handle, index, chosen_dir)
	return active_dir != prev and active_dir != null and prev != null


## Precarga las entradas de ENTRIES para un objeto. Si filter_setting no está
## vacío, solo carga las entradas de ese ajuste. Llamar al montar el nivel.
func load_for(handle: int, base_data: PlayerAnimationData, filter_setting := "") -> void:
	if base_data == null:
		return
	for entry: Dictionary in ENTRIES:
		if filter_setting != "" and str(entry["setting"]) != filter_setting:
			continue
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


## Devuelve la Direction de reemplazo para (handle, anim_idx, dir_idx) según el
## estado actual del jugador, o null si no hay sustitución cargada.
func select_direction(
	p: Player, handle: int, anim_idx: int, dir_idx: int
) -> PlayerAnimationData.Direction:
	var key := _key(handle, anim_idx, dir_idx)
	if not _loaded.has(key):
		return null
	var variants: Array = _loaded[key]
	if variants.is_empty():
		return null
	if variants.size() == 1:
		var single: Dictionary = variants[0]
		_active_variants[key] = str(single["entry"]["variant"])
		return single["dir"] as PlayerAnimationData.Direction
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
	var assets_dir := str(entry["dir"])
	var files: Array = entry["files"]
	var hs: Vector2i = entry["hotspot"]
	var dd := PlayerAnimationData.Direction.new()
	dd.direction = base_dir.direction
	dd.speed = base_dir.speed
	dd.max_speed = base_dir.max_speed
	dd.repeat = base_dir.repeat
	dd.repeat_frame = base_dir.repeat_frame
	for i in files.size():
		var path := assets_dir.path_join(str(files[i]))
		var tex: Texture2D = load(path)
		if tex == null:
			push_error("SpriteReplacements: no se pudo cargar %s" % path)
			return null
		dd.images.append(-1 - i)
		dd.textures.append(tex)
		dd.hotspots.append(hs)
	return dd
