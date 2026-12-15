class_name ReplayInput
extends InputSource
## Reproduce una lista fija de estados, uno por tick. Al acabarse la lista
## entrega entrada neutra. Determinista: la misma lista da la misma trayectoria.

var frames: Array[InputState] = []
var cursor := 0


func _init(p_frames: Array[InputState] = []) -> void:
	frames = p_frames


## Agrega count ticks con el mismo estado.
func add(state: InputState, count := 1) -> ReplayInput:
	for i in count:
		frames.append(state.duplicate_state())
	return self


func reset() -> void:
	cursor = 0


func is_finished() -> bool:
	return cursor >= frames.size()


func poll() -> InputState:
	if cursor >= frames.size():
		return InputState.new()
	var s := frames[cursor].duplicate_state()
	cursor += 1
	return s
