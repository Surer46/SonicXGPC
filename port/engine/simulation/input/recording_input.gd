class_name RecordingInput
extends InputSource
## Graba la entrada de otra fuente (A22), normalmente HumanInput: le pasa poll()
## y guarda una copia de cada InputState que entrega, uno por tick (el jugador
## llama poll() una vez por tick). El jugador recibe el mismo estado que daría
## la fuente envuelta.

var source: InputSource = null
## Estados entregados, en orden.
var frames: Array[InputState] = []


func _init(p_source: InputSource = null) -> void:
	source = p_source if p_source != null else InputSource.new()


func poll() -> InputState:
	var s := source.poll()
	frames.append(s.duplicate_state())
	return s
