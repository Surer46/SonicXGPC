class_name EffectHud
extends Node2D
## Grupo de efectos del HUD (A566): qué lleva puesto el jugador, con el estilo de
## UserSettings.effect_hud_style.
##
##   CLASSIC  barra vertical con los siete iconos.
##   COMPACT  una fila: placa, escudo, zapatillas/pluma, invencible y la púa del
##            rótulo RINGS. Va arriba, en el lado de effect_hud_side, y se aparta
##            de lo que ocupe su sitio.
##   NO_HUD   nada.
##
## Solo dibujo. LevelHud le pasa la vista, los márgenes, el desplazamiento y los
## rectángulos ocupados.

## Opacidad de los iconos de efecto apagados. La demo original usa 28/128, pero
## sobre fondos claros se perdían entre la malla; 56/128 (44 %) lo eligió Zuy (A74).
const EFFECT_OFF_ALPHA := 56.0 / 128.0
## Fila compacta: distancia al borde derecho, hueco hasta la pausa, paso bajo
## RINGS y aire que deja al apartarse.
const EDGE_MARGIN := 4
const PAUSE_GAP := 4
const ROW_STEP := 16
const AVOID_GAP := 2

## CLASSIC: fondo de la barra y un Sprite2D por efecto, por "id".
var bar: HudPlate = null
var icons := {}
## COMPACT.
var compact_plate: HudPlate = null
var shield_icon: Sprite2D = null
## Zapatillas y pluma comparten hueco: con las dos, media de cada una.
var shoes_icon: Sprite2D = null
var feather_icon: Sprite2D = null
var invincible_icon: Sprite2D = null
var spike: Sprite2D = null
## Rectángulo que ocupa el estilo activo; vacío en NO_HUD.
var rect := Rect2i()

var _layouts: HudLayout = null
## Entradas del último cálculo de sitio y su resultado.
var _place_key: Array = []
var _placed := Vector2i.ZERO


## false si falta alguna imagen.
func setup(layouts: HudLayout) -> bool:
	_layouts = layouts
	bar = _new_plate("EffectBar", "barra")
	for effect: Dictionary in layouts.data["efectos"]["iconos"]:
		var id := str(effect["id"])
		var path := str(effect["textura"])
		var tex: Texture2D = load(path) if not path.is_empty() else null
		if tex == null:
			push_error("EffectHud: no se pudo cargar %s" % path)
			return false
		var sprite := _new_sprite("Effect_%s" % id)
		sprite.texture = tex
		sprite.modulate = _icon_color(false)
		icons[id] = sprite
	compact_plate = _new_plate("CompactPlate", "placa")
	shield_icon = _new_sprite("CompactShield")
	shoes_icon = _new_sprite("CompactShoes")
	feather_icon = _new_sprite("CompactFeather")
	invincible_icon = _new_sprite("CompactInvincible")
	spike = _new_sprite("CompactSpike")
	spike.region_enabled = true
	spike.region_rect = compact_spike_region(layouts)
	return true


static func style() -> UserSettings.EffectHudStyle:
	return UserSettings.active().effect_hud_style


## Ids de los efectos que el jugador tiene activos. Solo lee su estado.
static func active_effects(p: Object) -> Array[String]:
	var out: Array[String] = []
	if p == null:
		return out
	if not (p is Player):
		return out
	var pl := p as Player
	match pl.shield:
		PlayerHealth.SHIELD_NORMAL:
			out.append("escudo")
		PlayerHealth.SHIELD_FIRE:
			out.append("escudo_fuego")
		PlayerHealth.SHIELD_AQUA:
			out.append("escudo_agua")
		PlayerHealth.SHIELD_LIGHTNING:
			out.append("escudo_rayo")
	if pl.invincible:
		out.append("invencible")
	if pl.speed_shoes:
		out.append("zapatillas")
	if pl.feather:
		out.append("pluma")
	return out


## Zona de la púa del rótulo RINGS dentro de la imagen del rótulo.
static func compact_spike_region(layouts: HudLayout) -> Rect2:
	var r: Array = layouts.data["efectos"]["compacta"]["pua_region"]
	return Rect2(int(r[0]), int(r[1]), int(r[2]), int(r[3]))


## Fila compacta entera respecto a la esquina de su placa: la púa sobresale.
static func compact_bounds(layouts: HudLayout) -> Rect2i:
	var spec: Dictionary = layouts.data["efectos"]["compacta"]
	var plate := Rect2i(0, 0, int(spec["ancho"]), int(spec["alto"]))
	var tip := Vector2i(int(spec["pua"][0]), int(spec["pua"][1]))
	return plate.merge(Rect2i(tip, Vector2i(compact_spike_region(layouts).size)))


## Sitio de fábrica de la placa. left_at: x de las placas e y de la de RINGS;
## score_y: altura de la de SCORE; pause: el botón de pausa (vacío si no hay).
static func compact_home(layouts: HudLayout, side: UserSettings.EffectHudSide, safe: Rect2i,
		left_at: Vector2i, score_y: int, pause: Rect2i) -> Vector2i:
	if side == UserSettings.EffectHudSide.TOP_LEFT:
		return left_at + Vector2i(0, ROW_STEP)
	var spec: Dictionary = layouts.data["efectos"]["compacta"]
	var width := int(spec["ancho"])
	if pause.has_area():
		@warning_ignore("integer_division")
		var y := pause.position.y + (pause.size.y - int(spec["alto"])) / 2
		return Vector2i(pause.position.x - PAUSE_GAP - width, y)
	return Vector2i(safe.end.x - EDGE_MARGIN - width, score_y)


## Sitio para un rectángulo de `size` que quiere estar en `home` sin pisar lo
## ocupado: se corre en horizontal (primero hacia el centro: a la izquierda si
## leftward) y, si a esa altura no cabe, baja lo justo. Sin ningún sitio, home.
static func place(view: Rect2i, size: Vector2i, home: Vector2i, occupied: Array[Rect2i],
		leftward: bool) -> Vector2i:
	var max_x := maxi(view.position.x, view.end.x - size.x)
	var max_y := maxi(view.position.y, view.end.y - size.y)
	var start := Vector2i(clampi(home.x, view.position.x, max_x),
			clampi(home.y, view.position.y, max_y))
	var y := start.y
	while y <= max_y:
		var next_y := view.end.y
		for to_left: bool in [leftward, not leftward]:
			var x := start.x
			while x >= view.position.x and x <= max_x:
				var area := Rect2i(Vector2i(x, y), size)
				var moved := x
				for other in occupied:
					if not area.intersects(other):
						continue
					moved = mini(moved, other.position.x - AVOID_GAP - size.x) if to_left \
							else maxi(moved, other.end.x + AVOID_GAP)
					next_y = mini(next_y, other.end.y + AVOID_GAP)
				if moved == x:
					return Vector2i(x, y)
				x = moved
		y = next_y
	return start


## CLASSIC: columna de iconos, encendidos los activos. `at` es su esquina.
func show_bar(target: Object, spec: Dictionary, at: Vector2i) -> void:
	_show_style(UserSettings.EffectHudStyle.CLASSIC)
	var width := int(spec["ancho"])
	var step := int(spec["paso"])
	var margin := int(spec["margen"])
	var active := active_effects(target)
	var slot := 0
	for id: String in icons:
		var sprite: Sprite2D = icons[id]
		sprite.modulate = _icon_color(active.has(id))
		var size := Vector2i(sprite.texture.get_size())
		sprite.position = Vector2(at + Vector2i((width - size.x) / 2, margin + slot * step + (step - size.y) / 2))
		slot += 1
	bar.rect = Rect2i(at, Vector2i(width, 2 * margin + slot * step))
	rect = bar.rect


## COMPACT: home es el sitio de fábrica de la placa, ya con el desplazamiento del
## usuario; panel, la imagen del rótulo con el color que toque.
func show_compact(target: Object, safe: Rect2i, home: Vector2i, occupied: Array[Rect2i],
		leftward: bool, panel: Texture2D) -> void:
	_show_style(UserSettings.EffectHudStyle.COMPACT)
	var bounds := compact_bounds(_layouts)
	var key := [safe, home, occupied, leftward]
	if key != _place_key:
		_place_key = key
		_placed = place(safe, bounds.size, home + bounds.position, occupied, leftward) - bounds.position
	var spec: Dictionary = _layouts.data["efectos"]["compacta"]
	compact_plate.rect = Rect2i(_placed, Vector2i(int(spec["ancho"]), int(spec["alto"])))
	rect = Rect2i(_placed + bounds.position, bounds.size)
	spike.texture = panel
	spike.position = Vector2(_placed + Vector2i(int(spec["pua"][0]), int(spec["pua"][1])))

	var active := active_effects(target)
	var shield := "escudo"
	for id in active:
		if id.begins_with("escudo"):
			shield = id
	var slots: Array = spec["huecos"]
	var first := _placed + Vector2i(int(slots[0]), 0)
	var second := _placed + Vector2i(int(slots[1]), 0)
	var third := _placed + Vector2i(int(slots[2]), 0)
	_show_icon(shield_icon, shield, active.has(shield), first)
	_show_icon(invincible_icon, "invencible", active.has("invencible"), third)

	var shoes := active.has("zapatillas")
	var feather := active.has("pluma")
	_show_icon(shoes_icon, "zapatillas", shoes, second)
	_show_icon(feather_icon, "pluma", feather, second)
	shoes_icon.visible = shoes or not feather
	feather_icon.visible = feather
	var size := shoes_icon.texture.get_size()
	var half := floorf(size.x / 2.0)
	shoes_icon.region_enabled = shoes and feather
	feather_icon.region_enabled = shoes and feather
	if shoes and feather:
		shoes_icon.region_rect = Rect2(0, 0, half, size.y)
		feather_icon.region_rect = Rect2(half, 0, size.x - half, size.y)
		feather_icon.position.x += half


func show_nothing() -> void:
	_show_style(UserSettings.EffectHudStyle.NO_HUD)
	rect = Rect2i()


func _show_style(shown: UserSettings.EffectHudStyle) -> void:
	var classic := shown == UserSettings.EffectHudStyle.CLASSIC
	var compact := shown == UserSettings.EffectHudStyle.COMPACT
	bar.visible = classic
	for id: String in icons:
		(icons[id] as Sprite2D).visible = classic
	for node: CanvasItem in [compact_plate, shield_icon, shoes_icon, feather_icon,
			invincible_icon, spike]:
		node.visible = compact


func _show_icon(sprite: Sprite2D, id: String, on: bool, at: Vector2i) -> void:
	sprite.texture = (icons[id] as Sprite2D).texture
	sprite.modulate = _icon_color(on)
	sprite.position = Vector2(at)


static func _icon_color(on: bool) -> Color:
	return Color.WHITE if on else Color(1.0, 1.0, 1.0, EFFECT_OFF_ALPHA)


func _new_plate(node_name: String, style_name: String) -> HudPlate:
	var plate := HudPlate.new()
	plate.name = node_name
	plate.set_style(_layouts.style(style_name))
	add_child(plate)
	return plate


func _new_sprite(node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite
