extends ZoneObject
## Pinchos oscilantes (`spikerup`, `spikerdown`). Sin portar: sus objetos quedan inertes.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(_inert: Array, _params: Dictionary) -> Array:
	return []
