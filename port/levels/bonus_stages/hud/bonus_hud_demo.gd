extends RefCounted
## Dibujante del marcador de las fases de bonus al estilo de la demo (discos):
## discos ORBS y TIME, placas para anillos y puntos (que crecen hacia la
## izquierda si no caben las cifras) y placa LINK con la púa del personaje.
## Medidas base para vista de 427x240 (.scratch/def/hud_bonus/final.py).

const _C := preload("res://engine/physics_constants.gd")
const DISC_ORBS_PATH := "res://assets/bonus_stages/hud/orbs.png"
const DISC_TIME_PATH := "res://assets/bonus_stages/hud/time.png"
const SLASH_PATH := "res://assets/bonus_stages/hud/slash.png"
const BIG_DIGIT_PATH := "res://assets/special_stages/demo_hud/big_%d.png"
const BASE_WIDTH := 427
const SIDE_MARGIN := 8
const DISC_Y := 3
const DISC_SIZE := 60
const RIGHT_DISC_X := BASE_WIDTH - SIDE_MARGIN - DISC_SIZE
const SLASH_POS := Vector2(SIDE_MARGIN + 20, DISC_Y + 33)
const ORBS_RIGHT := SIDE_MARGIN + 28
const ORBS_TOP := DISC_Y + 27
const QUOTA_RIGHT := SIDE_MARGIN + 55
const QUOTA_TOP := DISC_Y + 45
const TIME_RIGHT := RIGHT_DISC_X + 48
const TIME_TOP := DISC_Y + 29
const TIME_DIGITS := 2
const ROW_Y := DISC_Y + DISC_SIZE + 13
const PLATE_H := 14
const RINGS_PLATE_POS := Vector2i(SIDE_MARGIN - 2, ROW_Y)
const RINGS_PLATE_W := DISC_SIZE + 4
const RING_ICON_POS := Vector2(SIDE_MARGIN + 2, ROW_Y - 1)
const RINGS_RIGHT := SIDE_MARGIN + DISC_SIZE - 5
const RINGS_TOP := ROW_Y + 1
const SCORE_PLATE_W := 98
const SCORE_PLATE_RIGHT := BASE_WIDTH - SIDE_MARGIN + 2
const SCORE_PLATE_X := SCORE_PLATE_RIGHT - SCORE_PLATE_W
const SCORE_LABEL_POS := Vector2(SCORE_PLATE_X + 4, ROW_Y - 1)
const SCORE_RIGHT := BASE_WIDTH - SIDE_MARGIN - 6
const SCORE_TOP := ROW_Y + 1
const SCORE_LABEL_PAD_LEFT := 4
const LINK_PLATE_W := 72
const LINK_Y_PC := 214
const LINK_Y_TOUCH := 196
const LINK_LABEL_OFFSET := 6
const LINK_LABEL_GAP := 4
const LINK_DIGITS_RIGHT_INSET := 18
const LINK_SPIKE_Y_OFFSET := -3
const CHARACTER_NAMES := ["sonic", "tails", "knuckles", "sonic_tails"]

var _digits: Array[Dictionary] = []
var _big_digits: Array[Dictionary] = []
var _images: Dictionary = {}
var _disc_orbs: Dictionary = {}
var _disc_time: Dictionary = {}
var _slash: Dictionary = {}
var _spikes: Dictionary = {}
var _plate_tex: Callable


func setup(digits: Array[Dictionary], images: Dictionary, _character: int,
		layouts: HudLayout, plate_tex: Callable) -> void:
	_digits = digits
	_images = images
	_plate_tex = plate_tex
	_disc_orbs = _load_plain(DISC_ORBS_PATH)
	_disc_time = _load_plain(DISC_TIME_PATH)
	_slash = _load_plain(SLASH_PATH)
	_big_digits.clear()
	for i in BonusHud.DIGITS:
		_big_digits.append(_load_plain(BIG_DIGIT_PATH % i))
	_prepare_spikes(layouts)


func wants_notice_plates() -> bool:
	return true


func draw(out: Array[Dictionary], run: BonusRun, _view_size: Vector2i,
		safe: Rect2i, _at_fn: Callable, character: int) -> void:
	var left_x := float(safe.position.x)
	var right_shift := float(safe.end.x - BASE_WIDTH)
	_draw_discs(out, run, left_x, right_shift)
	_draw_rings(out, run, left_x)
	_draw_score(out, run, right_shift)
	if run.combo.link_chain() > 0:
		_draw_link(out, run.combo.link_chain(), safe, character)


func _draw_discs(out: Array[Dictionary], run: BonusRun, left_x: float,
		right_shift: float) -> void:
	BonusHud.add_image(out, "orbs_disc", _disc_orbs, Vector2(left_x + SIDE_MARGIN, DISC_Y))
	BonusHud.add_image(out, "slash", _slash, SLASH_POS + Vector2(left_x, 0))
	_add_number_top(out, "orbs", _digits, str(maxi(run.blue_orbs, 0)),
			Vector2(left_x + ORBS_RIGHT, ORBS_TOP))
	_add_number_top(out, "quota", _digits, str(maxi(run.quota, 0)),
			Vector2(left_x + QUOTA_RIGHT, QUOTA_TOP))
	BonusHud.add_image(out, "time_disc", _disc_time, Vector2(right_shift + RIGHT_DISC_X, DISC_Y))
	var clock_text := ("%0" + str(TIME_DIGITS) + "d") % maxi(run.time_left, 0)
	_add_number_top(out, "clock", _big_digits, clock_text,
			Vector2(right_shift + TIME_RIGHT, TIME_TOP))


func _draw_rings(out: Array[Dictionary], run: BonusRun, left_x: float) -> void:
	var plate_rect := Rect2i(Vector2i(int(left_x) + RINGS_PLATE_POS.x, RINGS_PLATE_POS.y),
			Vector2i(RINGS_PLATE_W, PLATE_H))
	_add_plate(out, "rings_plate", plate_rect)
	BonusHud.add_image(out, "ring_icon", _image_top_left(_images["ring_icon"]),
			RING_ICON_POS + Vector2(left_x, 0))
	_add_number_top(out, "rings", _digits, str(maxi(run.rings, 0)),
			Vector2(left_x + RINGS_RIGHT, RINGS_TOP))


func _draw_score(out: Array[Dictionary], run: BonusRun, right_shift: float) -> void:
	var text := str(maxi(run.score, 0))
	var label := _image_top_left(_images["Active 76"])
	var label_w := (label["texture"] as Texture2D).get_width()
	var digits_w := _text_width(_digits, text)
	var digits_right := int(right_shift) + SCORE_RIGHT
	var label_x := mini(int(right_shift) + int(SCORE_LABEL_POS.x),
			digits_right - digits_w - label_w)
	var plate_right := int(right_shift) + SCORE_PLATE_RIGHT
	var plate_x := mini(int(right_shift) + SCORE_PLATE_X, label_x - SCORE_LABEL_PAD_LEFT)
	var plate_rect := Rect2i(Vector2i(plate_x, ROW_Y), Vector2i(plate_right - plate_x, PLATE_H))
	_add_plate(out, "score_plate", plate_rect)
	BonusHud.add_image(out, "score_label", label, Vector2(label_x, SCORE_LABEL_POS.y))
	_add_number_top(out, "score", _digits, text, Vector2(digits_right, SCORE_TOP))


func _draw_link(out: Array[Dictionary], chain: int, safe: Rect2i, character: int) -> void:
	var text := str(maxi(chain, 0))
	var label := _image_top_left(_images["Active 10"])
	var label_w := (label["texture"] as Texture2D).get_width()
	var digits_w := _text_width(_digits, text)
	var plate_w := maxi(LINK_PLATE_W,
			LINK_LABEL_OFFSET + label_w + LINK_LABEL_GAP + digits_w + LINK_DIGITS_RIGHT_INSET)
	@warning_ignore("integer_division")
	var cx := safe.position.x + safe.size.x / 2
	@warning_ignore("integer_division")
	var plate_x := cx - plate_w / 2
	var y := LINK_Y_TOUCH if TouchAvailability.should_show_controls() else LINK_Y_PC
	var plate_rect := Rect2i(Vector2i(plate_x, y), Vector2i(plate_w, PLATE_H))
	_add_plate(out, "chain_plate", plate_rect)
	BonusHud.add_image(out, "chain_label", label, Vector2(plate_x + LINK_LABEL_OFFSET, y - 1))
	_add_number_top(out, "chain", _digits, text,
			Vector2(plate_x + plate_w - LINK_DIGITS_RIGHT_INSET, y + 1))
	var spike_key := "sonic" if UserSettings.is_classic_hud() else _character_name(character)
	var spike: Dictionary = _spikes.get(spike_key, _spikes["sonic"])
	BonusHud.add_image(out, "chain_spike", spike,
			Vector2(plate_x + plate_w - LINK_DIGITS_RIGHT_INSET, y + LINK_SPIKE_Y_OFFSET))


func _add_plate(out: Array[Dictionary], id: String, rect: Rect2i) -> void:
	out.append({
		"id": id,
		"tex": _plate_tex.call(rect),
		"rect": Rect2(rect),
		"mod": Color.WHITE,
	})


func _prepare_spikes(layouts: HudLayout) -> void:
	_spikes.clear()
	var panel_data := PlayerAnimationData.for_object(LevelHud.PANEL_OBJECT)
	if panel_data == null or layouts == null:
		return
	var base_tex: Texture2D = panel_data.get_direction(LevelHud.PANEL_ANIM_NORMAL, 0).textures[0]
	var region := Rect2i(EffectHud.compact_spike_region(layouts))
	var base_img := base_tex.get_image().get_region(region)
	base_img.convert(Image.FORMAT_RGBA8)
	for name: String in CHARACTER_NAMES:
		if _spikes.has(name):
			continue
		var swap := layouts.emblem_swap(name)
		if swap.is_empty():
			_spikes[name] = _plain_dict(ImageTexture.create_from_image(base_img))
			continue
		var img := base_img.duplicate() as Image
		for py in img.get_height():
			for px in img.get_width():
				var c := img.get_pixel(px, py)
				if c.a > 0.0:
					var html := c.to_html(false)
					if swap.has(html):
						var repl: Color = swap[html]
						repl.a = c.a
						img.set_pixel(px, py, repl)
		_spikes[name] = _plain_dict(ImageTexture.create_from_image(img))


static func _character_name(character: int) -> String:
	return str(CHARACTER_NAMES[clampi(character, 0, CHARACTER_NAMES.size() - 1)])


static func _load_plain(path: String) -> Dictionary:
	return _plain_dict(load(path) as Texture2D)


static func _plain_dict(tex: Texture2D) -> Dictionary:
	return {"texture": tex, "hotspot": Vector2.ZERO}


static func _image_top_left(image: Dictionary) -> Dictionary:
	return {"texture": image["texture"], "hotspot": Vector2.ZERO}


static func _text_width(digits: Array[Dictionary], text: String) -> int:
	var width := 0
	for i in text.length():
		var idx := text.unicode_at(i) - "0".unicode_at(0)
		width += (digits[idx]["texture"] as Texture2D).get_width()
	return width


static func _add_number_top(out: Array[Dictionary], id: String, digits: Array[Dictionary],
		text: String, top_right: Vector2) -> void:
	var x := top_right.x
	for i in range(text.length() - 1, -1, -1):
		var digit := digits[text.unicode_at(i) - "0".unicode_at(0)]
		var tex: Texture2D = digit["texture"]
		x -= tex.get_width()
		BonusHud.add_image(out, id, _plain_dict(tex), Vector2(x, top_right.y))
