class_name OptionValues
extends RefCounted
## Texto y cambio de los ajustes de tipo ciclo, comunes a OPTIONS y a las
## opciones del menú de pausa. SCREEN SIZE queda en OptionsScreen.


static func label(s: UserSettings, row_id: String) -> String:
	match row_id:
		"fullscreen":
			return _on_off(s.fullscreen)
		"scaling":
			return "FILL" if s.scaling == ScreenMode.Scaling.FILL else "SHARP"
		"scanlines":
			return _on_off(s.scanlines)
		"fps_counter":
			return _on_off(s.fps_counter)
		"hud_style":
			return "CLASSIC" if s.hud_style == UserSettings.HudStyle.CLASSIC else "PLUS"
		"doomsday_form":
			return "SUPER" if s.doomsday_form == UserSettings.DoomsdayForm.SUPER else "HYPER"
		"super_stars":
			return _on_off(s.super_stars)
		"animation":
			return "CLASSIC" if s.animation == UserSettings.AnimationStyle.CLASSIC else "SMOOTH"
		"music_volume":
			return str(UserSettings.sanitize_volume(s.music_volume))
		"sfx_volume":
			return str(UserSettings.sanitize_volume(s.sfx_volume))
	return ""


## delta: sentido de izquierda/derecha o de las flechas. confirm: Enter, A o
## tocar la fila (solo así el volumen da la vuelta de 10 a 0). false si la fila
## no es un ajuste conocido.
static func change(s: UserSettings, row_id: String, delta: int, confirm: bool) -> bool:
	match row_id:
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
		"hud_style":
			s.hud_style = (
				UserSettings.HudStyle.CLASSIC
				if s.hud_style == UserSettings.HudStyle.PLUS
				else UserSettings.HudStyle.PLUS
			)
		"doomsday_form":
			s.doomsday_form = (
				UserSettings.DoomsdayForm.SUPER
				if s.doomsday_form == UserSettings.DoomsdayForm.HYPER
				else UserSettings.DoomsdayForm.HYPER
			)
		"super_stars":
			s.super_stars = not s.super_stars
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
			return false
	return true


static func _volume(current: int, delta: int, confirm: bool) -> int:
	var value := UserSettings.sanitize_volume(current)
	if confirm and value >= UserSettings.MAX_VOLUME:
		return UserSettings.MIN_VOLUME
	return UserSettings.sanitize_volume(value + (-1 if delta < 0 else 1))


static func _on_off(value: bool) -> String:
	return "ON" if value else "OFF"
