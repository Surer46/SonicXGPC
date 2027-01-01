class_name BlendTable
extends RefCounted
## Tabla única de mezclas y transparencias del .mfa (A49, A609), compartida por
## PlayerEffects, LevelEffects y LevelObjectsView.
##
## Lee los datos exportados desde el .mfa en port/assets/common/blends.json una
## sola vez (ink 5 OR / ink 9 ADD -> BLEND_ADD; ink 1 BLEND n -> alfa
## (128 - n) / 128). El agua (tinta 11) no entra en esta tabla.

const BLENDS_PATH := "res://assets/common/blends.json"

## Valor en HANDLE_BLENDS para mezcla aditiva (ADD 0x9 u OR 0x5 en el .mfa).
## Un entero positivo n representa BLEND n: alfa = (128 - n) / 128.
## Los handles fuera de la tabla usan tinta normal (0x0): sin material, alfa 1.
const BLEND_ADD := -1
const BLEND_ALPHA_MAX := 128.0

## Códigos de tinta de Clickteam Fusion 2.5 presentes en blends.json.
const INK_BLEND := 1
const INK_OR := 5
const INK_ADD := 9

## Excepciones intencionales sobre el valor inicial del .mfa.
const OVERRIDES := {
	242: 75,  # Shield_Normal: BLEND 48 inicial, #2302 (F10 #2239) pasa a 75
}

## Tabla única handle -> mezcla cargada desde blends.json más OVERRIDES.
static var HANDLE_BLENDS: Dictionary = _load_blends()

## Material aditivo único compartido entre PlayerEffects, LevelEffects, LevelObjectsView y LevelWaterView.
static var _shared_add_mat: CanvasItemMaterial = null
## Material sustractivo único compartido (LevelWaterView y calentamiento tras la tarjeta).
static var _shared_sub_mat: CanvasItemMaterial = null


static func _load_blends() -> Dictionary:
	var table := {}
	if FileAccess.file_exists(BLENDS_PATH):
		var text := FileAccess.get_file_as_string(BLENDS_PATH)
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			var items: Variant = (parsed as Dictionary).get("objects", [])
			if typeof(items) == TYPE_ARRAY:
				for raw: Variant in items:
					if typeof(raw) != TYPE_DICTIONARY:
						continue
					var entry: Dictionary = raw
					var handle := int(entry.get("handle", -1))
					var ink := int(entry.get("tinta", 0))
					var param := int(entry.get("parametro", 0))
					if handle < 0:
						continue
					if ink == INK_ADD or ink == INK_OR:
						table[handle] = BLEND_ADD
					elif ink == INK_BLEND and param > 0:
						table[handle] = param
		else:
			push_error("BlendTable: JSON inválido en %s" % BLENDS_PATH)
	else:
		push_error("BlendTable: falta %s" % BLENDS_PATH)
	for handle: int in OVERRIDES:
		table[handle] = int(OVERRIDES[handle])
	return table


## Devuelve el CanvasItemMaterial aditivo compartido (se crea una sola vez).
static func shared_add_material() -> CanvasItemMaterial:
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _shared_add_mat


## Devuelve el CanvasItemMaterial sustractivo compartido (se crea una sola vez).
static func shared_sub_material() -> CanvasItemMaterial:
	if _shared_sub_mat == null:
		_shared_sub_mat = CanvasItemMaterial.new()
		_shared_sub_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
	return _shared_sub_mat


## Devuelve el alfa que aplica BlendTable al objeto handle (1.0 si es ADD o normal).
static func alpha_for(handle: int) -> float:
	var blend: int = HANDLE_BLENDS.get(handle, 0)
	if blend > 0:
		return (BLEND_ALPHA_MAX - float(blend)) / BLEND_ALPHA_MAX
	return 1.0


## Aplica la mezcla o transparencia de HANDLE_BLENDS al sprite del objeto handle.
## Los handles fuera de la tabla quedan en tinta normal (sin material, alfa 1.0).
static func apply_blend(sprite: Sprite2D, handle: int) -> void:
	var blend: int = HANDLE_BLENDS.get(handle, 0)
	if blend == BLEND_ADD:
		sprite.material = shared_add_material()
		sprite.modulate.a = 1.0
	elif blend > 0:
		sprite.material = null
		sprite.modulate.a = alpha_for(handle)
	else:
		sprite.material = null
		sprite.modulate.a = 1.0
