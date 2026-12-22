class_name HyperTrail
extends Node2D
## Estela de Hyper (A96): copias desvanecidas de 4, 8 y 12 ticks atrás, detrás
## del original y desplazadas a la izquierda. Los z de las copias son relativos
## a este nodo, que va en el z del sprite al que siguen.
##
## SOLO DIBUJO: quien la monta le da en cada tick lo que se ha dibujado.

const DELAYS: Array[int] = [4, 8, 12]
const ALPHAS: Array[float] = [0.6, 0.45, 0.3]
const SCROLL_OFFSETS_X: Array[int] = [12, 24, 36]
const HISTORY_MAX := 13

## Una copia por retraso, en el mismo orden que DELAYS.
var sprites: Array[Sprite2D] = []

var _materials: Array[ShaderMaterial] = []
var _history: Array[Dictionary] = []


func setup() -> void:
	if not sprites.is_empty():
		return
	sprites.resize(DELAYS.size())
	_materials.resize(DELAYS.size())
	# Añadidos de atrás hacia adelante.
	for i in range(DELAYS.size() - 1, -1, -1):
		var ts := Sprite2D.new()
		ts.name = "Trail%d" % i
		ts.centered = false
		ts.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ts.z_index = -(i + 1)
		ts.visible = false
		var mat := HyperPalette.create_material(Color.WHITE, true)
		ts.material = mat
		add_child(ts)
		sprites[i] = ts
		_materials[i] = mat


## Guarda el estado dibujado en este tick.
func record(texture: Texture2D, hotspot: Vector2i, at: Vector2, tint: Color) -> void:
	_history.append({"texture": texture, "hotspot": hotspot, "position": at, "tint": tint})
	while _history.size() > HISTORY_MAX:
		_history.pop_front()


func clear() -> void:
	_history.clear()


## Coloca las copias según el historial; las que aún no tienen historia se ocultan.
func refresh(active: bool) -> void:
	for i in sprites.size():
		var ts := sprites[i]
		var hist_idx := _history.size() - 1 - DELAYS[i]
		if not active or hist_idx < 0:
			ts.visible = false
			continue
		var entry: Dictionary = _history[hist_idx]
		var hs: Vector2i = entry["hotspot"]
		var at: Vector2 = entry["position"]
		ts.visible = true
		ts.texture = entry["texture"] as Texture2D
		ts.offset = Vector2(-hs.x, -hs.y)
		ts.position = Vector2(at.x - float(SCROLL_OFFSETS_X[i]), at.y)
		ts.modulate = Color(1.0, 1.0, 1.0, ALPHAS[i])
		HyperPalette.update_material(_materials[i], entry["tint"], true)


func copy_tint(index: int) -> Color:
	if index < 0 or index >= _materials.size():
		return Color.WHITE
	var v: Variant = _materials[index].get_shader_parameter("target_tint")
	if v is Vector3:
		var vec := v as Vector3
		return Color(vec.x, vec.y, vec.z, 1.0)
	return Color.WHITE
