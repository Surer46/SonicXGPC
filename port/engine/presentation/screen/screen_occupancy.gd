class_name ScreenOccupancy
extends RefCounted
## Punto común donde cada menú dice qué zona ocupa (A243), para que lo global (el
## contador de FPS) se aparte sin conocerlo. El HUD y los controles del nivel no
## se apuntan: el contador los ignora (A343).
##
## Cada ocupante tiene screen_occupied_rects() -> Array[Rect2], en píxeles de la
## vista; si no se ve, devuelve una lista vacía.

static var _providers: Array[Callable] = []


## Un ocupante liberado sale solo de la lista.
static func register(occupant: Object) -> void:
	var provider := Callable(occupant, &"screen_occupied_rects")
	if not _providers.has(provider):
		_providers.append(provider)


static func rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var alive: Array[Callable] = []
	for provider in _providers:
		if provider.is_valid():
			alive.append(provider)
			var own: Array[Rect2] = provider.call()
			out.append_array(own)
	_providers = alive
	return out


static func clear() -> void:
	_providers.clear()
