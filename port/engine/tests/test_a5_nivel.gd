extends RefCounted
## Bloque A5: escena de nivel (Level), tick del nivel y corrección de agua
## "Peak Panic Act 2, x = 14600 exacto".
##
## Los esperados son literales calculados a mano (entrega A5, sección 4), no
## llamando al motor. Pantalla forzada a 320x224 (screen_size_override): el
## nivel no está en el árbol durante el runner.

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"


static func _level(collision: String, water: String, frame: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(collision, water, frame, Level.FINAL_FALL_1_START)
	return lv


# --- Carga -------------------------------------------------------------------

func test_carga_final_fall_1() -> Variant:
	var lv := _level(FF1, WATER, 9)
	var r := [lv.loaded, lv.water_level != null, lv.water_level.level_y if lv.water_level else -1,
		lv.collision_map != null, lv.start_position]
	lv.free()
	if r != [true, true, 3138, true, Vector2i(381, -915)]:
		return "carga: %s" % str(r)
	return true


func test_ruta_mala_no_carga() -> Variant:
	var lv := _level("res://assets/final_fall/collision/no_existe.json", WATER, 9)
	var a := [lv.loaded, lv.collision_map, lv.water_level]
	lv.free()
	var lv2 := _level(FF1, "res://assets/water/no_existe.json", 9)
	var b := [lv2.loaded, lv2.collision_map, lv2.water_level]
	var p := lv2.add_player(ReplayInput.new(), 381, -915)
	lv2.free()
	if a != [false, null, null] or b != [false, null, null] or p != null:
		return "ruta mala: %s / %s / jugador %s" % [str(a), str(b), str(p)]
	return true


func test_frame_inexistente_no_carga() -> Variant:
	var lv := _level(FF1, WATER, 999)
	var r := [lv.loaded, lv.collision_map, lv.water_level]
	lv.free()
	if r != [false, null, null]:
		return "frame 999: %s" % str(r)
	return true


## Caso sin agua: no hay colisión de un acto seco todavía (solo Final Fall),
## así que se usa la de Final Fall 1 con el frame 15 (Desert Dash 1,
## has_water false). Carga y water_level es null.
func test_acto_sin_agua() -> Variant:
	var lv := _level(FF1, WATER, 15)
	var p := lv.add_player(ReplayInput.new(), 381, -915)
	var r := [lv.loaded, lv.water_level, p.water_level]
	lv.tick()
	lv.free()
	if r != [true, null, null]:
		return "frame 15: %s" % str(r)
	return true


# --- Inicio de Final Fall 1 ----------------------------------------------------
# A mano (sección 4): el jugador nace con grounded = true; el frame 1 no halla
# suelo y pasa al aire sin moverse. Desde ahí ObjectMoveAndFall mueve con la
# ysp anterior y luego suma $38: tras n frames ysp = 56(n-1) y el
# desplazamiento es 28(n-1)(n-2) subpíxeles, hasta el tope $1000 (frame 75:
# mueve 4088 y ysp queda en 4096). y_sub(n >= 75) = -915*256 + 151256 +
# 4096(n-75). Superficie en x = 381: celda (23, 124), tile 276, alturas 12
# -> y = 1984 + 4 = 1988. Frame 218: y = 1963 (pies 1982). Frame 219: bajaría
# a 1979 (pies 1998 >= 1988): aterriza con y = 1988 - 20 = 1968.

static func _run_start(frames: int) -> Array:
	var lv := _level(FF1, WATER, 9)
	var p := lv.add_start_player(ReplayInput.new())
	var traj := []
	for f in frames:
		lv.tick()
		traj.append([p.pixel_x(), p.pixel_y(), p.grounded, p.xsp, p.ysp])
	lv.free()
	return traj


func test_inicio_final_fall_aterriza() -> Variant:
	var traj := _run_start(240)
	var landing := -1
	for i in traj.size():
		if traj[i][2]:
			landing = i + 1
			break
	# Frame 1 sigue en (381, -915); 218 cae; 219 aterriza en 1968 y se queda.
	if traj[0].slice(0, 2) != [381, -915] or traj[217].slice(0, 3) != [381, 1963, false]:
		return "frames 1 / 218: %s / %s" % [str(traj[0]), str(traj[217])]
	if landing != 219 or traj[218].slice(0, 2) != [381, 1968] or traj[239].slice(0, 3) != [381, 1968, true]:
		return "aterriza frame %d en %s, final %s; esperado 219 en y 1968" % [landing, str(traj[218]), str(traj[239])]
	# Nunca dentro del terreno: la columna 381 está vacía hasta y = 1988 y los
	# pies (y + 19) nunca pasan de 1987.
	for i in traj.size():
		if traj[i][0] != 381 or traj[i][1] + 19 > 1987:
			return "frame %d dentro del terreno o desviado: %s" % [i + 1, str(traj[i])]
	return true


func test_inicio_final_fall_determinista() -> Variant:
	var a := _run_start(240)
	var b := _run_start(240)
	if hash(str(a)) != hash(str(b)) or a != b:
		return "dos corridas dieron trayectorias distintas"
	return true


## Encima del mapa (y < 0) el mapa da celda vacía: sin errores, cae libre. A
## mano: frame 100 y = (-234240 + 253656) >> 8 = 75; ya dentro del mapa.
func test_encima_del_mapa_sin_errores() -> Variant:
	var traj := _run_start(100)
	if traj[49][2] or traj[99].slice(0, 3) != [381, 75, false]:
		return "frame 50 / 100: %s / %s, esperado y 75 en el aire" % [str(traj[49]), str(traj[99])]
	return true


# --- Orden del tick ------------------------------------------------------------
# Agua sintética: x >= 600 -> 1100 instantáneo (base 3138). A (índice 0) cae
# en x = 381 desde y = 1200; B (índice 1) cae en x = 500 desde y = 1200 y antes
# del tick 5 se lleva a x = 600. Columnas 381 / 500 / 600 vacías hasta y 1984.
# Tick 5: el agua se actualiza ANTES de los jugadores (WaterEffects antes de
# RunObjects), así que A, con y > 1100, entra al agua en el MISMO tick 5.

func test_orden_del_tick_agua_antes_de_jugadores() -> Variant:
	var lv := _level(FF1, WATER, 9)
	var data := {"schema_version": 1, "frames": [{"frame_index": 1, "has_water": true,
		"initial_level_y": 3138, "changes": [{"trigger": {"kind": "player_x_ge", "value": 600},
		"target_y": 1100, "speed_px_per_frame": null}]}]}
	var a := lv.add_player(ReplayInput.new(), 381, 1200)
	var b := lv.add_player(ReplayInput.new(), 500, 1200)
	lv.set_water(WaterLevel.from_data(data, 1))
	var seen := []
	for f in range(1, 7):
		if f == 5:
			b.set_pixel_position(600, b.pixel_y())
		lv.tick()
		seen.append([lv.water_level.level_y, a.underwater])
	# Sin doble paso: su _physics_process no avanza a un jugador del nivel.
	a._physics_process(1.0 / 60.0)
	var frames := [a.frame_count, b.frame_count, lv.tick_count]
	lv.free()
	var exp := [[3138, false], [3138, false], [3138, false], [3138, false], [1100, true], [1100, true]]
	if seen != exp:
		return "agua/underwater por tick: %s, esperado %s" % [str(seen), str(exp)]
	if frames != [6, 6, 6]:
		return "frame_count A/B, ticks: %s, esperado [6, 6, 6]" % str(frames)
	return true


## Cada jugador es una instancia de player.tscn (sin singleton): dos jugadores
## del mismo nivel son nodos distintos con el mismo mapa y agua.
func test_dos_jugadores_instancias_distintas() -> Variant:
	var lv := _level(FF1, WATER, 9)
	var a := lv.add_player(ReplayInput.new(), 381, 1200)
	var b := lv.add_player(ReplayInput.new(), 500, 1200)
	var r := [a != b, a.collision_map == b.collision_map, a.water_level == lv.water_level,
		a.driven_by_level, a.level_right, a.level_bottom, lv.camera.target == a]
	lv.free()
	# Límites (Sonic_LevelBound): Max_X 11680 + 320 = 12000; Max_Y 3776 + 224 = 4000.
	if r != [true, true, true, true, 12000, 4000, true]:
		return "instancias/límites: %s" % str(r)
	return true


# --- Peak Panic Act 2 (frame 12): x = 14600 exacto -----------------------------
# Corrección del orquestador: x <= 14599 -> 7000, x >= 14601 -> 5285 (ambos
# instantáneos); en 14600 ninguno cumple y se mantiene el último activo.
# 14599 -> 7000; 14600 -> sigue 7000; 14601 -> 5285; 14600 -> sigue 5285;
# 14599 -> 7000.

func test_peak_panic_2_x_14600() -> Variant:
	var w := WaterLevel.load_json(12)
	if w == null:
		return "frame 12 no cargó"
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var seen := []
	for x in [14599, 14600, 14601, 14600, 14599]:
		p.set_pixel_position(x, 140)
		w.update([p])
		seen.append(w.level_y)
	p.free()
	if seen != [7000, 7000, 5285, 5285, 7000]:
		return "14599..14599: %s, esperado [7000, 7000, 5285, 5285, 7000]" % str(seen)
	return true
