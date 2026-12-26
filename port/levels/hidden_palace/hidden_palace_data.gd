extends RefCounted
## Datos y constantes de la sala Hidden Palace (frame 4 del .mfa, A314).
##
## Carga pedestales.json por fase y posición (nunca por el nombre del bloque,
## que en el .mfa está intercambiado en las fases 2 a 7). No conoce el dibujo.

const ASSETS_DIR := "res://assets/hidden_palace"
const PEDESTALS_PATH := ASSETS_DIR + "/pedestales.json"
const ANIMATIONS_PATH := ASSETS_DIR + "/animations.json"
const MANIFEST_PATH := ASSETS_DIR + "/images/manifest.json"
const FRAME := 4

## Teletransportador del anillo: centro de su base, bajo el altar, sobre el
## suelo en y=574. La cúpula mide 9 px de alto con la base. Es un bache del
## suelo: se sube al caminar por una pendiente de 48 px, el ancho de la base.
const TELEPORTER_PATH := ASSETS_DIR + "/teletransportador.png"
const TELEPORTER_POSITION := Vector2i(530, 574)
const TELEPORTER_HALF_WIDTH := 24
const TELEPORTER_HEIGHT := 9
## Altura cada 2 px, de izquierda a derecha. Con 1 los pies están a ras del suelo.
const TELEPORTER_SLOPE := [
	1, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9,
	9, 9, 9, 8, 7, 6, 5, 4, 3, 2, 1, 1,
]

## Punto de inicio del jugador: parado sobre el teletransportador (en el .mfa,
## spawn_x=532 en el suelo). Con radio vertical 19, los pies quedan en y=565.
## 3 px a la izquierda del centro: así el dibujo, con la punta del zapato, se ve
## centrado en la cúpula.
const START_POSITION := Vector2i(527, 546)
## Punto fijo de la cámara en #1283 (decisión de Zuy: no hay Master Emerald).
const CAMERA_ANCHOR := Vector2i(521, -61)
## Desplazamiento vertical de la cámara en #1283 (-30 px).
const CAMERA_Y_OFFSET := -30

## Música de la sala (#1307 y #1308).
const MUSIC_TRACK := "Hidden Palace"
const MUSIC_VOLUME := 100

## Entrada desde el blanco del anillo: se apagan el azul, el verde y el rojo,
## en ese orden, como en Sonic 3 & Knuckles (ticks a 60 Hz).
const FADE_IN_TICKS := 40

## Llegada, medida cuadro a cuadro en la referencia de Zuy (Sonic 3 &
## Knuckles): la sala vacía, el rayo que baja parpadeando, el golpe en el
## teletransportador, el jugador y el rayo que se recoge. Empieza 25 ticks más
## tarde que allí: Zuy pidió un fundido más lento.
const ARRIVAL_BEAM_TICK := 52
const ARRIVAL_HIT_TICK := 63
const ARRIVAL_APPEAR_TICK := 95
const ARRIVAL_END_TICK := 103
## Píxeles por tick al bajar y al recogerse.
const BEAM_FALL_STEP := 16
const BEAM_SHRINK_STEP := 32
## Alto de sobra para salir por arriba en cualquier pantalla.
const BEAM_HEIGHT := 640
## La misma sacudida que Eggman al lanzar los cohetes en Final Fall 2 (#2150).
const ARRIVAL_SHAKE_TICKS := 20
const ARRIVAL_SOUND := "Sound_TeleportFire"
## Duración del fundido a blanco al entrar a la fase (#1433-#1434: A > 30).
const EXIT_FADE_TICKS := 61

## Brillo del pedestal activo (#1450-#1458).
const SPARKLE_HANDLE := 310
const GLOW_HANDLE := 315
const GLOW_OPACITY := 0.5
## 50 cs = 30 ticks a 60 Hz (#1450).
const SPARKLE_INTERVAL_TICKS := 30
const SPARKLE_OFFSET_X := Vector2i(-35, 34)
const SPARKLE_OFFSET_Y := Vector2i(-20, 19)

## Super Emerald de piedra (fase ganada en HYPER), con el lienzo de la apagada.
const STONE_PATH := ASSETS_DIR + "/piedra.png"
const STONE_HOTSPOT := Vector2i(27, 19)

const STAGE_MIN := 1
const STAGE_MAX := 7


## Devuelve los 7 pedestales ordenados por fase (1..7) desde pedestales.json.
static func load_pedestals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = LevelDataCache.get_json(PEDESTALS_PATH)
	if typeof(raw) != TYPE_DICTIONARY:
		push_error("HiddenPalaceData: no se pudo leer %s" % PEDESTALS_PATH)
		return out
	for entry: Dictionary in raw.get("pedestales", []):
		var blk: Dictionary = entry.get("bloque", {})
		var eme: Dictionary = entry.get("esmeralda", {})
		var hs: Array = eme.get("hotspot", [27, 19])
		out.append({
			"stage": int(entry.get("fase", 0)),
			"color": str(entry.get("color", "")),
			"block_rect": Rect2i(
				int(blk.get("x", 0)),
				int(blk.get("y", 0)),
				int(blk.get("ancho", 36)),
				int(blk.get("alto", 14))
			),
			"block_handle": int(blk.get("object_handle", -1)),
			"emerald_pos": Vector2i(int(eme.get("x", 0)), int(eme.get("y", 0))),
			"emerald_handle": int(eme.get("object_handle", -1)),
			"emerald_hotspot": Vector2i(int(hs[0]), int(hs[1])),
			"anim_gris": int(eme.get("anim_gris", 0)),
			"anim_color": int(eme.get("anim_color", 1)),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["stage"]) < int(b["stage"]))
	return out


## Normaliza una lista de fases ganadas (números 1..7) en un Array[int] único y
## ordenado.
static func normalize_won_stages(raw: Array) -> Array[int]:
	var seen := {}
	var out: Array[int] = []
	for item: Variant in raw:
		var stage := int(item)
		if stage >= STAGE_MIN and stage <= STAGE_MAX and not seen.has(stage):
			seen[stage] = true
			out.append(stage)
	out.sort()
	return out


## Convierte un array de 7 booleanos (formato SaveStore) en fases 1..7 ganadas.
static func stages_from_flags(flags: Array) -> Array[int]:
	var out: Array[int] = []
	for i in mini(flags.size(), STAGE_MAX):
		if bool(flags[i]):
			out.append(i + 1)
	return out
