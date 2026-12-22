class_name ActResultsView
extends Node2D
## Cartel de fin de acto (A150): «... got through», ACT n y los tres bonos (F9 G217).
##
## SOLO DIBUJO: lee ActEnd (finished, tally_frames, panel_offsets, los bonos y sus
## *_shown); nunca escribe. La cuenta y el movimiento son de la simulación
## (act_end.gd): aquí no hay reloj propio. Lo crea LevelHud, que llama a update()
## después de cada tick. Fuera del fin de acto queda oculto y no hace nada.

const C = preload("res://engine/physics_constants.gd")
const DIR := "res://assets/ui/resultados/"

## Vista para la que están dadas las coordenadas del frame 9.
const BASE_VIEW := Vector2i(320, 224)
## Sitio de cada panel, en el orden de ActEnd.panel_offsets: personaje, ACT,
## RING BONUS, TIME BONUS y TOTAL (Active 36..40).
const PANEL_POSITIONS: Array[Vector2i] = [
	Vector2i(159, 93), Vector2i(216, 86), Vector2i(168, 147), Vector2i(168, 147), Vector2i(168, 147),
]
## Ventana de C.BONUS_PANEL_WINDOWS que mueve cada panel; antes de ella no se ve.
const PANEL_WINDOW: Array[int] = [0, 0, 1, 2, 3]
## Desplazamiento en el que terminan los paneles en vista ancha (G258: 15 x 23 - 300
## y 300 - 15 x 17). Ya es parte del centrado.
const WIDE_SETTLE := 45

## Por GlobalVal B (0 Sonic, 1 Tails, 2 Knuckles): #2091 da a Tails la animación 2
## y #2092 a Knuckles la 1.
const CHARACTER_TEXTURES: Array[String] = ["got_sonic", "got_tails", "got_knuckles"]
const CHARACTER_HOTSPOTS: Array[Vector2i] = [Vector2i(108, 21), Vector2i(103, 21), Vector2i(103, 21)]
const ACT_TEXTURES: Array[String] = ["act1", "act2"]
const ACT_HOTSPOT := Vector2i(-11, 0)
const LABEL_TEXTURES: Array[String] = ["ring_bonus", "time_bonus", "total"]
const LABEL_HOTSPOT := Vector2i(84, 26)

## Borde derecho de la columna de cifras, desde el punto de apoyo de los rótulos.
## Deja rótulos y cifras centrados en la vista.
const COUNTER_RIGHT := 69
## Y de las cifras de cada renglón (RING, TIME, TOTAL), desde el mismo punto:
## el renglón del PNG (0, 19, 38) más 1 px para centrar 13 px sobre 15.
const COUNTER_Y: Array[int] = [-25, -6, 13]
## Cifras de sobra para el total más alto (50000 + anillos x 100).
const COUNTER_DIGITS := 7

## Personaje, ACT y los tres rótulos.
var panels: Array[Sprite2D] = []
## Contadores de RING BONUS, TIME BONUS y TOTAL, hijos de su rótulo.
var counters: Array[Node2D] = []

var _character_textures: Array[Texture2D] = []
var _act_textures: Array[Texture2D] = []
## Cifras 0..9 del marcador SCORE, que pasa LevelHud con set_digits().
var _digits: Array[Texture2D] = []
## Último número escrito en cada contador y si se veía.
var _values: Array[int] = [-1, -1, -1]
var _shown: Array[bool] = [false, false, false]


## Carga las texturas y crea los nodos, una sola vez. false si falta una imagen.
func setup() -> bool:
	visible = false
	_character_textures = _load_all(CHARACTER_TEXTURES)
	_act_textures = _load_all(ACT_TEXTURES)
	var labels := _load_all(LABEL_TEXTURES)
	if _character_textures.is_empty() or _act_textures.is_empty() or labels.is_empty():
		return false
	for i in PANEL_POSITIONS.size():
		panels.append(_new_sprite(self, "Panel%d" % i))
	for i in labels.size():
		var label := panels[2 + i]
		label.texture = labels[i]
		var counter := Node2D.new()
		counter.name = "Counter%d" % i
		counter.position = Vector2(LABEL_HOTSPOT + Vector2i(COUNTER_RIGHT, COUNTER_Y[i]))
		counter.visible = false
		label.add_child(counter)
		counters.append(counter)
		for j in COUNTER_DIGITS:
			# El hijo 0 son las unidades.
			var digit := _new_sprite(counter, "Digit%d" % j)
			digit.visible = false
	_place_digits()
	return true


## Cifras 0..9 del marcador SCORE (mismas texturas, no se cargan otra vez).
## LevelHud las pasa al crear el cartel y en set_layout. Si cambian con el
## cartel a la vista, los números se redibujan al momento.
func set_digits(textures: Array[Texture2D]) -> void:
	if textures.size() != 10 or textures == _digits:
		return
	_digits = textures
	_place_digits()
	if counters.size() != _values.size():
		return
	var values := _values.duplicate()
	var shown := _shown.duplicate()
	for i in _values.size():
		_values[i] = -1
	for i in values.size():
		_show_counter(i, shown[i], values[i])


## Tamaño de una cifra, sacado de su propia textura.
func digit_size() -> Vector2i:
	return Vector2i(_digits[0].get_size()) if not _digits.is_empty() else Vector2i.ZERO


## Alinea a la derecha las cifras de cada contador con el ancho real.
func _place_digits() -> void:
	var width := digit_size().x
	for counter in counters:
		for j in COUNTER_DIGITS:
			(counter.get_child(j) as Sprite2D).position = Vector2(-(j + 1) * width, 0)


## Un paso de dibujo. end es null en los actos sin fin de acto.
func update(end: ActEnd, view: Vector2i) -> void:
	visible = end != null and end.finished == 1
	if not visible:
		return
	var origin := (view - BASE_VIEW) / 2
	if view.x > C.VIEW_4_3_MAX_WIDTH:
		origin.x -= WIDE_SETTLE
	var reference := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_16_9).x
	var extra := float(maxi(view.x - reference, 0)) * 0.5
	var who := clampi(end.character, 0, _character_textures.size() - 1)
	var act := clampi(end.act_text_anim, 0, _act_textures.size() - 1)
	panels[0].texture = _character_textures[who]
	panels[1].texture = _act_textures[act]
	for i in panels.size():
		var hotspot := LABEL_HOTSPOT
		if i == 0:
			hotspot = CHARACTER_HOTSPOTS[who]
		elif i == 1:
			hotspot = ACT_HOTSPOT
		panels[i].visible = end.tally_frames > int(C.BONUS_PANEL_WINDOWS[PANEL_WINDOW[i]][0])
		var offset := int(end.panel_offsets[i])
		# A167: en una vista más ancha que la de 16:9, el panel sale de más lejos
		# (su borde real) y llega al mismo sitio en los mismos ticks.
		var travel := clampf(float(offset - WIDE_SETTLE) / float(C.BONUS_PANEL_SLIDE), -1.0, 1.0)
		panels[i].position = Vector2(origin + PANEL_POSITIONS[i] - hotspot
				+ Vector2i(offset + roundi(travel * extra), 0))
	_show_counter(0, end.ring_bonus_shown, end.ring_bonus)
	_show_counter(1, end.time_bonus_shown, end.time_bonus)
	_show_counter(2, end.total_bonus_shown, end.total_bonus)


## Escribe value alineado a la derecha; solo toca las texturas si cambió.
func _show_counter(index: int, shown: bool, value: int) -> void:
	counters[index].visible = shown
	_shown[index] = shown
	if not shown or value == _values[index]:
		return
	_values[index] = value
	if _digits.size() != 10:
		return
	var text := str(maxi(value, 0))
	for j in COUNTER_DIGITS:
		var digit := counters[index].get_child(j) as Sprite2D
		digit.visible = j < text.length()
		if digit.visible:
			digit.texture = _digits[text[text.length() - 1 - j].to_int()]


## Vacío si falta alguna.
func _load_all(names: Array[String]) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for image_name: String in names:
		var tex := load(DIR + image_name + ".png") as Texture2D
		if tex == null:
			push_error("ActResultsView: no se pudo cargar %s.png" % image_name)
			return []
		out.append(tex)
	return out


func _new_sprite(parent: Node, node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
	return sprite
