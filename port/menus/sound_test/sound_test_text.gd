class_name SoundTestText
extends RefCounted
## Utilidades de formato de texto compartidas por la pantalla y la vista táctil
## de Sound Test.


static func sanitize_name(raw: String) -> String:
	UiStyle.ensure_loaded()
	var upper := raw.to_upper()
	var out := ""
	for i in upper.length():
		var ch := upper.substr(i, 1)
		out += ch if (ch == " " or UiStyle.has_glyph(ch)) else " "
	# Un nombre cortado en el original no deja el paréntesis abierto suelto.
	return out.strip_edges().trim_suffix("(").strip_edges()


## Recorta por la derecha hasta que quepa en max_width.
static func fit_text_width(text: String, max_width: int) -> String:
	if max_width <= 0 or text == "":
		return ""
	if UiText.text_width(text) <= max_width:
		return text
	var trimmed := text
	while trimmed.length() > 0 and UiText.text_width(trimmed) > max_width:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	return trimmed.strip_edges(false, true)


static func format_time(seconds: float) -> String:
	var total := maxi(int(floorf(maxf(seconds, 0.0))), 0)
	@warning_ignore("integer_division")
	return "%d:%02d" % [total / 60, total % 60]
