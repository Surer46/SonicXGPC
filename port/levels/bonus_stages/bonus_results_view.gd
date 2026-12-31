class_name BonusResultsView
extends CanvasLayer
## Resultados de una fase de bonus ganada (B1 #133-#170): velo, entrada
## escalonada de los rótulos, conteo y destello. Solo lee BonusRun y sus
## BonusResults. Guía: docs/eventos/bonus-stages.md, §2.6.

const LAYER := 6
const _C := preload("res://engine/physics_constants.gd")
## Ticks que tarda en aparecer el velo (el original no lo dice: estimado).
const VEIL_TICKS := 30
## El velo sobresale de la vista (B1 #133 lo crea 5 px fuera).
const VEIL_MARGIN := 5.0
## Centro de los rótulos ya quietos en la vista ancha: 160 + 55 (B1 #151, #283).
const LABEL_CENTER_X := 215.0
## Ticks del deslizamiento: de 400 a 55 en pasos de 15 (B1 #151-#156).
const SLIDE_TICKS := 23
## Fundido de las cifras: 128 de transparencia en pasos de 8 (B1 #157-#161).
const VALUE_FADE_TICKS := 16
## Rótulos: {objeto de 'hud', T desde el que entra (B1 #151-#156)}.
const LABELS: Array[Dictionary] = [
	{"id": "title", "object": "Active 80", "after_t": 80},
	{"id": "score_label", "object": "Active 137#5335", "after_t": 90},
	{"id": "link_label", "object": "Active 137", "after_t": 100},
	{"id": "ring_label", "object": "Active 133", "after_t": 110},
	{"id": "orb_label", "object": "Active 134", "after_t": 120},
	{"id": "total_label", "object": "Active 135", "after_t": 130},
]
## Cifras: {contador de 'hud', T desde el que aparece (B1 #146-#150)}.
const VALUES: Array[Dictionary] = [
	{"id": "score", "object": "scorebonusending", "after_t": 120},
	{"id": "link", "object": "linkbonus2", "after_t": 130},
	{"id": "rings", "object": "specialringbonus", "after_t": 140},
	{"id": "orbs", "object": "specialorbbonus", "after_t": 150},
	{"id": "total", "object": "specialtotal", "after_t": 160},
]

var view_size := Vector2i.ZERO
var canvas: BonusHud.Canvas
## Puntuación de la partida al entrar en la fase; la fila SCORE la incluye.
var entry_score := 0

var _run: BonusRun
var _data: Dictionary
var _digits: Array[Dictionary] = []
var _veil: Dictionary
## Imagen de cada rótulo, por id; el título es el del personaje.
var _images: Dictionary = {}
## T en que sonó el destello; -1 antes.
var _flash_t := -1
var _drawn_t := -1


func _init() -> void:
	name = "BonusResultsView"
	layer = LAYER
	visible = false


func setup(run: BonusRun, data: Dictionary, character: int, image_of: Callable,
		p_view_size: Vector2i) -> void:
	_run = run
	_data = data
	_digits = BonusHud.digit_images(data, image_of)
	_veil = image_of.call(int(data["endingfade"]["images"][0]))
	for label in LABELS:
		var images: Array = data[label["object"]]["images"]
		var frame := character if label["id"] == "title" else 0
		_images[label["id"]] = image_of.call(int(images[frame]))
	canvas = BonusHud.Canvas.new(blits)
	add_child(canvas)
	run.ending_started.connect(_on_ending_started)
	resize(p_view_size)


func resize(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	canvas.queue_redraw()


func sync() -> void:
	var results := _run.results
	visible = results != null
	if results != null and results.t != _drawn_t:
		_drawn_t = results.t
		canvas.queue_redraw()


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var results := _run.results
	if results == null:
		return out
	var screen := Rect2(Vector2.ZERO, view_size)
	var veil_alpha := minf(float(results.t) / VEIL_TICKS, 1.0)
	if veil_alpha > 0.0:
		out.append({"id": "veil", "tex": _veil["texture"], "rect": screen.grow(VEIL_MARGIN),
				"mod": Color(1, 1, 1, veil_alpha)})
	var shift := floorf((view_size.x - BonusHud.BASE_WIDTH) / 2.0)
	for label in LABELS:
		_add_label(out, label, results.t, shift)
	var values := [entry_score + _run.score + results.awarded, results.link_bonus,
			results.ring_bonus, results.orb_bonus, results.total]
	for i in VALUES.size():
		var row: Dictionary = VALUES[i]
		var alpha := clampf(float(results.t - int(row["after_t"])) / VALUE_FADE_TICKS, 0.0, 1.0)
		var corner := BonusHud.position_of(_data, row["object"]) + Vector2(shift, 0)
		BonusHud.add_number(out, row["id"], _digits, values[i], corner, alpha)
	if _flash_t >= 0:
		var ramp := _C.BONUS_RESULT_EXIT_TICKS - _C.BONUS_RESULT_FLASH_TICKS
		out.append({"id": "flash", "tex": null, "rect": screen,
				"mod": Color(1, 1, 1, clampf(float(results.t - _flash_t) / ramp, 0.0, 1.0))})
	return out


## Entra desde fuera del borde derecho hasta su sitio, centrado en la vista.
func _add_label(out: Array[Dictionary], label: Dictionary, t: int, shift: float) -> void:
	var after_t := int(label["after_t"])
	if t <= after_t:
		return
	var image: Dictionary = _images[label["id"]]
	var progress := minf(float(t - after_t) / SLIDE_TICKS, 1.0)
	var from_x: float = view_size.x + image["hotspot"].x
	var x := roundf(lerpf(from_x, LABEL_CENTER_X + shift, progress))
	var y := BonusHud.position_of(_data, label["object"]).y
	BonusHud.add_image(out, label["id"], image, Vector2(x, y))


func _on_ending_started(reason: StringName) -> void:
	if reason == BonusRun.END_WON:
		_run.results.flashed.connect(_on_flashed)


func _on_flashed() -> void:
	_flash_t = _run.results.t
