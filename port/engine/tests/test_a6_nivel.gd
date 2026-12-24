extends RefCounted
## Bloque A6: cargador de objetos con el layout real de Final Fall acto 1 y el
## nivel completo con objetos.
##
## Cuentas esperadas: literales confirmados por una segunda vía, un script de
## Python que lee el mismo JSON sin pasar por el motor (comando y salida en la
## entrega A6). Nada de lo esperado se calcula llamando al motor.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const BAD_DIR := "user://test_a6/layout"


static func _level(layout: String) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(FF1, WATER, 9, H.apply_ff_zone(lv, 1), layout)
	return lv


static func _count_by_kind(entries: Array) -> Dictionary:
	var d := {}
	for e: Dictionary in entries:
		d[e["kind"]] = int(d.get(e["kind"], 0)) + 1
	return d


# --- Carga real de FF1 --------------------------------------------------------

func test_carga_layout_final_fall_1() -> Variant:
	var rules := H.ff_rules(1)
	var res := ObjectLoader.load_layout(LAYOUT, C.CHARACTER_SONIC, rules.trigger_types)
	if not res.ok:
		return "el layout no cargó"
	rules.create_bosses(res.inert, res.inert_params)
	var r := [res.width_px, res.height_px, res.rings.size(), res.switchers.size(),
		res.springs.size(), res.inert.size(), res.discarded]
	# A7: los 12 pinchos y 23 monitores dentro del mapa dejan de ser inertes
	# (175 -> 140). A9: 3 Lamp Posts, 6 Motobug, 5 ShooterBot, 9 Frog y 8
	# Butterfly pasan a lamp_posts / badniks (140 -> 109). A11: 7 PlatformFall,
	# 2 MovingBlock1, 2 MovingBlock 2 y 9 Active 74 pasan a platforms (109 -> 89).
	# A15: 7 arietes (4 Active 67 + 3 Active 69 dentro del mapa) y 5 Knux Rocks
	# pasan a spiked_rams / knux_rocks (89 -> 77).
	# A16: 10 disparadores dentro del mapa (3 bg_outside, 3 bg_inside,
	# 1 bg_inside_2, 1 fall_intro_lock, 1 fall_intro_unlock,
	# 1 knuckles_spring_filter) pasan a triggers (77 -> 67).
	# A14: los 15 goal (cápsula y piezas) pasan a ActEnd (67 -> 52), también los
	# 2 disparadores de la cámara de jefe (52 -> 50), y las 2 plataformas del
	# jefe (ids 391 y 392) pasan a boss_platforms (50 -> 48).
	# A19a: los 6 disparadores fang_* pasan a triggers y fang_drill, fang_escape y
	# fang_projectile pasan a FangBoss al crear los jefes del acto (48 -> 39).
	# A19b: los 3 anillos gigantes pasan a giant_rings (39 -> 36).
	# A129: la barrera de personaje ("Great! A WALL!") no se carga con Sonic
	# (36 -> 35; ver test_a129_barrera_personaje.gd).
	if r != [12000, 4000, 149, 33, 11, 35, 64]:
		return "ancho, alto, anillos, cambiadores, resortes, inertes, descartados: %s" % str(r)
	if [res.spikes.size(), res.monitors.size()] != [12, 23]:
		return "pinchos, monitores: %s" % str([res.spikes.size(), res.monitors.size()])
	var want_disc := {"trigger": 3, "hazard": 3, "platform": 1, "goal": 1, "enemy": 7,
		"spring": 15, "monitor": 18, "spikes": 8, "checkpoint": 2, "layer_switcher": 3,
		"ring": 1, "water": 2}
	if res.discarded_by_kind != want_disc:
		return "descartes por kind: %s" % str(res.discarded_by_kind)
	# A129: la barrera de personaje no se carga con Sonic (platform 9 -> 8).
	var want_inert := {"scenery": 5, "start_marker": 3, "hazard": 5, "trigger": 10,
		"enemy": 4, "platform": 8}
	var got_inert := _count_by_kind(res.inert)
	if got_inert != want_inert:
		return "inertes por kind: %s" % str(got_inert)
	# Orden por id en todas las listas.
	for lst: Array in [res.rings, res.switchers, res.springs, res.platforms]:
		for i in range(1, lst.size()):
			if lst[i - 1].id >= lst[i].id:
				return "lista no ordenada por id en %d" % i
	for i in range(1, res.inert.size()):
		if int(res.inert[i - 1]["id"]) >= int(res.inert[i]["id"]):
			return "inertes no ordenados por id en %d" % i
	# Entrada inerte: claves exactas.
	var keys: Array = res.inert[0].keys()
	keys.sort()
	if keys != ["id", "kind", "object", "x", "y"]:
		return "claves de la entrada inerte: %s" % str(keys)
	# Primer anillo: id 29 en (9607, 601), imagen 16x16 con hotspot (8, 8):
	# centro 9607 - 8 + 8 = 9607, 601 - 8 + 8 = 601.
	var ring: Ring = res.rings[0]
	if [ring.id, ring.x, ring.y] != [29, 9607, 601]:
		return "primer anillo: %s" % str([ring.id, ring.x, ring.y])
	return true


## Resortes instanciados (id, centro, color, dirección, flip). Centro =
## (x - hx + (w + 1) / 2, y - hy + (h + 1) / 2) con la imagen del manifiesto.
func test_resortes_final_fall_1() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT)
	var got := []
	for s: Spring in res.springs:
		got.append([s.id, s.x, s.y, s.color, s.dir, s.flip])
	var U := Spring.Dir.UP
	var Hz := Spring.Dir.HORIZONTAL
	var D := Spring.Dir.DIAGONAL_UP
	var want := [
		[156, 8685, 1342, "red", U, false],
		[186, 3834, 1566, "yellow", Hz, true],
		[187, 2880, 1567, "yellow", U, false],
		[202, 1724, 1706, "red", U, false],
		[215, 3106, 1793, "red", D, true],
		[229, 4519, 1841, "yellow", U, false],
		[240, 1763, 1879, "yellow", U, false],
		[273, 2755, 2086, "red", D, false],
		[311, 4460, 2235, "red", U, false],
		[334, 2292, 2367, "red", Hz, false],
		[388, 146, 3061, "yellow", U, false],
	]
	if got != want:
		return "resortes: %s" % str(got)
	return true


## Cambiadores: hotspot (0, 0), 16x48; Switch -> -1, To0 -> 0, To1 -> 1.
func test_cambiadores_final_fall_1() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT)
	var by_id := {}
	for s: LayerSwitcher in res.switchers:
		by_id[s.id] = [s.rect, s.to_layer]
	var want := {
		45: [Rect2i(9157, 693, 16, 48), -1],
		46: [Rect2i(8984, 698, 16, 48), 0],
		49: [Rect2i(8972, 741, 16, 48), 0],
		50: [Rect2i(9288, 773, 16, 48), 1],
	}
	for id in want:
		if not by_id.has(id) or by_id[id] != want[id]:
			return "cambiador %d: %s; esperado %s" % [id, str(by_id.get(id)), str(want[id])]
	return true


# --- Errores: sin objetos y sin crash -------------------------------------------

static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_layout_inexistente_nivel_sin_objetos() -> Variant:
	var lv := _level("res://assets/final_fall/layout/no_existe.json")
	var r := [lv.loaded, lv.has_layout, lv.rings.size(), lv.switchers.size(), lv.springs.size(),
		lv.inert_objects.size()]
	var p := lv.add_start_player(ReplayInput.new())
	lv.tick()
	r.append(p.use_map_switchers)
	lv.free()
	if r != [true, true, 0, 0, 0, 0, false]:
		return "layout inexistente: %s" % str(r)
	return true


func test_schema_version_malo_nivel_sin_objetos() -> Variant:
	var bad := BAD_DIR + "/act1.json"
	_write(bad, '{"schema_version": 2, "width_px": 12000, "height_px": 4000, "objects": []}')
	var res := ObjectLoader.load_layout(bad)
	var r := [res.ok, res.rings.size()]
	var lv := _level(bad)
	r.append_array([lv.loaded, lv.rings.size(), lv.springs.size(), lv.switchers.size()])
	lv.tick()
	lv.free()
	# Falta la clave "objects": igual, sin objetos.
	var bad2 := BAD_DIR + "/act2.json"
	_write(bad2, '{"schema_version": 1, "width_px": 12000, "height_px": 4000}')
	r.append(ObjectLoader.load_layout(bad2).ok)
	if r != [false, 0, true, 0, 0, 0, false]:
		return "schema / clave malos: %s" % str(r)
	return true


# --- Nivel con objetos ----------------------------------------------------------

static func _run_start(layout: String, frames: int) -> Array:
	var lv := _level(layout)
	var p := lv.add_start_player(ReplayInput.new())
	var traj := []
	for f in frames:
		lv.tick()
		traj.append([p.pixel_x(), p.pixel_y(), p.grounded, p.xsp, p.ysp])
	traj.append(p.rings)
	lv.free()
	return traj


## La caída de inicio de FF1 con layout es la misma que en A5: la columna
## x = 381 no tiene anillos, resortes ni cambiadores. Frame 219 aterriza en
## (381, 1968); misma trayectoria (y hash) que sin layout.
func test_caida_final_fall_1_con_layout() -> Variant:
	var w_lay := _run_start(LAYOUT, 240)
	var without := _run_start("", 240)
	if w_lay[218].slice(0, 3) != [381, 1968, true] or w_lay[217][2]:
		return "frames 218 / 219: %s / %s" % [str(w_lay[217]), str(w_lay[218])]
	if hash(str(w_lay)) != hash(str(without)) or w_lay != without:
		return "con layout la trayectoria cambia"
	if w_lay[240] != 0:
		return "recogió %d anillos" % w_lay[240]
	return true


## Caso real de FF1, con los 33 cambiadores que carga el layout y sin paso de
## física (en la capa A el jugador estaría dentro del terreno: las celdas
## (579..582, 49..53) son sólidas en A y vacías en B, que es justo lo que
## arregla el cambiador). Caja del Player: [px - 14, px + 14) x [py - 14,
## py + 14).
## - (9296, 797): caja [9282, 9310) x [783, 811) solapa el 50 (To1,
##   Rect2i(9288, 773, 16, 48)) y ningún otro -> capa B.
## - (8992, 722): caja [8978, 9006) x [708, 736) solapa el 46 (To0,
##   Rect2i(8984, 698, 16, 48)); no llega al 49 (empieza en y 741) -> capa A.
## - (9165, 717) apoyado con gsp > 0: solapa el 45 (Switch) -> B; con gsp < 0 -> A.
func test_cambiador_real_final_fall_1() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT)
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var r := []
	p.set_pixel_position(9296, 797)
	LayerSwitcher.apply_all(p, res.switchers)
	r.append(p.collision_layer_index)
	p.set_pixel_position(8992, 722)
	LayerSwitcher.apply_all(p, res.switchers)
	r.append(p.collision_layer_index)
	p.set_pixel_position(9165, 717)
	p.gsp = 600
	LayerSwitcher.apply_all(p, res.switchers)
	r.append(p.collision_layer_index)
	p.gsp = -600
	LayerSwitcher.apply_all(p, res.switchers)
	r.append(p.collision_layer_index)
	p.free()
	var a := LevelCollisionMap.Layer.A
	var b := LevelCollisionMap.Layer.B
	if r != [b, a, b, a]:
		return "cambiadores reales: %s; esperado [B, A, B, A]" % str(r)
	return true
