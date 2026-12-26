extends RefCounted
## A26: HUD con los gráficos del original. Solo dibujo.

const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const MODOS := preload("res://engine/tests/test_a3_modos.gd")
const A22 := preload("res://engine/tests/test_a22_replays.gd")
const SCREEN_4_3 := Vector2i(320, 224)
const SCREEN_16_9 := Vector2i(427, 240)

## Imagen -> glifo, escrito aparte del HUD.
const GLYPHS := {
	"53": "0", "121": "1", "2347": "2", "2363": "3", "2364": "4",
	"2365": "5", "2366": "6", "2367": "7", "2368": "8", "2369": "9", "55": "\"",
	"glyph_apostrophe": "'",
}


## Lo que se ve en un campo, leído de las texturas de sus sprites.
static func _read(field: Node2D) -> String:
	var out := ""
	for sprite: Sprite2D in field.get_children():
		if not sprite.visible:
			continue
		var atlas := sprite.texture as AtlasTexture
		if atlas != null:
			out += "'" if atlas.atlas.resource_path.get_file() == "55.png" else "?"
		else:
			out += str(GLYPHS.get(sprite.texture.resource_path.get_file().get_basename(), "?"))
	return out


static func _scene(screen: Vector2i, source: InputSource, packed: PackedScene = SCENE_1) -> Node2D:
	var sc: Node2D = packed.instantiate()
	sc.setup(screen, true, source)
	return sc


# a) TIME: M'SS"CC desde los ticks de 60 Hz.
func test_a_formato_del_tiempo() -> Variant:
	var cases := {
		0: "0'00\"00", 1: "0'00\"01", 40: "0'00\"66", 59: "0'00\"98", 60: "0'01\"00",
		3599: "0'59\"98", 3600: "1'00\"00", 35940: "9'59\"00", 35999: "9'59\"98",
		36000: "9'59\"98", 999999: "9'59\"98", -5: "0'00\"00",
	}
	for ticks: int in cases:
		var got := LevelHud.format_time(ticks)
		if got != cases[ticks]:
			return "%d ticks: %s, esperado %s" % [ticks, got, cases[ticks]]
	return true


# a) El HUD de la escena dibuja el act_time del jugador, con sus glifos.
func test_a_tiempo_en_pantalla() -> Variant:
	var sc := _scene(SCREEN_16_9, ReplayInput.new())
	var hud: LevelHud = sc.hud
	var first := _read(hud.time_node)
	for i in 59:
		sc.level.tick()
	var after := _read(hud.time_node)
	var act_time: int = sc.player.act_time
	sc.free()
	if first != "0'00\"00" or act_time != 59 or after != "0'00\"98":
		return "al empezar %s, tras %d ticks %s" % [first, act_time, after]
	return true


# b) RINGS, SCORE y vidas siguen al nivel tras recoger anillos (recorrido del
# replay de ejemplo).
func test_b_anillos_puntos_y_vidas() -> Variant:
	for packed: PackedScene in [SCENE_1, SCENE_2]:
		var sc := _scene(SCREEN_4_3, ReplayInput.new(), packed)
		var ok: bool = sc.hud != null and sc.hud.target == sc.player
		sc.free()
		if not ok:
			return "%s no crea el HUD sobre su jugador" % packed.resource_path
	var input := A22._example_input()
	var sc := _scene(SCREEN_4_3, input)
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	var error := ""
	for i in input.frames.size():
		sc.level.tick()
		if hud.rings_text != str(p.rings) or _read(hud.rings_node) != str(p.rings):
			error = "tick %d: RINGS %s, jugador %d" % [i + 1, _read(hud.rings_node), p.rings]
			break
	var rings := p.rings
	if error == "" and rings < 2:
		error = "el recorrido solo recogió %d anillos" % rings
	if error == "":
		p.score = 12340
		p.lives = 12
		hud.tick()
		if _read(hud.score_node) != "12340" or _read(hud.lives_node) != "12":
			error = "SCORE %s, vidas %s" % [_read(hud.score_node), _read(hud.lives_node)]
		p.score = 100
		hud.tick()
		if error == "" and _read(hud.score_node) != "100":
			error = "SCORE no oculta los glifos sobrantes: %s" % _read(hud.score_node)
	sc.free()
	return true if error == "" else error


## Imagen original de la que sale el rótulo que se ve.
static func _panel_file(hud: LevelHud) -> String:
	var d := PlayerAnimationData.for_object(LevelHud.PANEL_OBJECT).get_direction(LevelHud.PANEL_ANIM_NO_RINGS, 0)
	for texture: Texture2D in d.textures:
		if hud.panel.texture == hud._panel_base(texture):
			return texture.resource_path.get_file()
	return "otra"


# c) Sin anillos, RINGS alterna amarillo (7847) y rojo (1964) con velocidad 12
# (F9 #206, animación 1 de GUI_ScoreTimeRings).
func test_c_parpadeo_sin_anillos() -> Variant:
	var sc := _scene(SCREEN_16_9, ReplayInput.new())
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	p.rings = 5
	hud.tick()
	var error := ""
	if _panel_file(hud) != "7847.png":
		error = "con anillos: %s" % _panel_file(hud)
	p.rings = 0
	var changes: Array[int] = []
	var previous := "7847.png"
	for n in 60:
		hud.tick()
		var file := _panel_file(hud)
		if file != "7847.png" and file != "1964.png":
			error = "imagen inesperada %s" % file
		if file != previous:
			changes.append(n)
		previous = file
	# Cambia cada vez que n * 12 cruza un múltiplo de 100.
	var want: Array[int] = [9, 17, 25, 34, 42, 50, 59]
	if error == "" and changes != want:
		error = "cambios en %s, esperado %s" % [str(changes), str(want)]
	p.rings = 1
	hud.tick()
	if error == "" and _panel_file(hud) != "7847.png":
		error = "al recoger un anillo no vuelve al amarillo"
	# El parpadeo empieza de cero la siguiente vez.
	p.rings = 0
	hud.tick()
	if error == "" and hud.panel_frame() != 0:
		error = "el parpadeo no se reinicia"
	sc.free()
	return true if error == "" else error


## "" si todos los sprites visibles caben en la vista, en píxeles enteros.
static func _outside(hud: LevelHud, view: Vector2i) -> String:
	var sprites: Array[Sprite2D] = [hud.panel, hud.icon]
	for field: Node2D in [hud.score_node, hud.time_node, hud.rings_node, hud.lives_node]:
		for sprite: Sprite2D in field.get_children():
			if sprite.visible:
				sprites.append(sprite)
	for sprite in sprites:
		var pos := sprite.position
		if sprite.get_parent() != hud:
			pos += (sprite.get_parent() as Node2D).position
		var rect := Rect2(pos, sprite.texture.get_size())
		if pos != pos.round() or not Rect2(Vector2.ZERO, Vector2(view)).encloses(rect):
			return "%s/%s en %s" % [sprite.get_parent().name, sprite.name, str(rect)]
	return ""


# d) Dentro de la vista en los dos modos; arriba a la izquierda y las vidas
# abajo a la izquierda.
func test_d_dentro_de_la_vista() -> Variant:
	for view: Vector2i in [SCREEN_16_9, SCREEN_4_3]:
		var sc := _scene(view, ReplayInput.new())
		var hud: LevelHud = sc.hud
		var p: Player = sc.player
		p.score = 9999999
		p.rings = 999
		p.lives = 99
		p.act_time = 35999
		hud.tick()
		var error := _outside(hud, view)
		var icon_bottom := hud.icon.position.y + hud.icon.texture.get_size().y
		var lives_bottom := hud.lives_node.position.y + LevelHud.DIGIT_HEIGHT
		# A29: el rótulo sale de gui.json (7, 5); A26 lo había medido en (7, 6).
		if error == "" and (hud.panel.position != Vector2(7, 5) or hud.icon.position.x != 10.0 \
				or icon_bottom != view.y - 7 or lives_bottom != view.y - 12):
			error = "rótulo %s, icono %s (abajo %d), vidas abajo %d" % [
				str(hud.panel.position), str(hud.icon.position), icon_bottom, lives_bottom]
		sc.free()
		if error != "":
			return "%s: %s" % [str(view), error]
	return true


# Regla 6e: el HUD sigue al target asignado, no a "el jugador".
func test_target_asignable() -> Variant:
	var sc := _scene(SCREEN_16_9, ReplayInput.new())
	var hud: LevelHud = sc.hud
	var other: Player = sc.level.add_player(ReplayInput.new(), 381, -915)
	sc.player.rings = 3
	other.rings = 47
	hud.target = other
	hud.tick()
	var shown := _read(hud.rings_node)
	hud.target = null
	hud.tick()
	var hidden := not hud.visible
	sc.free()
	if not hidden:
		return "el HUD sigue visible sin target"
	return true if shown == "47" else "RINGS %s, esperado 47" % shown


## [hash, x_sub, y_sub, anillos] del replay de ejemplo, con o sin HUD.
static func _run_example(with_hud: bool, scene_decor := false) -> Array:
	var f := ReplayFile.new()
	if not f.load(A22._example_path()):
		return [f.error_message]
	var sc: Node2D = SCENE_1.instantiate()
	# scene_decor: la escena crea su propio HUD (cableado real, AUD-A26 hallazgo 2).
	sc.setup(f.screen, scene_decor, ReplayInput.new(f.frames))
	sc.level.rng_seed = f.rng_seed
	var hud: LevelHud = null
	if with_hud:
		hud = LevelHud.new()
		sc.add_child(hud)
		if not hud.setup(sc.level, sc.player):
			sc.free()
			return ["setup falló"]
		sc.level.ticked.connect(hud.tick)
	var h := 0
	for i in f.frames.size():
		sc.level.tick()
		h = MODOS._hash_step(h, sc.player)
	var out := [h, sc.player.x_sub, sc.player.y_sub, sc.player.rings]
	sc.free()
	return out


# e) Con HUD y sin HUD, el replay de ejemplo da el mismo hash.
func test_e_el_hud_no_cambia_el_replay() -> Variant:
	var without := _run_example(false)
	var with_hud := _run_example(true)
	if without.size() != 4 or without != with_hud:
		return "sin HUD %s, con HUD %s" % [str(without), str(with_hud)]
	var f := ReplayFile.new()
	f.load(A22._example_path())
	if with_hud[0] != f.final_hash:
		return "hash %d, el archivo dice %d" % [with_hud[0], f.final_hash]
	var scene_hud := _run_example(false, true)
	if scene_hud != without:
		return "con la escena decorada %s, sin HUD %s" % [str(scene_hud), str(without)]
	return true
