extends RefCounted
## A581: pantalla del selector de fases de bonus. Guía:
## docs/eventos/bonus-stages.md, §1.2.

const SCENE := "res://levels/bonus_stages/bonus_select_screen.tscn"
const VIEW := Vector2i(427, 240)
const WIDE := Vector2i(533, 240)
const RECORDS := [
	{"best_link": 12, "best_score": 3400, "best_orbs": 50}, {}, {},
	{"best_link": 5, "best_score": 1000, "best_orbs": 20},
]
## Cifras 0..9 de los contadores (imágenes del .mfa).
const DIGITS := [53, 121, 2347, 2363, 2364, 2365, 2366, 2367, 2368, 2369]
const PORTRAITS := {
	PhysicsConstants.CHARACTER_SONIC: [8872, 1220],
	PhysicsConstants.CHARACTER_TAILS: [7696, 7697],
	PhysicsConstants.CHARACTER_KNUCKLES: [758, 605],
}
const CURSOR_IMAGE := 9817
const BACKGROUNDS := [2139, 2140, 2141, 2142, 2143, 2146, 1403]


static func _screen(only: Array, character := PhysicsConstants.CHARACTER_SONIC,
		view := VIEW) -> BonusSelectScreen:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	var emeralds: Array[bool] = []
	for i in BonusSelect.SLOT_COUNT:
		emeralds.append(i in only)
	var screen: BonusSelectScreen = (load(SCENE) as PackedScene).instantiate()
	screen.setup(character, emeralds, RECORDS, view)
	return screen


static func _close(screen: BonusSelectScreen) -> void:
	screen.audio.stop_music()
	screen.free()
	TouchAvailability.reset_runtime_state()


static func _pad(screen: BonusSelectScreen, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	screen.handle_input(event)


static func _tap(screen: BonusSelectScreen, at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		screen.handle_input(event)


## Fases emitidas tras avanzar de sobra.
static func _run(screen: BonusSelectScreen) -> Array[int]:
	var out: Array[int] = []
	var note := func(phase: int) -> void: out.append(phase)
	screen.chosen.connect(note)
	for i in 120:
		screen.step()
	screen.chosen.disconnect(note)
	return out


static func _drawn(screen: BonusSelectScreen, image: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for blit in screen.view.blits():
		if blit["image"] == image:
			out.append(blit["rect"])
	return out


## El número que pinta el contador cuya base está en 'bottom'.
static func _number(screen: BonusSelectScreen, bottom: int) -> String:
	var found: Array = []
	for blit in screen.view.blits():
		var digit := DIGITS.find(blit["image"])
		if digit >= 0 and int(blit["rect"].end.y) == bottom:
			found.append([blit["rect"].position.x, str(digit)])
	found.sort()
	return "".join(found.map(func(entry: Array) -> String: return entry[1]))


static func _records(screen: BonusSelectScreen) -> Array[String]:
	return [_number(screen, 154), _number(screen, 174), _number(screen, 196)]


func test_abre_con_los_tres_personajes() -> Variant:
	for character: int in PORTRAITS:
		var screen := _screen([0, 3], character)
		screen.step()
		var portraits := 0
		for other: int in PORTRAITS:
			for image: int in PORTRAITS[other]:
				var found := _drawn(screen, image).size()
				portraits += found
				if found > 0 and other != character:
					_close(screen)
					return "personaje %d: retrato de %d" % [character, other]
		var music := screen.audio.current_music_id()
		var cursor := _drawn(screen, CURSOR_IMAGE)
		_close(screen)
		if portraits != 1:
			return "personaje %d: %d retratos" % [character, portraits]
		if music == "" or music != AudioCatalog.find_id(BonusSelectScreen.MUSIC):
			return "música: '%s'" % music
		if cursor.size() != 1 or cursor[0].position != Vector2(72 + 50 - 11, 94 - 4):
			return "cursor en %s" % [cursor]
	return true


func test_sin_esmeralda_se_ve_bloqueada() -> Variant:
	var screen := _screen([0, 3])
	var mods: Array[Color] = []
	var positions: Array[Vector2] = []
	for i in BonusSelect.SLOT_COUNT:
		var piece := screen.view.slot_piece(i)
		mods.append(piece.blits()[0]["mod"])
		positions.append(piece.position)
	_close(screen)
	for i in BonusSelect.SLOT_COUNT:
		var expected := Color.WHITE if i in [0, 3] else BonusSelectView.LOCKED_MODULATE
		if mods[i] != expected:
			return "casilla %d con %s" % [i, mods[i]]
	if positions[0] != Vector2(122, 74) or positions[6] != Vector2(303, 74):
		return "casillas en %s" % [positions]
	return true


func test_con_mando_solo_1_y_4_y_records_del_cursor() -> Variant:
	var screen := _screen([0, 3])
	screen.step()
	var first := _records(screen)
	_pad(screen, JOY_BUTTON_DPAD_RIGHT)
	var cursor := screen.select.cursor
	var second := _records(screen)
	_pad(screen, JOY_BUTTON_DPAD_RIGHT)
	var stays := screen.select.cursor
	_pad(screen, JOY_BUTTON_DPAD_LEFT)
	var back := screen.select.cursor
	var blips := screen.played.count(BonusSelectScreen.SND_MOVE)
	_pad(screen, JOY_BUTTON_DPAD_RIGHT)
	_pad(screen, JOY_BUTTON_A)
	_pad(screen, JOY_BUTTON_A)
	_pad(screen, JOY_BUTTON_DPAD_LEFT)
	var music := screen.audio.current_music_id()
	var phases := _run(screen)
	var alpha := screen.fade_rect().color.a
	var enters := screen.played.count(BonusSelectScreen.SND_ENTER)
	_close(screen)
	if first != ["12", "3400", "50"] or second != ["5", "1000", "20"]:
		return "récords %s y %s" % [first, second]
	if cursor != 3 or stays != 3 or back != 0 or blips != 2:
		return "cursor %d, %d, %d; %d blips" % [cursor, stays, back, blips]
	if phases != [4] or enters != 1 or alpha != 1.0 or music != "":
		return "fases %s, %d EnterSS, fundido %f, música '%s'" % [phases, enters, alpha, music]
	return true


func test_tocando_una_bloqueada_solo_avisa() -> Variant:
	for slot in [1, 2, 4, 5, 6]:
		var screen := _screen([0, 3])
		_tap(screen, screen.view.slot_piece(slot).position)
		var blinking := screen.view.is_blinking()
		var phases := _run(screen)
		var sounds := screen.played.slice(1)
		var cursor := screen.select.cursor
		_close(screen)
		if blinking or not phases.is_empty() or cursor != 0 or sounds != [MenuAudio.SND_CURSOR]:
			return "casilla %d: fases %s, cursor %d, sonidos %s" % [slot, phases, cursor, sounds]
	return true


func test_tocando_1_y_4_suena_parpadea_y_entra() -> Variant:
	for slot: int in [0, 3]:
		var screen := _screen([0, 3])
		var cursor_before := _drawn(screen, CURSOR_IMAGE).size()
		var at: Vector2 = screen.view.slot_piece(slot).position
		_tap(screen, at)
		var sounds := screen.played.slice(1)
		var blinking := screen.view.is_blinking()
		var lit: Color = screen.view.slot_piece(slot).blits()[0]["mod"]
		screen.step()
		var cursor := _drawn(screen, CURSOR_IMAGE).size()
		var early := screen.fade_rect().visible
		_tap(screen, at)
		var phases := _run(screen)
		_close(screen)
		if sounds != [BonusSelectScreen.SND_ENTER] or not blinking \
				or lit != BonusSelectView.LIT_MODULATE or early:
			return "casilla %d: %s, parpadeo %s %s, fundido antes %s" % [
					slot, sounds, blinking, lit, early]
		if cursor != 0:
			return "en táctil queda el cursor (%d antes del toque)" % cursor_before
		if phases != [slot + 1]:
			return "casilla %d: fases %s" % [slot, phases]
	return true


func test_en_pantalla_ancha_cubre_y_queda_centrada() -> Variant:
	for view: Vector2i in [VIEW, WIDE, Vector2i(576, 240), Vector2i(320, 224)]:
		var screen := _screen([0, 1, 2, 3, 4, 5, 6], PhysicsConstants.CHARACTER_SONIC, view)
		var problem := ""
		var shift := 0 if view.x == 320 else 50 + floori((view.x - 427) / 2.0)
		if screen.view.slot_piece(0).position != Vector2(72 + shift, 74):
			problem = "casilla 1 en %s" % screen.view.slot_piece(0).position
		for tick in 700:
			screen.step()
			if tick % 70 != 0:
				continue
			for image: int in [BACKGROUNDS[0], 2107, 2108, 2109, 2110]:
				var rects := _drawn(screen, image)
				rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
				var right := 0.0
				for rect in rects:
					if rect.position.x <= right:
						right = maxf(right, rect.end.x)
					if rect.size.x != (512.0 if image == BACKGROUNDS[0] else 320.0):
						problem = "fondo %d estirado" % image
				if right < view.x:
					problem = "fondo %d llega a %d" % [image, right]
		_close(screen)
		if problem != "":
			return "%s: %s" % [view, problem]
	return true


## Bajo el frame (224) no queda fondo oscuro: franja lisa a todo el ancho,
## encima de los fondos y debajo del velo (imagen 8686) y lo demás.
func test_franja_inferior_bajo_el_frame() -> Variant:
	for view: Vector2i in [VIEW, WIDE]:
		var screen := _screen([0, 3], PhysicsConstants.CHARACTER_SONIC, view)
		var blits := screen.view.blits()
		_close(screen)
		var images := blits.map(func(blit: Dictionary) -> int: return blit["image"])
		var strip := images.find(-1)
		if strip < 0 or images.count(-1) != 1:
			return "%s: %d franjas" % [view, images.count(-1)]
		if blits[strip]["rect"] != Rect2(0, 224, view.x, 16) \
				or not blits[strip]["mod"].is_equal_approx(Color8(248, 252, 248)):
			return "%s: franja %s %s" % [view, blits[strip]["rect"], blits[strip]["mod"]]
		var last_background := -1
		for i in images.size():
			if images[i] in BACKGROUNDS or images[i] in [2107, 2108, 2109, 2110]:
				last_background = i
		if strip < last_background or strip > images.find(8686):
			return "%s: franja en la posición %d (fondos hasta %d, velo %d)" % [
					view, strip, last_background, images.find(8686)]
	return true


func test_el_fondo_sigue_al_cursor() -> Variant:
	var screen := _screen([0, 3])
	var before := _drawn(screen, BACKGROUNDS[0]).size()
	_pad(screen, JOY_BUTTON_DPAD_RIGHT)
	var old := _drawn(screen, BACKGROUNDS[0]).size()
	var now := _drawn(screen, BACKGROUNDS[3]).size()
	_close(screen)
	if before == 0 or old != 0 or now == 0:
		return "fondos %d, %d, %d" % [before, old, now]
	return true
