class_name OptionValues
extends RefCounted
## Texto y cambio de los ajustes de tipo ciclo, comunes a OPTIONS y a las
## opciones del menú de pausa.

const ASPECT_CYCLE := [
	ScreenMode.Aspect.ASPECT_AUTO,
	ScreenMode.Aspect.ASPECT_16_9,
	ScreenMode.Aspect.ASPECT_16_10,
	ScreenMode.Aspect.ASPECT_4_3,
]
## Esquinas del contador de FPS, en el orden en que se recorren.
const FPS_POSITIONS := {
	UserSettings.FpsPosition.TOP_LEFT: "TOP LEFT",
	UserSettings.FpsPosition.TOP_RIGHT: "TOP RIGHT",
	UserSettings.FpsPosition.BOTTOM_LEFT: "BOTTOM LEFT",
	UserSettings.FpsPosition.BOTTOM_RIGHT: "BOTTOM RIGHT",
}
## Estilos y lados de la barra de efectos, en el orden en que se recorren.
const EFFECT_HUD_STYLES := {
	UserSettings.EffectHudStyle.CLASSIC: "CLASSIC",
	UserSettings.EffectHudStyle.COMPACT: "COMPACT",
	UserSettings.EffectHudStyle.NO_HUD: "NO HUD",
}
const EFFECT_HUD_SIDES := {
	UserSettings.EffectHudSide.TOP_LEFT: "TOP LEFT",
	UserSettings.EffectHudSide.TOP_RIGHT: "TOP RIGHT",
}


static func label(s: UserSettings, row_id: String) -> String:
	match row_id:
		"screen_size":
			var name_val: Variant = ScreenMode.NAMES.find_key(s.aspect)
			return str(name_val).to_upper() if name_val != null else "16:9"
		"fullscreen":
			return _on_off(s.fullscreen)
		"scaling":
			return "FILL" if s.scaling == ScreenMode.Scaling.FILL else "SHARP"
		"scanlines":
			return _on_off(s.scanlines)
		"fps_counter":
			return _on_off(s.fps_counter)
		"fps_position":
			return FPS_POSITIONS[s.fps_position]
		"hud_style":
			return "CLASSIC" if s.hud_style == UserSettings.HudStyle.CLASSIC else "PLUS"
		"global_hud_style":
			var g := s.global_hud_style()
			return "CUSTOM" if g == UserSettings.HudTheme.CUSTOM else str(UserSettings.hud_theme_name(g)).to_upper()
		"hud_levels", "hud_special", "hud_bonus":
			return str(UserSettings.hud_theme_name(s.get(row_id) as UserSettings.HudTheme)).to_upper()
		"effect_hud_style":
			return EFFECT_HUD_STYLES[s.effect_hud_style]
		"effect_hud_side":
			return EFFECT_HUD_SIDES[s.effect_hud_side]
		"super_stars":
			return _on_off(s.super_stars)
		"super_cancel":
			return _on_off(s.super_cancel)
		"tails_flight_cancel":
			return _on_off(s.tails_flight_cancel)
		"camera":
			return "STATIC" if s.camera == UserSettings.CameraStyle.STATIC else "SONIC CD"
		"background_style":
			return "REMAKE" if s.background_style == UserSettings.BackgroundStyle.REMAKE else "ORIGINAL"
		"sprite_style":
			return "REMAKE" if s.sprite_style == UserSettings.SpriteStyle.REMAKE else "CLASSIC"
		"jump_style":
			return "DEMO" if s.jump_style == UserSettings.JumpStyle.DEMO else "CLASSIC"
		"animation":
			return "CLASSIC" if s.animation == UserSettings.AnimationStyle.CLASSIC else "SMOOTH"
		"music_volume":
			return str(UserSettings.sanitize_volume(s.music_volume))
		"sfx_volume":
			return str(UserSettings.sanitize_volume(s.sfx_volume))
		"stick_mode":
			return "DIRECTIONAL" if s.touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL else "FREE"
		"control_style":
			return str(TouchStyle.data(s.touch_style)["label"])
		"button_size", "opacity":
			return str(number(s, row_id))
		"interface":
			return str(UserSettings.INTERFACE_NAMES.find_key(s.interface_mode)).to_upper()
	return ""


## Ajustes numéricos de barra: (mínimo, máximo, paso).
static func bar_spec(row_id: String) -> Vector3i:
	match row_id:
		"music_volume", "sfx_volume":
			return Vector3i(UserSettings.MIN_VOLUME, UserSettings.MAX_VOLUME, 1)
		"button_size":
			return Vector3i(
				TouchLayout.MIN_BUTTON_SIZE, TouchLayout.MAX_BUTTON_SIZE, TouchLayout.BUTTON_SIZE_STEP
			)
		"opacity":
			return Vector3i(TouchLayout.MIN_OPACITY, TouchLayout.MAX_OPACITY, TouchLayout.OPACITY_STEP)
	return Vector3i.ZERO


static func number(s: UserSettings, row_id: String) -> int:
	match row_id:
		"music_volume":
			return UserSettings.sanitize_volume(s.music_volume)
		"sfx_volume":
			return UserSettings.sanitize_volume(s.sfx_volume)
		"button_size":
			return s.touch_button_size
		"opacity":
			return s.touch_opacity
	return 0


## false si el valor ya era ese o la fila no es numérica.
static func set_number(s: UserSettings, row_id: String, value: int) -> bool:
	var spec := bar_spec(row_id)
	if spec == Vector3i.ZERO:
		return false
	var next := clampi(roundi(float(value) / spec.z) * spec.z, spec.x, spec.y)
	if next == number(s, row_id):
		return false
	match row_id:
		"music_volume":
			s.music_volume = next
		"sfx_volume":
			s.sfx_volume = next
		"button_size":
			s.touch_button_size = next
		"opacity":
			s.touch_opacity = next
	return true


## delta: sentido de izquierda/derecha o de las flechas. confirm: Enter, A o
## tocar la fila (solo así el volumen da la vuelta de 10 a 0). false si la fila
## no es un ajuste conocido.
static func change(s: UserSettings, row_id: String, delta: int, confirm: bool) -> bool:
	match row_id:
		"screen_size":
			var step := -1 if delta < 0 else 1
			var idx := ASPECT_CYCLE.find(s.aspect)
			if idx < 0:
				idx = 0
			s.aspect = ASPECT_CYCLE[posmod(idx + step, ASPECT_CYCLE.size())]
		"fullscreen":
			s.fullscreen = not s.fullscreen
		"scaling":
			s.scaling = (
				ScreenMode.Scaling.FILL
				if s.scaling == ScreenMode.Scaling.SHARP
				else ScreenMode.Scaling.SHARP
			)
		"scanlines":
			s.scanlines = not s.scanlines
		"fps_counter":
			s.fps_counter = not s.fps_counter
		"fps_position":
			s.fps_position = _next(FPS_POSITIONS, s.fps_position, delta) as UserSettings.FpsPosition
		"super_stars":
			s.super_stars = not s.super_stars
		"super_cancel":
			s.super_cancel = not s.super_cancel
		"tails_flight_cancel":
			s.tails_flight_cancel = not s.tails_flight_cancel
		"camera":
			s.camera = (
				UserSettings.CameraStyle.STATIC
				if s.camera == UserSettings.CameraStyle.SONIC_CD
				else UserSettings.CameraStyle.SONIC_CD
			)
		"background_style":
			s.background_style = (
				UserSettings.BackgroundStyle.REMAKE
				if s.background_style == UserSettings.BackgroundStyle.ORIGINAL
				else UserSettings.BackgroundStyle.ORIGINAL
			)
		"sprite_style":
			s.sprite_style = (
				UserSettings.SpriteStyle.REMAKE
				if s.sprite_style == UserSettings.SpriteStyle.CLASSIC
				else UserSettings.SpriteStyle.CLASSIC
			)
		"jump_style":
			s.jump_style = (
				UserSettings.JumpStyle.DEMO
				if s.jump_style == UserSettings.JumpStyle.CLASSIC
				else UserSettings.JumpStyle.CLASSIC
			)
		"animation":
			s.animation = (
				UserSettings.AnimationStyle.CLASSIC
				if s.animation == UserSettings.AnimationStyle.SMOOTH
				else UserSettings.AnimationStyle.SMOOTH
			)
		"music_volume":
			s.music_volume = _volume(s.music_volume, delta, confirm)
		"sfx_volume":
			s.sfx_volume = _volume(s.sfx_volume, delta, confirm)
		_:
			return _change_hud(s, row_id, delta)
	return true


static func _change_hud(s: UserSettings, row_id: String, delta: int) -> bool:
	match row_id:
		"effect_hud_style":
			s.effect_hud_style = _next(
					EFFECT_HUD_STYLES, s.effect_hud_style, delta) as UserSettings.EffectHudStyle
		"effect_hud_side":
			s.effect_hud_side = _next(
					EFFECT_HUD_SIDES, s.effect_hud_side, delta) as UserSettings.EffectHudSide
		"hud_style":
			s.hud_style = (
				UserSettings.HudStyle.CLASSIC
				if s.hud_style == UserSettings.HudStyle.PLUS
				else UserSettings.HudStyle.PLUS
			)
		"global_hud_style":
			s.set_global_hud_style(_cycle_hud_theme(s.global_hud_style(), delta))
		"hud_levels", "hud_special", "hud_bonus":
			s.set(row_id, _cycle_hud_theme(s.get(row_id) as UserSettings.HudTheme, delta))
		_:
			return _change_input(s, row_id, delta)
	return true


static func _change_input(s: UserSettings, row_id: String, delta: int) -> bool:
	match row_id:
		"stick_mode":
			s.touch_stick_mode = (
				TouchLayout.StickMode.DIRECTIONAL
				if s.touch_stick_mode == TouchLayout.StickMode.FREE
				else TouchLayout.StickMode.FREE
			)
		"control_style":
			var styles := TouchStyle.STYLES.keys()
			var index := styles.find(TouchStyle.sanitize(s.touch_style)) + (-1 if delta < 0 else 1)
			s.touch_style = str(styles[posmod(index, styles.size())])
		"interface":
			var count := UserSettings.InterfaceMode.size()
			s.interface_mode = posmod(
				s.interface_mode + (-1 if delta < 0 else 1), count
			) as UserSettings.InterfaceMode
		_:
			return false
	return true


## La clave de al lado de `current` en `options`, dando la vuelta.
static func _next(options: Dictionary, current: int, delta: int) -> int:
	var keys := options.keys()
	var index := keys.find(current) + (-1 if delta < 0 else 1)
	return keys[posmod(index, keys.size())]


## Siguiente estilo de HUD disponible en UserSettings. Desde CUSTOM (o valor
## desconocido), avanzar va al primero (DEMO); retroceder, al último.
static func _cycle_hud_theme(current: UserSettings.HudTheme, delta: int) -> UserSettings.HudTheme:
	var themes: Array = UserSettings.HUD_THEME_NAMES.values()
	var index := themes.find(current)
	if index < 0:
		return (themes[0] if delta >= 0 else themes[-1]) as UserSettings.HudTheme
	return themes[posmod(index + (-1 if delta < 0 else 1), themes.size())] as UserSettings.HudTheme


static func _volume(current: int, delta: int, confirm: bool) -> int:
	var value := UserSettings.sanitize_volume(current)
	if confirm and value >= UserSettings.MAX_VOLUME:
		return UserSettings.MIN_VOLUME
	return UserSettings.sanitize_volume(value + (-1 if delta < 0 else 1))


static func _on_off(value: bool) -> String:
	return "ON" if value else "OFF"
