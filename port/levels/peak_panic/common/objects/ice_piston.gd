extends ZoneObject
## Pistón de hielo (`Wrecking Ball base1/2`). Sin portar: sus objetos quedan inertes.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(_inert: Array, _params: Dictionary) -> Array:
	return []
