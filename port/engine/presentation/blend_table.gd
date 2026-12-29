class_name BlendTable
extends RefCounted
## Tabla única de mezclas y transparencias del .mfa (A49), compartida por
## PlayerEffects, LevelEffects y LevelObjectsView.

## Valor en HANDLE_BLENDS para mezcla aditiva (ADD 0x9 u OR 0x5 en el .mfa).
## Un entero positivo n representa BLEND n: alfa = (128 - n) / 128.
## Los handles fuera de la tabla usan tinta normal (0x0): sin material, alfa 1.
const BLEND_ADD := -1
const BLEND_ALPHA_MAX := 128.0

## Tabla única handle -> mezcla compartida por PlayerEffects, LevelEffects y
## LevelObjectsView.
const HANDLE_BLENDS := {
	# ADD (0x9):
	424: BLEND_ADD,   # Effects_Explosion01
	913: BLEND_ADD,   # Explosion (estela de pedazos de explosión)
	1040: BLEND_ADD,  # Active 81 (bola de fuego de Eggman)
	1048: BLEND_ADD,  # Active 82 (llamas de Eggman)
	1068: BLEND_ADD,  # Active 30 (estrellas de invencibilidad)
	1116: BLEND_ADD,  # Active 42 (destello del letrero)
	1274: BLEND_ADD,  # Active 73 (fuego de la estela de meteoritos del jefe 2)
	# OR (0x5 -> ADD en Godot):
	546: BLEND_ADD,   # Peel Out Boom (Acto 1)
	1060: BLEND_ADD,  # Super Sonic 2 (silueta de Peel Out / boost de Super Sonic)
	1336: BLEND_ADD,  # Peel Out Boom (Acto 2)
	1084: BLEND_ADD,  # sparklegold (Acto 1)
	1332: BLEND_ADD,  # sparklegold (Acto 2)
	1146: BLEND_ADD,  # Bubble Small
	1154: BLEND_ADD,  # Bubble Small 2
	1172: BLEND_ADD,  # Active object 11 (láser izquierdo del jefe 2)
	1290: BLEND_ADD,  # Active 19 (esmeraldas de Metal Sonic)
	1310: BLEND_ADD,  # Active object 10 (láser derecho del jefe 2)
	# BLEND n (alfa = (128 - n) / 128):
	462: 100,         # Effects_Dust01: BLEND 100 (polvo del peel-out y frenado)
	242: 75,          # Shield_Normal: BLEND 48 inicial, #2302 (F10 #2239) pasa a 75
}

## Material aditivo único compartido entre PlayerEffects, LevelEffects, LevelObjectsView y LevelWaterView.
static var _shared_add_mat: CanvasItemMaterial = null
## Material sustractivo único compartido (LevelWaterView y calentamiento tras la tarjeta).
static var _shared_sub_mat: CanvasItemMaterial = null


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
