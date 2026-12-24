class_name CutsceneMount
extends Node
## Montaje de una cinemática repartido en fotogramas, detrás de una cubierta lisa
## (A245).
##
## La cubierta tiene el color que ya había en pantalla (el fundido de entrada).
## Debajo se ejecutan los pasos de la escena con ActLoader, uno por fotograma, y
## se dibuja una vez cada sombreador para que se compile antes del tick 0.
## mounted avisa cuando todo está montado; quien no puede esperar llama a flush().

signal mounted

const COVER_LAYER := 150
const WARM_SIZE := Vector2(8, 8)

var _loader := ActLoader.new()
var _cover: CanvasLayer = null
var _warm: Node2D = null
var _done := false


## steps: {nombre: Callable}, en orden. materials devuelve los materiales que la
## cinemática usará; se consulta tras los pasos. warm_count: cuántos son.
func start(steps: Dictionary, cover_color: Color, materials: Callable,
		warm_count: int) -> void:
	_cover = CanvasLayer.new()
	_cover.layer = COVER_LAYER
	var rect := ColorRect.new()
	rect.color = cover_color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(rect)
	add_child(_cover)
	var all := steps.duplicate()
	for i in warm_count:
		all["WARM%d" % i] = _warm_material.bind(materials, i)
	# El último sombreador se dibuja en este fotograma de más.
	all["READY"] = func() -> void: pass
	_loader.start_steps(all)


func is_done() -> bool:
	return _done


## Nombre del paso pendiente (medidas).
func stage_name() -> String:
	return "DONE" if _done else _loader.stage_name()


func step() -> void:
	if _done:
		return
	if _loader.step():
		_finish()


func flush() -> void:
	if _done:
		return
	_loader.flush()
	_finish()


func _process(_delta: float) -> void:
	step()


func _warm_material(materials: Callable, index: int) -> void:
	var list: Array = materials.call()
	if index >= list.size() or list[index] == null:
		return
	if _warm == null:
		_warm = Node2D.new()
		add_child(_warm)
	# La copia del fondo la leen las mezclas que miran la pantalla.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_warm.add_child(copy)
	var quad := ColorRect.new()
	quad.size = WARM_SIZE
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quad.material = list[index]
	_warm.add_child(quad)


func _finish() -> void:
	_done = true
	for node: Node in [_cover, _warm]:
		if node != null:
			remove_child(node)
			node.queue_free()
	_cover = null
	_warm = null
	set_process(false)
	mounted.emit()
