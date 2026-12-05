class_name InputSource
extends RefCounted
## Fuente de entrada intercambiable (regla 6d): humano, replay o IA.
## El jugador llama poll() exactamente una vez por tick de física.


## Devuelve el estado de entrada del tick actual. Las subclases lo sobrescriben.
func poll() -> InputState:
	return InputState.new()
