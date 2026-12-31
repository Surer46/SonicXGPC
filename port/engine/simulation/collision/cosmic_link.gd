class_name CosmicLink
extends RefCounted
## Puente opcional hacia la librería nativa de Cosmic Engine.
## Solo responde si la extensión está disponible y crea instancias de
## CosmicTerrain por nombre (ClassDB) para que el juego cargue igual sin ella.

const TERRAIN_CLASS := &"CosmicTerrain"

## Permite apagar el uso de la librería desde pruebas sin descargar la extensión.
static var enabled: bool = true


static func is_available() -> bool:
	return enabled and ClassDB.class_exists(TERRAIN_CLASS)


static func create_terrain() -> RefCounted:
	if not is_available():
		return null
	var obj: Variant = ClassDB.instantiate(TERRAIN_CLASS)
	return obj as RefCounted
