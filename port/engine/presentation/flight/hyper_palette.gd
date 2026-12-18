class_name HyperPalette
extends RefCounted
## Paleta y shader reutilizables de la forma Hyper (A96).
##
## Lee la elección `doomsday_form` desde UserSettings para que tanto el vuelo
## como otras escenas futuras (p. ej. esmeraldas) compartan la misma regla sin
## tocar la simulación.

const SHADER := preload("res://engine/presentation/flight/hyper_palette.gdshader")

## Rango HSV del pelaje amarillo de Super Sonic (deja intactos rojos, blancos, piel y contorno).
const HUE_MIN := 0.09
const HUE_MAX := 0.19
const SAT_MIN := 0.25

## Saturación objetivo respecto a la original (~0,3).
const SAT_SCALE := 0.30

## Cadencia por ticks (se detiene con la pausa): 4 ticks por color, 2 de transición.
const TICKS_PER_COLOR := 4
const TRANSITION_TICKS := 2

## Orden de los ocho colores claros: blanco, amarillo, verde, cian, azul, violeta, rosa, naranja.
## -1.0 indica blanco puro (saturación 0).
const PALETTE_HUES: Array[float] = [-1.0, 0.15, 0.34, 0.50, 0.62, 0.76, 0.90, 0.07]


static func current_form(settings: UserSettings = null) -> UserSettings.DoomsdayForm:
	var s := settings if settings != null else UserSettings.active()
	return s.doomsday_form


static func is_hyper(settings: UserSettings = null) -> bool:
	return current_form(settings) == UserSettings.DoomsdayForm.HYPER


static func color_count() -> int:
	return PALETTE_HUES.size()


static func cycle_ticks() -> int:
	return PALETTE_HUES.size() * TICKS_PER_COLOR


static func palette_color(index: int) -> Color:
	var count := PALETTE_HUES.size()
	var i := posmod(index, count)
	var hue := PALETTE_HUES[i]
	if hue < 0.0:
		return Color(1.0, 1.0, 1.0, 1.0)
	return Color.from_hsv(hue, SAT_SCALE, 1.0, 1.0)


## Devuelve el tinte claro interpolado para un tick dado (solo depende del contador de ticks).
static func tint_for_tick(tick_index: int) -> Color:
	var count := PALETTE_HUES.size()
	var safe_tick := posmod(tick_index, count * TICKS_PER_COLOR)
	@warning_ignore("integer_division")
	var slot := safe_tick / TICKS_PER_COLOR
	var sub := safe_tick % TICKS_PER_COLOR
	var base := palette_color(slot)
	var hold_ticks := TICKS_PER_COLOR - TRANSITION_TICKS
	if sub < hold_ticks:
		return base
	var next_col := palette_color(slot + 1)
	var step := float(sub - hold_ticks + 1) / float(TRANSITION_TICKS + 1)
	return base.lerp(next_col, step)


static func is_fur_pixel(c: Color) -> bool:
	return c.a > 0.0 and c.h >= HUE_MIN and c.h <= HUE_MAX and c.s > SAT_MIN


## Misma transformación que el fragment shader, útil para verificación sobre imágenes reales.
static func transform_pixel(c: Color, tint: Color) -> Color:
	if not is_fur_pixel(c):
		return c
	var v := c.v
	var s := c.s
	return Color(
		lerpf(v, tint.r * v, s),
		lerpf(v, tint.g * v, s),
		lerpf(v, tint.b * v, s),
		c.a
	)


static func apply_to_image(src: Image, tint: Color) -> Image:
	var out := src.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			var mapped := transform_pixel(c, tint)
			if mapped != c:
				out.set_pixel(x, y, mapped)
	return out


static func create_material(tint: Color = Color.WHITE, active: bool = true) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("hue_min", HUE_MIN)
	mat.set_shader_parameter("hue_max", HUE_MAX)
	mat.set_shader_parameter("sat_min", SAT_MIN)
	update_material(mat, tint, active)
	return mat


static func update_material(mat: ShaderMaterial, tint: Color, active: bool = true) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("target_tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("active", active)
