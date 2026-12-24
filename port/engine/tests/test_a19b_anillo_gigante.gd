extends RefCounted
## A19b: anillo gigante de Final Fall (Active 28). Frame 9 G9 #163 y G211
## #1932-#1943; frame 10 G6 #97 y G206 #1847-#1858.
## Los valores esperados son literales sacados de los eventos y de los layouts.

const H := preload("res://engine/tests/helpers.gd")
const C = preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT1 := "res://assets/final_fall/layout/act1.json"
const FF2 := "res://assets/final_fall/collision/act2.json"
const LAYOUT2 := "res://assets/final_fall/layout/act2.json"


## Nivel mínimo (suelo en y = 160, jugador de pie en y = 141) con un anillo
## gigante por cada [x, identificador], centrado en y = 130.
static func _mini(rings: Array, save: SaveState = null, frame := 9) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map(), null, frame)
	var list := []
	for i in rings.size():
		list.append(GiantRing.create(100 + i, "Active 28", rings[i][0], 130, rings[i][1]))
	lv.set_objects([], [], [], [], [], [], [], [], [], [], [], list)
	if save != null:
		lv.save_state = save
	return lv


static func _idle(lv: Level, x: int) -> Player:
	return lv.add_player(H.hold(false, false, 4000), x, 141)


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


static func _actives(lv: Level) -> Array:
	return lv.giant_rings.map(func(r: GiantRing) -> bool: return r.active)


# --- a) Layout ----------------------------------------------------------------

func test_a_acto_1_tres_anillos_con_identificador() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT1)
	if not res.ok:
		return "act1.json no cargó"
	var got := res.giant_rings.map(func(r: GiantRing) -> Array: return [r.id, r.x, r.y, r.ring_id])
	if got != [[102, 3352, 1234, 1], [209, 3908, 1752, 2], [362, 7438, 2571, 0]]:
		return "anillos: %s" % str(got)
	if res.giant_rings[0].rect != Rect2i(3326, 1203, 52, 62):
		return "caja: %s" % str(res.giant_rings[0].rect)
	return true


func test_a_identificador_por_distancia_menor_de_200() -> Variant:
	var m := [1000, 2000, null]
	var got := [GiantRing.ring_id_for(1199, m), GiantRing.ring_id_for(1200, m),
		GiantRing.ring_id_for(801, m), GiantRing.ring_id_for(800, m), GiantRing.ring_id_for(2000, m)]
	return true if got == [0, -1, 0, -1, 1] else "identificadores: %s" % str(got)


# --- b) Anillos usados --------------------------------------------------------

func test_b_el_anillo_usado_no_aparece_y_los_demas_si() -> Variant:
	var save := SaveState.new()
	save.use_ring(1, 1)
	# El mismo identificador del otro acto no cuenta.
	save.use_ring(2, 0)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.save_state = save
	lv.load_level(FF1, WATER, 9, H.apply_ff_zone(lv, 1), LAYOUT1)
	lv.tick()
	var got := _actives(lv)
	var same := lv.save_state == save
	lv.free()
	if not same:
		return "load_level cambió la partida"
	return true if got == [false, true, true] else "activos: %s" % str(got)


## Con las 7 esmeraldas #1933-#1935 no corren: el anillo usado vuelve.
func test_b_con_siete_esmeraldas_los_usados_aparecen() -> Variant:
	var save := SaveState.new()
	save.use_ring(1, 0)
	save.emeralds = 7
	var lv := _mini([[400, 0]], save)
	lv.tick()
	var got := _actives(lv)
	lv.free()
	return true if got == [true] else "activos: %s" % str(got)


## #1932: con X == 1 y 7 esmeraldas, el anillo a menos de 200 px del jugador se
## quita entre tick_count 31 y 59, y X vuelve a 0.
func test_d_vuelta_con_la_septima_quita_el_anillo_cercano() -> Variant:
	var save := SaveState.new()
	save.emeralds = 7
	save.seventh_emerald_return = true
	var lv := _mini([[400, 0], [900, 1]], save)
	_idle(lv, 201)
	_ticks(lv, 31)
	var before := _actives(lv)
	lv.tick()
	var after := _actives(lv)
	var flag := save.seventh_emerald_return
	lv.free()
	if before != [true, true]:
		return "antes de 500 ms: %s" % str(before)
	if after != [false, true] or flag:
		return "después: %s, X %s" % [str(after), str(flag)]
	return true


func test_d_vuelta_no_actua_con_seis_ni_pasados_1000_ms() -> Variant:
	var save := SaveState.new()
	save.emeralds = 6
	save.seventh_emerald_return = true
	var lv := _mini([[400, 0]], save)
	_idle(lv, 201)
	_ticks(lv, 60)
	if _actives(lv) != [true]:
		lv.free()
		return "con 6 esmeraldas se quitó"
	save.emeralds = 7
	_ticks(lv, 5)
	var got := _actives(lv)
	lv.free()
	return true if got == [true] else "pasados 1000 ms se quitó"


# --- c) Toque con menos de 7 esmeraldas ---------------------------------------

static func _log_stage(lv: Level) -> Array:
	var log: Array = []
	lv.special_stage_requested.connect(func(act: int, ring_id: int) -> void: log.append([act, ring_id]))
	return log


func test_c_toque_con_seis_pide_la_special_stage() -> Variant:
	var save := SaveState.new()
	save.emeralds = 6
	var lv := _mini([[200, 2]], save)
	var p := lv.add_player(H.hold(true, false, 4000), 50, 141)
	var log := _log_stage(lv)
	var sounds: Array = []
	var ring: GiantRing = lv.giant_rings[0]
	ring.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	_ticks(lv, 61)
	p.shield = PlayerHealth.SHIELD_FIRE
	p.rings = 3
	# Lo coloca sobre el anillo, corriendo.
	p.set_pixel_position(195, 141)
	p.gsp = 600
	lv.tick()
	var px := p.pixel_x()
	var got := [log, sounds, ring.active, save.is_ring_used(1, 2), p.shield, p.rings,
		p.visible, p.control_locked, lv.is_captured(p)]
	var want := [[[1, 2]], ["WarpRing"], false, true, 0, 3, false, true, true]
	var back := [save.return_frame, save.return_time, save.return_x, save.return_y]
	# Quieto, sin avanzar su reloj y sin repetir la señal aunque siga ahí.
	_ticks(lv, 120)
	var still := [p.pixel_x(), p.xsp, p.ysp, p.gsp, p.act_time, log.size(), p.is_inside_tree() or p.get_parent() == lv]
	lv.release_captured_players()
	var freed := [p.visible, p.control_locked, p.invulnerable_time, lv.is_captured(p)]
	lv.free()
	if got != want:
		return "toque: %s" % str(got)
	if back != [9, 62, 200, 130]:
		return "vuelta (K, T, U, V): %s" % str(back)
	if still != [px, 0, 0, 0, 62, 1, true]:
		return "capturado: %s (x %d)" % [str(still), px]
	if freed != [true, false, 0, false]:
		return "liberado: %s" % str(freed)
	return true


## Dos jugadores a la vez: decide el primero; el segundo sigue jugando y no
## puede abrir otro anillo mientras la petición está pendiente.
func test_c_varios_jugadores_decide_el_primero() -> Variant:
	var lv := _mini([[200, 0], [600, 1]])
	var a := _idle(lv, 50)
	var b := _idle(lv, 60)
	var log := _log_stage(lv)
	_ticks(lv, 61)
	a.set_pixel_position(200, 141)
	b.set_pixel_position(200, 141)
	lv.tick()
	var first := [lv.is_captured(a), lv.is_captured(b), b.visible]
	b.set_pixel_position(600, 141)
	_ticks(lv, 5)
	var second := [log, lv.is_captured(b), _actives(lv)]
	lv.remove_player(a)
	var removed := [a.visible, a.control_locked, lv.has_captured_players()]
	a.free()
	lv.free()
	if first != [true, false, true]:
		return "primero: %s" % str(first)
	if second != [[[1, 0]], false, [false, true]]:
		return "segundo: %s" % str(second)
	return true if removed == [true, false, false] else "quitado: %s" % str(removed)


func test_c_sin_identificador_o_muerto_no_hace_nada() -> Variant:
	var lv := _mini([[200, -1], [600, 1]])
	var p := _idle(lv, 200)
	var log := _log_stage(lv)
	_ticks(lv, 70)
	var no_id := [log.size(), _actives(lv), p.visible]
	PlayerHealth.kill(p)
	p.set_pixel_position(600, 141)
	lv.tick()
	var dead := [log.size(), _actives(lv)]
	lv.free()
	if no_id != [0, [true, true], true]:
		return "sin identificador: %s" % str(no_id)
	return true if dead == [0, [true, true]] else "muerto: %s" % str(dead)


## A274: sin nadie escuchando special_stage_requested, cada anillo (con o sin
## identificador) da GIANT_RING_BONUS_RINGS con su sonido y desaparece, sin
## capturar ni quitar el escudo, sin marcarlo como usado ni guardar la vuelta,
## y el reloj del jugador sigue avanzando.
func test_c_sin_fases_especiales_da_50_anillos_y_no_captura() -> Variant:
	var save := SaveState.new()
	save.emeralds = 0
	var lv := _mini([[200, 0], [400, -1]], save)
	if lv.special_stages_available():
		lv.free()
		return "special_stages_available debe ser false sin conexión"
	var p := _idle(lv, 50)
	var sounds: Array = []
	for r: GiantRing in lv.giant_rings:
		r.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	_ticks(lv, 61)
	p.shield = PlayerHealth.SHIELD_FIRE
	p.rings = 3
	p.set_pixel_position(200, 141)
	lv.tick()
	var t1 := p.act_time
	var first := [p.rings, p.shield, p.visible, p.control_locked, lv.is_captured(p),
		_actives(lv), save.is_ring_used(1, 0), save.has_return(), sounds.duplicate()]
	p.set_pixel_position(400, 141)
	_ticks(lv, 5)
	var t2 := p.act_time
	var second := [p.rings, p.shield, p.visible, p.control_locked, lv.is_captured(p),
		_actives(lv), save.has_return(), sounds.duplicate(), t2 - t1]
	var log := _log_stage(lv)
	var avail_after := lv.special_stages_available()
	lv.free()
	var want_first := [3 + C.GIANT_RING_BONUS_RINGS, PlayerHealth.SHIELD_FIRE, true, false, false,
		[false, true], false, false, [C.GIANT_RING_SOUND]]
	if first != want_first:
		return "primer anillo: %s" % str(first)
	var want_second := [3 + 2 * C.GIANT_RING_BONUS_RINGS, PlayerHealth.SHIELD_FIRE, true, false, false,
		[false, false], false, [C.GIANT_RING_SOUND, C.GIANT_RING_SOUND], 5]
	if second != want_second:
		return "segundo anillo (sin id): %s" % str(second)
	if not avail_after or not log.is_empty():
		return "tras conectar: available=%s log=%s" % [str(avail_after), str(log)]
	return true


# --- Acto 2 (frame 10) con act2.json ------------------------------------------

## true si el píxel es sólido en alguna capa, por alturas o por anchos.
static func _solid(map: LevelCollisionMap, px: int, py: int) -> bool:
	for layer in [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]:
		var t := map.get_cell_at(layer, px, py)
		if t == null:
			continue
		var col := px & C.TILE_MASK
		var row := py & C.TILE_MASK
		var h := t.height_at(col)
		var w := t.width_at(row)
		if (h > 0 and row >= C.TILE_SIZE - h) or (h < 0 and row < -h) \
				or (w > 0 and col >= C.TILE_SIZE - w) or (w < 0 and col < -w):
			return true
	return false


## A19c: la caja del anillo movido (52x62 en (7404, 194)) no pisa terreno y hay
## suelo debajo de su centro.
func test_a_acto_2_anillo_movido_sin_terreno_y_con_suelo_debajo() -> Variant:
	var map := LevelCollisionMap.load_json(FF2)
	if map == null:
		return "act2.json de colisión no cargó"
	var inside := 0
	for py in range(194, 256):
		for px in range(7404, 7456):
			if _solid(map, px, py):
				inside += 1
	var floor_y := -1
	for py in range(256, map.height_px):
		if _solid(map, 7430, py):
			floor_y = py
			break
	var columns := 0
	for px in range(7404, 7456):
		for py in range(256, map.height_px):
			if _solid(map, px, py):
				columns += 1
				break
	print("A19c terreno: píxeles sólidos en la caja %d, suelo en x=7430 y=%d, columnas con suelo %d/52" % [
		inside, floor_y, columns])
	if inside != 0 or floor_y < 0:
		return "sólidos en la caja %d, suelo %d" % [inside, floor_y]
	return true


## A19c: el id 4, en (7430, -111) en el layout, se carga en (7430, 225).
func test_a_acto_2_tres_anillos_con_el_id_4_movido() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT2)
	if not res.ok:
		return "act2.json no cargó"
	var got := res.giant_rings.map(func(r: GiantRing) -> Array: return [r.id, r.x, r.y, r.ring_id])
	if got != [[4, 7430, 225, 0], [10, 3915, 47, 2], [108, 3345, 705, 1]]:
		return "anillos: %s" % str(got)
	if res.giant_rings[0].rect != Rect2i(7404, 194, 52, 62):
		return "caja: %s" % str(res.giant_rings[0].rect)
	return true


## A19c: Active 31 (7436, 2068) está fuera del mapa (alto 2000). El filtro lo
## descarta como objeto, pero su X sigue asociando el identificador 0.
func test_a_acto_2_marcador_fuera_del_mapa_asocia_igual() -> Variant:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT2))
	var markers: Array = data["objects"].filter(func(e: Dictionary) -> bool:
		return e["params"] is Dictionary and e["params"].get("trigger_type", "") == "special_ring_id_1")
	var got := markers.map(func(e: Dictionary) -> Array: return [int(e["x"]), int(e["y"])])
	if got != [[7436, 2068]] or int(data["height_px"]) != 2000:
		return "marcador: %s, alto %s" % [str(got), str(data["height_px"])]
	var res := ObjectLoader.load_layout(LAYOUT2)
	if res.inert.any(func(o: Dictionary) -> bool: return o["id"] == int(markers[0]["id"])):
		return "el marcador fuera del mapa quedó en la lista inerte"
	var ids := res.giant_rings.filter(func(r: GiantRing) -> bool: return r.id == 4) \
		.map(func(r: GiantRing) -> int: return r.ring_id)
	return true if ids == [0] else "identificador del id 4: %s" % str(ids)


func test_c_acto_2_usado_y_toque_con_los_layouts_reales() -> Variant:
	var save := SaveState.new()
	save.use_ring(2, 2)
	# El identificador 1 usado en el acto 1 no afecta al acto 2.
	save.use_ring(1, 1)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.save_state = save
	H.apply_ff_zone(lv, 2)
	lv.load_level(FF2, WATER, 10, Vector2i(200, 200), LAYOUT2)
	var p := lv.add_player(H.hold(false, false, 4000), 200, 200)
	var log := _log_stage(lv)
	_ticks(lv, 61)
	var actives := _actives(lv)
	p.set_pixel_position(3345, 705)
	p.act_time = 500
	lv.tick()
	var got := [log, save.is_ring_used(2, 1), save.return_frame, save.return_time,
		save.return_x, save.return_y, lv.is_captured(p)]
	# Recargar con la misma partida: ninguno de los dos usados vuelve.
	lv.load_level(FF2, WATER, 10, Vector2i(200, 200), LAYOUT2)
	var released := [p.visible, p.control_locked]
	lv.tick()
	var again := _actives(lv)
	lv.free()
	if actives != [true, false, true]:
		return "activos: %s" % str(actives)
	if got != [[[2, 1]], true, 10, 501, 3345, 705, true]:
		return "toque: %s" % str(got)
	if released != [true, false] or again != [true, false, false]:
		return "recarga: %s %s" % [str(released), str(again)]
	return true


## A19c: tocar el anillo movido con 6 esmeraldas marca el identificador 0 del
## acto 2 y ningún otro.
func test_c_acto_2_toque_del_anillo_movido_marca_el_identificador_0() -> Variant:
	var save := SaveState.new()
	save.emeralds = 6
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.save_state = save
	H.apply_ff_zone(lv, 2)
	lv.load_level(FF2, WATER, 10, Vector2i(200, 200), LAYOUT2)
	var p := lv.add_player(H.hold(false, false, 4000), 200, 200)
	var log := _log_stage(lv)
	_ticks(lv, 61)
	p.set_pixel_position(7430, 225)
	lv.tick()
	var used := []
	for act in [1, 2]:
		for ring_id in 3:
			if save.is_ring_used(act, ring_id):
				used.append([act, ring_id])
	var got := [log, used, save.return_frame, save.return_x, save.return_y, lv.is_captured(p), _actives(lv)]
	lv.free()
	var want := [[[2, 0]], [[2, 0]], 10, 7430, 225, true, [false, true, true]]
	return true if got == want else "toque: %s" % str(got)


# --- d) Toque con 7 esmeraldas ------------------------------------------------

func test_d_toque_con_siete_da_50_anillos() -> Variant:
	var save := SaveState.new()
	save.emeralds = 7
	var lv := _mini([[200, 0]], save)
	var p := _idle(lv, 50)
	var log := _log_stage(lv)
	var sounds: Array = []
	var ring: GiantRing = lv.giant_rings[0]
	ring.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	_ticks(lv, 61)
	p.shield = PlayerHealth.SHIELD_AQUA
	p.rings = 3
	p.set_pixel_position(200, 141)
	_ticks(lv, 10)
	var got := [p.rings, p.shield, ring.active, log.size(), sounds, p.visible, p.control_locked,
		save.is_ring_used(1, 0), save.has_return()]
	lv.free()
	var want := [53, 0, false, 0, ["WarpRing"], true, false, false, false]
	return true if got == want else "con 7: %s" % str(got)


# --- e) Temporizadores --------------------------------------------------------

## Con el jugador encima desde el inicio, el toque llega en el tick con
## tick_count 61 (> 1000 ms), ni antes.
func test_e_el_toque_espera_mas_de_1000_ms() -> Variant:
	for emeralds in [0, 7]:
		var save := SaveState.new()
		save.emeralds = emeralds
		var lv := _mini([[200, 0]], save)
		_log_stage(lv)
		var p := _idle(lv, 200)
		_ticks(lv, 61)
		var before := [_actives(lv), p.rings, p.visible]
		lv.tick()
		var after := [_actives(lv), p.rings, p.visible]
		lv.free()
		if before != [[true], 0, true]:
			return "%d esmeraldas, antes: %s" % [emeralds, str(before)]
		var want: Array = [[false], 50, true] if emeralds == 7 else [[false], 0, false]
		if after != want:
			return "%d esmeraldas, después: %s" % [emeralds, str(after)]
	return true


# --- g) Sin fugas -------------------------------------------------------------

func test_g_liberar_con_anillos_y_destellos_vivos_no_deja_nodos() -> Variant:
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(FF1, WATER, 9, H.apply_ff_zone(lv, 1), LAYOUT1)
	var p := lv.add_player(H.hold(false, false, 100), 3250, 1234)
	_ticks(lv, 20)
	var live: int = lv.giant_rings[0].sparkles.size()
	var ring: WeakRef = weakref(lv.giant_rings[0])
	var player: WeakRef = weakref(p)
	lv.capture_for_special_stage(p, 1, 1)
	lv.free()
	var left: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes
	if live == 0:
		return "no había destellos vivos"
	if left != 0:
		return "quedan %d nodos" % left
	if ring.get_ref() != null or player.get_ref() != null:
		return "el anillo o el jugador siguen vivos"
	return true


# --- f) Destellos -------------------------------------------------------------

func test_f_un_destello_cada_dos_ticks_dentro_de_25_px() -> Variant:
	var lv := _mini([[400, 0]])
	_idle(lv, 200)
	var log: Array = []
	lv.giant_rings[0].effect_requested.connect(func(n: String, p: Vector2i) -> void: log.append([lv.tick_count, n, p]))
	_ticks(lv, 201)
	var live: int = lv.giant_rings[0].sparkles.size()
	lv.free()
	if log.size() != 100 or log[0][0] != 2 or log[1][0] != 4:
		return "destellos: %d, primeros %s" % [log.size(), str(log.slice(0, 2))]
	var lo := Vector2i(9999, 9999)
	var hi := Vector2i(-9999, -9999)
	for e: Array in log:
		if e[1] != "sparklegold":
			return "efecto: %s" % e[1]
		lo = lo.min(e[2])
		hi = hi.max(e[2])
	# x en [375, 424] e y en [105, 154]; con 100 sorteos se ocupa casi todo.
	if lo.x < 375 or hi.x > 424 or lo.y < 105 or hi.y > 154:
		return "fuera de rango: %s %s" % [str(lo), str(hi)]
	if hi.x - lo.x < 40 or hi.y - lo.y < 40:
		return "sin dispersión: %s %s" % [str(lo), str(hi)]
	# 35 ticks de vida y uno cada 2: 18 vivos.
	return true if live == 18 else "vivos: %d" % live


func test_f_solo_con_el_jugador_a_menos_de_230_px() -> Variant:
	var got := []
	for px in [170, 171]:
		var lv := _mini([[400, 0]])
		_idle(lv, px)
		_ticks(lv, 11)
		got.append(lv.giant_rings[0].sparkles.size())
		lv.free()
	return true if got == [0, 5] else "destellos a 230 y 229 px: %s" % str(got)


func test_f_bajan_un_px_por_tick_y_mueren_a_los_35() -> Variant:
	var lv := _mini([[400, 0]])
	var p := _idle(lv, 200)
	_ticks(lv, 3)
	var ring: GiantRing = lv.giant_rings[0]
	if ring.sparkles.size() != 1:
		lv.free()
		return "no salió el primer destello"
	var y0: int = ring.sparkles[0]["y"]
	p.set_pixel_position(50, 141)
	_ticks(lv, 34)
	var last: Array = [ring.sparkles.size(), ring.sparkles[0]["y"] - y0 if ring.sparkles.size() > 0 else -1]
	lv.tick()
	var after := ring.sparkles.size()
	lv.free()
	if last != [1, 34] or after != 0:
		return "vivos y caída: %s, luego %d" % [str(last), after]
	return true


func test_f_deterministas_con_la_misma_semilla() -> Variant:
	var runs := []
	for seed_value in [7, 7, 8]:
		var lv := _mini([[400, 0]])
		lv.rng_seed = seed_value
		_idle(lv, 200)
		var log: Array = []
		lv.giant_rings[0].effect_requested.connect(func(_n: String, p: Vector2i) -> void: log.append(p))
		_ticks(lv, 61)
		runs.append(log)
		lv.free()
	if runs[0] != runs[1]:
		return "misma semilla, distinto resultado"
	return true if runs[0] != runs[2] else "otra semilla, mismo resultado"


## Tope de destellos (F10 #97, menos de 20 vivos entre todos los anillos):
## con dos anillos cerca del jugador, sin tope habría 36 tras 71 ticks.
func test_f_tope_de_20_destellos() -> Variant:
	var lv := _mini([[400, 0], [440, 1]], null, 10)
	_idle(lv, 300)
	var most := 0
	for i in 71:
		lv.tick()
		var total := 0
		for r: GiantRing in lv.giant_rings:
			total += r.sparkles.size()
		most = maxi(most, total)
	lv.free()
	return true if most == C.GIANT_RING_SPARKLE_MAX else "máximo de destellos vivos: %d" % most


# --- SaveState ----------------------------------------------------------------

func test_estado_de_partida_vacio_y_anillos_por_acto() -> Variant:
	var s := SaveState.new()
	if [s.emeralds, s.seventh_emerald_return, s.has_return()] != [0, false, false]:
		return "partida vacía: %s" % str([s.emeralds, s.seventh_emerald_return, s.has_return()])
	for act in [1, 2]:
		for ring_id in 3:
			if s.is_ring_used(act, ring_id):
				return "usado de entrada: %d, %d" % [act, ring_id]
	s.use_ring(1, 2)
	var used := [s.is_ring_used(1, 2), s.is_ring_used(2, 2), s.is_ring_used(1, 1)]
	if used != [true, false, false]:
		return "usados: %s" % str(used)
	s.emeralds = 6
	if s.has_all_emeralds():
		return "6 esmeraldas no son todas"
	s.emeralds = 9
	if [s.emeralds, s.has_all_emeralds()] != [7, true]:
		return "tope de esmeraldas: %d" % s.emeralds
	s.store_return(9, 1234, 3352, 1234)
	var back := [s.has_return(), s.return_frame, s.return_time, s.return_x, s.return_y]
	if back != [true, 9, 1234, 3352, 1234]:
		return "vuelta: %s" % str(back)
	s.clear_return()
	if s.has_return() or s.return_time != 0:
		return "la vuelta no se borró"
	return true
