class_name LevelHud
extends CanvasLayer
## HUD del juego con los gráficos del original (A26): SCORE, TIME, RINGS y vidas.
##
## SOLO DIBUJO: lee score, rings, lives y act_time del jugador `target` y el
## tamaño de la vista de la cámara del nivel; nunca escribe en ellos. Con o sin
## HUD, la física, el orden de los ticks y los replays son idénticos.
## setup(level, player) arma los sprites; tick() se llama después de cada tick
## del nivel (level.ticked). `target` se puede cambiar en cualquier momento
## (regla 6e): cada HUD sigue a un solo jugador.
##
## Es un CanvasLayer: sus coordenadas son píxeles de la vista, enteros, y no se
## mueve con la cámara. La parte de arriba va anclada arriba a la izquierda y
## las vidas abajo a la izquierda, en 427 × 240 y en 320 × 224.
##
## Tiempo (decisión de Zuy, 2026-12-07): M'SS"CC. Con t = act_time en ticks de
## 60 Hz:
##   M  = t / 3600
##   SS = (t / 60) mod 60
##   CC = floor((t mod 60) * 100 / 60)      (división entera)
## M y SS son los de F9 #1861. El original no mostraba CC.
##
## Los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd). Gráficos y eventos: docs/DECISIONES.md, A26.

const IMAGES_DIR := PlayerAnimationData.IMAGES_DIR

## object_handle de GUI_ScoreTimeRings y GUI_Icon.
const PANEL_OBJECT := 474
const ICON_OBJECT := 388
## Glifos 0..9 de los contadores finalmask* (9 × 13). El manifiesto no guarda
## el orden de los glifos de un Counter: identificados mirando cada imagen.
const DIGIT_IMAGES := [53, 121, 2347, 2363, 2364, 2365, 2366, 2367, 2368, 2369]
const DIGIT_WIDTH := 9
const DIGIT_HEIGHT := 13
## timerdivider (1029): el signo " (8 × 6).
const DIVIDER_IMAGE := 55
## ESTIMADO: no hay glifo ' en los assets; es el primer trazo del divisor.
const APOSTROPHE_REGION := Rect2(0, 0, 5, 6)
const QUOTE_WIDTH := 8

## F9 G14 #205 / #206: animación del rótulo con anillos y sin anillos (la 1
## alterna RINGS en amarillo y en rojo, velocidad 12 en animations.json).
const PANEL_ANIM_NORMAL := 0
const PANEL_ANIM_NO_RINGS := 1
## GUI_Icon: animación 0 = Sonic, 1 = Tails, 2 = Knuckles.
const CHARACTER_ICON_ANIMS := [0, 1, 2]

# Posiciones en px de la vista.
# ESTIMADO: la capa GUI no está extraída; medidas sobre las capturas del
# original (.scratch/video_original/s030.png).
const PANEL_POS := Vector2i(7, 6)
const SCORE_RIGHT := 120
const SCORE_Y := 10
## Borde izquierdo de los minutos (el original: M"SS desde aquí).
const TIME_LEFT := 84
const TIME_Y := 26
const DIVIDER_Y := 25
const RINGS_RIGHT := 93
const RINGS_Y := 42
## F9 G257 #2388: GUI_Icon en (10, 216) y livesmaskfinal en (57, 212) con una
## vista de 224 de alto. Aquí, distancia al borde de abajo. El hotspot de un
## Counter es su esquina inferior derecha.
const ICON_X := 10
const ICON_BOTTOM_MARGIN := 8
const LIVES_RIGHT := 57
const LIVES_BOTTOM_MARGIN := 12

## Tope del dibujo: 9'59"98. El original mata al jugador a los 9:59 (#1864).
const MAX_DISPLAY_TICKS := 9 * 3600 + 59 * 60 + 59
const TICKS_PER_SECOND := 60
const TICKS_PER_MINUTE := 3600
## Por encima del decorado y los objetos.
const HUD_LAYER := 10

## Jugador cuyo estado se muestra.
var target: Player = null
## Personaje del icono (0 = Sonic; el port solo tiene a Sonic).
var character := 0

## Textos que se están mostrando.
var score_text := ""
var time_text := ""
var rings_text := ""
var lives_text := ""

var panel: Sprite2D = null
var icon: Sprite2D = null
## Un nodo por campo, con un Sprite2D por glifo.
var score_node: Node2D = null
var time_node: Node2D = null
var rings_node: Node2D = null
var lives_node: Node2D = null

var _level: Level = null
var _panel_data: PlayerAnimationData = null
var _icon_data: PlayerAnimationData = null
var _digits: Array[Texture2D] = []
var _quote: Texture2D = null
var _apostrophe: AtlasTexture = null
## Ticks que lleva el rótulo sin anillos (-1 = con anillos).
var _blink_ticks := -1


## "M'SS\"CC" para ticks de 60 Hz.
static func format_time(ticks: int) -> String:
	var t := clampi(ticks, 0, MAX_DISPLAY_TICKS)
	var minutes := t / TICKS_PER_MINUTE
	var seconds := (t / TICKS_PER_SECOND) % TICKS_PER_SECOND
	var centis := (t % TICKS_PER_SECOND) * 100 / TICKS_PER_SECOND
	return "%d'%02d\"%02d" % [minutes, seconds, centis]


## Arma el HUD y lo dibuja por primera vez. false si faltan gráficos o nivel.
func setup(p_level: Level, p_player: Player) -> bool:
	if p_level == null or p_level.camera == null:
		return false
	_level = p_level
	target = p_player
	layer = HUD_LAYER
	_panel_data = PlayerAnimationData.for_object(PANEL_OBJECT)
	_icon_data = PlayerAnimationData.for_object(ICON_OBJECT)
	if _panel_data == null or _icon_data == null:
		return false
	_digits.clear()
	for id: int in DIGIT_IMAGES:
		var tex := _load_image(id)
		if tex == null:
			return false
		_digits.append(tex)
	_quote = _load_image(DIVIDER_IMAGE)
	if _quote == null:
		return false
	_apostrophe = AtlasTexture.new()
	_apostrophe.atlas = _quote
	_apostrophe.region = APOSTROPHE_REGION
	if panel == null:
		panel = _new_sprite(self, "Panel")
		icon = _new_sprite(self, "Icon")
		score_node = _new_field("Score")
		time_node = _new_field("Time")
		rings_node = _new_field("Rings")
		lives_node = _new_field("Lives")
	_blink_ticks = -1
	_refresh()
	return true


## Un paso de dibujo, después de cada tick del nivel.
func tick() -> void:
	if _level == null or not is_instance_valid(target):
		# Sin objetivo válido el HUD se oculta (AUD-A26, hallazgo 1).
		visible = false
		return
	if target.rings > 0:
		_blink_ticks = -1
	else:
		_blink_ticks += 1
	_refresh()


## Imagen del rótulo que se está mostrando (índice dentro de su animación).
func panel_frame() -> int:
	if _blink_ticks < 0:
		return 0
	var d := _panel_data.get_direction(PANEL_ANIM_NO_RINGS, 0)
	# Fusion: cada tick suma la velocidad; cada 100 avanza una imagen.
	return (_blink_ticks * d.speed / PlayerAnimator.FRAME_STEP) % d.frame_count()


func _refresh() -> void:
	visible = is_instance_valid(target)
	if not visible:
		return
	var view := _level.camera.screen_size()

	var anim := PANEL_ANIM_NORMAL if _blink_ticks < 0 else PANEL_ANIM_NO_RINGS
	var d := _panel_data.get_direction(anim, 0)
	_show_frame(panel, d, panel_frame(), PANEL_POS)
	var icon_anim: int = CHARACTER_ICON_ANIMS[clampi(character, 0, CHARACTER_ICON_ANIMS.size() - 1)]
	_show_frame(icon, _icon_data.get_direction(icon_anim, 0), 0,
			Vector2i(ICON_X, view.y - ICON_BOTTOM_MARGIN))

	var text := str(maxi(target.score, 0))
	if text != score_text:
		score_text = text
		_write(score_node, text, SCORE_RIGHT - text.length() * DIGIT_WIDTH, SCORE_Y)
	text = format_time(target.act_time)
	if text != time_text:
		time_text = text
		_write(time_node, text, TIME_LEFT, TIME_Y)
	text = str(maxi(target.rings, 0))
	if text != rings_text:
		rings_text = text
		_write(rings_node, text, RINGS_RIGHT - text.length() * DIGIT_WIDTH, RINGS_Y)
	text = str(maxi(target.lives, 0))
	if text != lives_text:
		lives_text = text
		_write(lives_node, text, LIVES_RIGHT - text.length() * DIGIT_WIDTH, 0)
	lives_node.position = Vector2(0, view.y - LIVES_BOTTOM_MARGIN - DIGIT_HEIGHT)


## Dibuja text (dígitos, ' y ") de izquierda a derecha desde (x, y).
func _write(field: Node2D, text: String, x: int, y: int) -> void:
	while field.get_child_count() < text.length():
		_new_sprite(field, "Glyph%d" % field.get_child_count())
	var cursor := x
	for i in field.get_child_count():
		var sprite := field.get_child(i) as Sprite2D
		sprite.visible = i < text.length()
		if not sprite.visible:
			continue
		var c := text[i]
		if c == "'":
			sprite.texture = _apostrophe
			sprite.position = Vector2(cursor, DIVIDER_Y)
			cursor += int(APOSTROPHE_REGION.size.x)
		elif c == "\"":
			sprite.texture = _quote
			sprite.position = Vector2(cursor, DIVIDER_Y)
			cursor += QUOTE_WIDTH
		else:
			sprite.texture = _digits[c.to_int()]
			sprite.position = Vector2(cursor, y)
			cursor += DIGIT_WIDTH


## pos es el hotspot.
func _show_frame(sprite: Sprite2D, d: PlayerAnimationData.Direction, frame: int, pos: Vector2i) -> void:
	sprite.texture = d.textures[frame]
	sprite.position = Vector2(pos - d.hotspots[frame])


func _new_field(node_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	add_child(node)
	return node


func _new_sprite(parent: Node, node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
	return sprite


func _load_image(id: int) -> Texture2D:
	var tex: Texture2D = load(IMAGES_DIR.path_join("%d.png" % id))
	if tex == null:
		push_error("LevelHud: no se pudo cargar %d.png" % id)
	return tex
