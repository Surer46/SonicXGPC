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
	return out.strip_edges()


static func format_time(seconds: float) -> String:
	var total := maxi(int(floorf(maxf(seconds, 0.0))), 0)
	@warning_ignore("integer_division")
	return "%d:%02d" % [total / 60, total % 60]
