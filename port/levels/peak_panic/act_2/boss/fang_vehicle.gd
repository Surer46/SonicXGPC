extends BossActor
## Fang del Acto 2, con vehículo. Sin portar: sus objetos quedan inertes.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []


## Crea el jefe con sus piezas de `inert` y las quita de la lista; [] si no sale.
static func claim(_inert: Array, _params: Dictionary, _character: int) -> Array:
	return []
