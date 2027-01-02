extends RefCounted
## Dibujante clásico del marcador de las fases de bonus: las mismas piezas y
## posiciones que el juego original (B1 #2620, #298). Sin placas detrás de los
## avisos.

const _C := preload("res://engine/physics_constants.gd")
## 'Active 12' del frame: el orbe junto a la cuenta.
const ORB_ICON_POS := Vector2(21, 44)
## El original tiene su contador de anillos oculto (B1 #298): va sobre los orbes.
const RING_ICON_POS := Vector2(21, 22)
const RINGS_CORNER := Vector2(60, 29)

var _digits: Array[Dictionary] = []
var _images: Dictionary = {}


func setup(digits: Array[Dictionary], images: Dictionary, _character: int,
		_layouts: HudLayout, _plate_tex: Callable) -> void:
	_digits = digits
	_images = images


func wants_notice_plates() -> bool:
	return false


func draw(out: Array[Dictionary], run: BonusRun, _view_size: Vector2i,
		safe: Rect2i, at_fn: Callable, _character: int) -> void:
	var left := Vector2(safe.position.x, 0)
	BonusHud.add_image(out, "orb_icon", _images["orb_icon"], ORB_ICON_POS + left)
	BonusHud.add_number(out, "orbs", _digits, run.blue_orbs, at_fn.call("blueorbs"))
	BonusHud.add_number(out, "quota", _digits, run.quota, at_fn.call("finalmaskbonustime 2"))
	BonusHud.add_image(out, "ring_icon", _images["ring_icon"], RING_ICON_POS + left)
	BonusHud.add_number(out, "rings", _digits, run.rings, RINGS_CORNER + left)
	BonusHud.add_image(out, "score_label", _images["Active 76"], at_fn.call("Active 76"))
	BonusHud.add_number(out, "score", _digits, run.score, at_fn.call("bonusscore"))
	BonusHud.add_image(out, "hourglass", _images["Active 68"], at_fn.call("Active 68"))
	BonusHud.add_number(out, "clock", _digits, run.time_left, at_fn.call("finalmaskmilli 2"))
	if run.time_left < _C.BONUS_CLOCK_PADDED_BELOW_S:
		BonusHud.add_number(out, "clock_zero", _digits, 0, at_fn.call("finalmaskseconds 2"))
	if run.combo.link_chain() > 0:
		BonusHud.add_image(out, "chain_label", _images["Active 10"], at_fn.call("Active 10"))
		BonusHud.add_number(out, "chain", _digits, run.combo.link_chain(), at_fn.call("linkchain"))
