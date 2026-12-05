extends RefCounted
## Bloque A4: WaterLevel (nivel del agua por acto) con los datos reales de
## res://assets/water/water.json (bloque B4) y set_target().
##
## Los valores esperados son literales sacados a mano de water.json (frame,
## initial_level_y y cambios) y de la semántica provisional del prompt A4
## (condiciones player_x_* continuas, primer cambio que cumpla gana).

const H := preload("res://engine/tests/helpers.gd")


## Jugador fuera del agua de pie en (x, 140) sobre el mapa plano: solo se usa
## su x (pixel_x) y sus banderas drowning/dead.
static func _player_at(x: int) -> Player:
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.set_pixel_position(x, 140)
	return p


# --- Carga -------------------------------------------------------------------

func test_niveles_iniciales_reales() -> Variant:
	var got := []
	for f in [23, 9, 32]:   # Hydro Haven 1, Final Fall 1, Sunken Star 2
		var w := WaterLevel.load_json(f)
		if w == null:
			return "frame %d no cargó" % f
		got.append(w.level_y)
	if got != [1100, 3138, -20]:
		return "niveles %s, esperado [1100, 3138, -20]" % str(got)
	return true


func test_acto_sin_agua_es_null() -> Variant:
	if WaterLevel.load_json(15) != null:   # Desert Dash acto 1
		return "Desert Dash acto 1 debería no tener agua"
	return true


func test_frame_inexistente_es_null() -> Variant:
	if WaterLevel.load_json(999) != null:
		return "frame 999 debería dar null"
	return true


func test_schema_version_distinta_es_null() -> Variant:
	var data := {"schema_version": 2, "frames": [
		{"frame_index": 23, "has_water": true, "initial_level_y": 1100, "changes": []}]}
	if WaterLevel.from_data(data, 23) != null:
		return "schema_version 2 debería dar null"
	return true


# --- Peak Panic acto 2 (frame 12): x <= 14599 -> 7000, x >= 14601 -> 5285 ----

func test_peak_panic_2_cambios_continuos() -> Variant:
	var w := WaterLevel.load_json(12)
	if w == null:
		return "frame 12 no cargó"
	var p := _player_at(13)
	var seen := []
	w.update([p])
	var first := w.level_y          # desde el primer tick
	seen.append(w.level_y)
	for i in 10:
		w.update([p])
		seen.append(w.level_y)
	p.set_pixel_position(14878, 140)
	w.update([p])
	var after := w.level_y
	seen.append(w.level_y)
	for i in 10:
		w.update([p])
		seen.append(w.level_y)
	p.free()
	if [first, after] != [7000, 5285]:
		return "x 13 / x 14878: %s, esperado [7000, 5285]" % str([first, after])
	if seen.has(5797):
		return "apareció 5797 (initial_level_y): %s" % str(seen)
	return true


# --- Wood Works acto 1 (frame 13): x >= 7409 -> 2142; si no, 1907 -------------
# A5: literal de la vuelta cambiado de 1907 a 2142 por la corrección del
# orquestador "Peak Panic Act 2, x = 14600 exacto" (docs/DECISIONES.md): si
# ningún cambio player_x_* cumple y ya hubo uno activo, se mantiene el último.
# A mano: frame 13 solo tiene "x >= 7409 -> 2142" (más uno "other"); ningún
# evento baja el agua al volver, así que en el original se queda en 2142.
# Tick 1 x 7408: nada cumple, nunca hubo -> base 1907. Tick 2 x 7409: cumple
# -> 2142 (instantáneo). Tick 3 x 7408: nada cumple, hubo -> se mantiene 2142.

func test_wood_works_1_ida_y_vuelta() -> Variant:
	var w := WaterLevel.load_json(13)
	if w == null:
		return "frame 13 no cargó"
	var p := _player_at(7408)
	var got := []
	w.update([p])
	got.append(w.level_y)
	p.set_pixel_position(7409, 140)
	w.update([p])
	got.append(w.level_y)
	p.set_pixel_position(7408, 140)
	w.update([p])
	got.append(w.level_y)
	p.free()
	if got != [1907, 2142, 2142]:
		return "x 7408 / 7409 / 7408: %s, esperado [1907, 2142, 2142]" % str(got)
	return true


# --- Hydro Haven acto 2 (frame 24): evento 31 descartado ----------------------

func test_hydro_haven_2_descarta_evento_31() -> Variant:
	var w := WaterLevel.load_json(24)
	if w == null:
		return "frame 24 no cargó"
	var got := []
	for c in w.changes:
		got.append([c["group"], c["event"], c["target_y"]])
	if got != [[1, 19, 1573], [242, 2523, 2568]]:
		return "cambios %s, esperado [[1, 19, 1573], [242, 2523, 2568]]" % str(got)
	return true


# --- set_target ---------------------------------------------------------------

## Frame (1..) en que level_y llega a y; -1 si no llega en 20 ticks.
static func _reach(start: int, y: int, speed: Variant) -> int:
	var w := WaterLevel.create(start)
	w.set_target(y, speed)
	for f in range(1, 21):
		w.update([])
		if w.level_y == y:
			return f
	return -1


func test_set_target_velocidad_1() -> Variant:
	# 100 -> 105 y 100 -> 95 a 1 px por tick: 5 ticks.
	var got := [_reach(100, 105, 1), _reach(100, 95, 1)]
	if got != [5, 5]:
		return "subir / bajar: %s, esperado [5, 5]" % str(got)
	var w := WaterLevel.create(100)
	w.set_target(105, 1)
	var trail := []
	for i in 6:
		w.update([])
		trail.append(w.level_y)
	if trail != [101, 102, 103, 104, 105, 105]:
		return "recorrido %s" % str(trail)
	return true


func test_set_target_instantaneo() -> Variant:
	var got := [_reach(100, 400, null), _reach(100, -30, null)]
	if got != [1, 1]:
		return "null: %s, esperado [1, 1]" % str(got)
	return true
