extends RefCounted
## A80: púas del rótulo (SCORE/TIME/RINGS) y del icono de vidas según el
## personaje (PLUS) o siempre las azules de la imagen original (CLASSIC). Solo
## dibujo: solo toca port/engine/presentation/hud.

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCREEN := Vector2i(427, 240)
const LAYOUTS := "res://engine/presentation/hud/hud_layouts.json"
## GUI_ScoreTimeRings (rótulos) y GUI_Icon (vidas).
const PANEL := 474
const ICONO := 388

static func _scene() -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(SCREEN, true, ReplayInput.new())
	return sc

## "emblema" de hud_layouts.json: colores de origen de las púas y los de cada
## personaje.
static func _emblema() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS))
	return (data as Dictionary).get("emblema", {}) as Dictionary

## Colores opacos de `textura` -> cuántos píxeles tiene cada uno. Trabaja sobre
## una copia de la imagen: leer una textura no puede alterarla.
static func _colors(tex: Texture2D) -> Dictionary:
	var image := tex.get_image().duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	var out := {}
	for y in image.get_height():
		for x in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.5:
				var html := c.to_html(false)
				out[html] = int(out.get(html, 0)) + 1
	return out

static func _hud(hud: LevelHud, hijo: int, estilo: int) -> void:
	hud.character = hijo
	hud.style = estilo
	hud.tick()

## "" si `got` es el recoloreado PLUS de `base`: cada color de origen pasa a su
## reemplazo (que puede ser un color que la imagen ya tenía, p. ej. el de la
## cara) y todo lo demás —letras, barras, cara— conserva sus píxeles. Mensaje de
## error en otro caso.
static func _check_recolor(base: Dictionary, got: Dictionary, origen: Array, nuevos: Array) -> String:
	var esperado := {}
	for html in base.keys():
		var destino := str(html)
		var i := origen.find(html)
		if i >= 0 and i < nuevos.size() and str(nuevos[i]) != destino:
			destino = str(nuevos[i])
		esperado[destino] = int(esperado.get(destino, 0)) + int(base[html])
	for html in esperado.keys():
		if int(got.get(html, 0)) != int(esperado[html]):
			return "color %s: %d px, esperado %d" % [html, int(got.get(html, 0)), int(esperado[html])]
	for html in got.keys():
		if not esperado.has(html):
			return "color de más %s: %d px" % [html, int(got[html])]
	return ""

## "" si la textura dibujada (`dibujada`) es la esperada para `nombre` y
## `estilo` a partir de la imagen original `base`. Mensaje de error en otro caso.
static func _check_drawn(dibujada: Texture2D, base: Texture2D, nombre: String, estilo: int) -> String:
	var base_colors := _colors(base)
	var got := _colors(dibujada)
	if estilo == LevelHud.Style.CLASSIC or nombre == "sonic":
		return "" if got == base_colors else "no es la imagen original"
	var emblema := _emblema()
	var nuevos: Array = emblema.get("personajes", {}).get(nombre, []) as Array
	return _check_recolor(base_colors, got, emblema.get("origen", []) as Array, nuevos)

# a) Icono de vidas: púas del personaje en PLUS y la imagen original en
#    CLASSIC. Con Sonic los dos estilos dan lo mismo que hoy.
func test_a_icono_por_personaje() -> Variant:
	var emblema := _emblema()
	var origen: Array = emblema.get("origen", []) as Array
	var personajes: Dictionary = emblema.get("personajes", {}) as Dictionary
	var icon_data := PlayerAnimationData.for_object(ICONO)
	var sc := _scene()
	var hud: LevelHud = sc.hud
	var error := ""
	for caso in [[0, "sonic"], [1, "tails"], [2, "knuckles"]]:
		var hijo: int = caso[0]
		var nombre: String = caso[1]
		var original: Texture2D = icon_data.get_direction(LevelHud.CHARACTER_ICON_ANIMS[hijo], 0).textures[0]
		_hud(hud, hijo, LevelHud.Style.CLASSIC)
		if error == "" and hud.icon.texture != original:
			error = "%s CLASSIC: el icono no es la imagen original" % nombre
		var base := _colors(original)
		_hud(hud, hijo, LevelHud.Style.PLUS)
		var got := _colors(hud.icon.texture)
		var why := ""
		if nombre == "sonic":
			if got != base:
				why = "el icono cambia con Sonic"
		else:
			why = _check_recolor(base, got, origen, personajes.get(nombre, []) as Array)
		if error == "" and why != "":
			error = "%s PLUS: %s" % [nombre, why]
	sc.free()
	return true if error == "" else error

# b) Rótulo: todos sus cuadros (incluido el de RINGS en rojo), en ambos estilos.
func test_b_rotulos_todos_los_cuadros() -> Variant:
	var emblema := _emblema()
	var origen: Array = emblema.get("origen", []) as Array
	var personajes: Dictionary = emblema.get("personajes", {}) as Dictionary
	var sc := _scene()
	var hud: LevelHud = sc.hud
	var panel := PlayerAnimationData.for_object(PANEL)
	var error := ""
	for nombre: String in ["tails", "knuckles"]:
		var hijo: int = 1 if nombre == "tails" else 2
		var nuevos: Array = personajes.get(nombre, []) as Array
		# PLUS: cada cuadro se recolorea y solo las púas cambian.
		_hud(hud, hijo, LevelHud.Style.PLUS)
		for anim in panel.animation_indices():
			for direccion in panel.directions(anim):
				var d := panel.get_direction(anim, direccion)
				if d == null:
					continue
				for i in d.frame_count():
					var tex := d.textures[i]
					var why := _check_recolor(_colors(tex), _colors(hud._recolored_texture(tex, nombre)), origen, nuevos)
					if error == "" and why != "":
						error = "%s PLUS, anim %d dir %d cuadro %d: %s" % [nombre, anim, direccion, i, why]
		# CLASSIC: la misma textura, azul, sin copia.
		_hud(hud, hijo, LevelHud.Style.CLASSIC)
		for anim in panel.animation_indices():
			for direccion in panel.directions(anim):
				var d := panel.get_direction(anim, direccion)
				if d == null:
					continue
				for i in d.frame_count():
					if error == "" and hud._recolored_texture(d.textures[i], nombre) != d.textures[i]:
						error = "%s CLASSIC, anim %d dir %d cuadro %d: devuelve una copia" % [nombre, anim, direccion, i]
	sc.free()
	return true if error == "" else error

# c) El rótulo dibujado lleva las púas recoloreadas: cuadro normal y el de RINGS
#    en rojo, en los dos estilos y con los tres personajes.
func test_c_rotulo_dibujado() -> Variant:
	var panel := PlayerAnimationData.for_object(PANEL)
	var normal := panel.get_direction(LevelHud.PANEL_ANIM_NORMAL, 0).textures[0]
	var rojo := panel.get_direction(LevelHud.PANEL_ANIM_NO_RINGS, 0).textures[1]
	var sc := _scene()
	var hud: LevelHud = sc.hud
	var error := ""
	for caso in [[0, "sonic"], [1, "tails"], [2, "knuckles"]]:
		var hijo: int = caso[0]
		var nombre: String = caso[1]
		for estilo in [LevelHud.Style.PLUS, LevelHud.Style.CLASSIC]:
			_hud(hud, hijo, estilo)
			sc.player.rings = 5
			hud.tick()
			var why := _check_drawn(hud.panel.texture, hud._panel_base(normal), nombre, estilo)
			if error == "" and why != "":
				error = "%s, estilo %d, cuadro normal: %s" % [nombre, estilo, why]
			# RINGS en rojo: 12 ticks sin anillos pasan al segundo cuadro.
			sc.player.rings = 0
			for i in 12:
				hud.tick()
			why = _check_drawn(hud.panel.texture, hud._panel_base(rojo), nombre, estilo)
			if error == "" and why != "":
				error = "%s, estilo %d, cuadro rojo: %s" % [nombre, estilo, why]
	sc.free()
	return true if error == "" else error

# d) Cambiar el estilo con el HUD en pantalla lo redibuja al momento (sin
#    esperar a otro tick), en los dos sentidos y en las dos disposiciones.
func test_d_cambio_en_caliente() -> Variant:
	var error := ""
	for layout: String in ["pc", "movil"]:
		var sc := _scene()
		var hud: LevelHud = sc.hud
		hud.set_layout(layout)
		hud.character = 1  # Tails
		hud.tick()
		var plus_icono := _colors(hud.icon.texture)
		var plus_rotulo := _colors(hud.panel.texture)
		hud.style = LevelHud.Style.CLASSIC
		var clasico_icono := _colors(hud.icon.texture)
		var clasico_rotulo := _colors(hud.panel.texture)
		hud.style = LevelHud.Style.PLUS
		var vuelta_icono := _colors(hud.icon.texture)
		var vuelta_rotulo := _colors(hud.panel.texture)
		sc.free()
		if clasico_icono == plus_icono or clasico_rotulo == plus_rotulo:
			error = "%s: PLUS y CLASSIC se ven iguales" % layout
		elif vuelta_icono != plus_icono or vuelta_rotulo != plus_rotulo:
			error = "%s: volver a PLUS no restaura" % layout
		if error != "":
			return error
	return true

# e) Cada textura se calcula una vez por (personaje, imagen): no por tick, y
#    cambiar de estilo no tira la caché de PLUS.
func test_e_no_recalcula_por_tick() -> Variant:
	var icon_data := PlayerAnimationData.for_object(ICONO)
	var base := icon_data.get_direction(LevelHud.CHARACTER_ICON_ANIMS[1], 0).textures[0]
	var sc := _scene()
	var hud: LevelHud = sc.hud
	sc.player.rings = 5
	hud.character = 1  # Tails
	hud.tick()
	var icono := hud.icon.texture
	var rotulo := hud.panel.texture
	var primera := hud._recolored_texture(base, "tails")
	for i in 15:
		hud.tick()
	var error := ""
	if hud.icon.texture != icono:
		error = "el icono se recrea en cada tick"
	elif hud.panel.texture != rotulo:
		error = "el rótulo se recrea en cada tick"
	elif hud._recolored_texture(base, "tails") != primera:
		error = "el mismo (personaje, imagen) se calcula dos veces"
	elif hud._recolored_texture(base, "knuckles") == primera:
		error = "dos personajes comparten una entrada de caché"
	hud.style = LevelHud.Style.CLASSIC
	hud.style = LevelHud.Style.PLUS
	if error == "" and hud._recolored_texture(base, "tails") != primera:
		error = "cambiar de estilo tira la caché de PLUS"
	sc.free()
	return true if error == "" else error
