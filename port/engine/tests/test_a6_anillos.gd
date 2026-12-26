extends RefCounted
## Bloque A6: anillos (Touch_Rings, s2.asm L32000) y cambiadores de capa
## (eventos #514-#517 del original), en un nivel sintético cargado en memoria
## (Level.load_map + set_objects).
##
## Esperados calculados a mano (entrega A6, sección "Cálculos a mano"), no
## llamando al motor.

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
## Último tick sin tocar el anillo: hace falta px + 13 >= 100 - 8 (A331).
const LAST_FREE_FRAME := 24


static func _lv(map: LevelCollisionMap) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(map)
	return lv


# --- Anillos -------------------------------------------------------------------
# Suelo plano (superficie y = 160), jugador de pie en (64, 140) caminando a la
# derecha: x_sub = 16384 + 6n(n+1) tras n frames.
# Caja del jugador: px - 13 a px + 13. Anillo en (100, 140), 8 px a cada lado:
# toca con px en [79, 121].
# Frame 24: x_sub = 16384 + 3600 = 19984 -> px 78 (no toca).
# Frame 25: x_sub = 16384 + 3900 = 20284 -> px 79: lo recoge.

func test_anillo_frame_y_contador() -> Variant:
	var lv := _lv(H.flat_floor_map())
	var ring := Ring.create(1, "Ring", 100, 140)
	lv.set_objects([ring], [], [])
	var p := lv.add_player(H.hold(true, false, 40), 64, 140)
	var got_frame := -1
	var px_before := -1
	for f in range(1, 41):
		lv.tick()
		if f == LAST_FREE_FRAME:
			px_before = p.pixel_x()
			if p.rings != 0 or not ring.active:
				lv.free()
				return "frame %d: ya lo recogió (px %d)" % [LAST_FREE_FRAME, px_before]
		if got_frame < 0 and p.rings > 0:
			got_frame = f
	var r := [px_before, got_frame, p.rings, ring.active, lv.active_ring_count()]
	lv.free()
	if r != [78, LAST_FREE_FRAME + 1, 1, false, 0]:
		return "px antes, frame, anillos, activo, activos: %s" % str(r)
	return true


## Dos jugadores idénticos tocan el anillo en el mismo tick (frame 31): lo
## recoge el primero de level.players; el segundo se queda en 0.
func test_anillo_dos_jugadores_mismo_tick() -> Variant:
	var lv := _lv(H.flat_floor_map())
	var ring := Ring.create(1, "Ring", 100, 140)
	lv.set_objects([ring], [], [])
	var p1 := lv.add_player(H.hold(true, false, 40), 64, 140)
	var p2 := lv.add_player(H.hold(true, false, 40), 64, 140)
	for f in 31:
		lv.tick()
	var r := [p1.pixel_x(), p2.pixel_x(), p1.rings, p2.rings, ring.active]
	for f in 9:
		lv.tick()
	r.append(p2.rings)
	lv.free()
	if r != [87, 87, 1, 0, false, 0]:
		return "px1, px2, anillos1, anillos2, activo, anillos2 final: %s" % str(r)
	return true


## Sin set_objects (sin layout) los anillos no se tocan y el tick no cambia.
func test_sin_layout_no_hay_objetos() -> Variant:
	var lv := _lv(H.flat_floor_map())
	var p := lv.add_player(H.hold(true, false, 40), 64, 140)
	for f in 31:
		lv.tick()
	var r := [lv.has_layout, p.use_map_switchers, p.rings, p.pixel_x()]
	lv.free()
	if r != [false, true, 0, 87]:
		return "sin layout: %s" % str(r)
	return true


# --- Cambiadores de capa -----------------------------------------------------
# Caja del Player de Fusion: [px - 14, px + 14) x [py - 14, py + 14).
# Cambiador To1 en Rect2i(100, 116, 16, 48). Con py = 140 la caja vertical
# [126, 154) solapa [116, 164). En x solapa si px + 14 > 100 -> px >= 87.
# Mismo camino que el anillo: frame 30 px 85 (capa A), frame 31 px 87 (capa B).

func test_cambiador_to1_frame_literal() -> Variant:
	var lv := _lv(H.flat_floor_map())
	var sw := LayerSwitcher.create(1, "LayerChange_To1", Rect2i(100, 116, 16, 48), 1)
	lv.set_objects([], [sw], [])
	var p := lv.add_player(H.hold(true, false, 40), 64, 140)
	var changed := -1
	for f in range(1, 41):
		lv.tick()
		if changed < 0 and p.collision_layer_index == LevelCollisionMap.Layer.B:
			changed = f
	var r := [changed, p.use_map_switchers]
	lv.free()
	if r != [31, false]:
		return "frame del cambio, use_map_switchers: %s; esperado [31, false]" % str(r)
	return true


## Switch (to_layer -1): #516 con XSpeed > 0 -> B; #517 con XSpeed < 0 -> A;
## con XSpeed == 0 no cambia. Jugador apoyado en (108, 140), dentro del
## cambiador Rect2i(100, 116, 16, 48); se fija gsp antes de apply_all.
func test_cambiador_switch_por_signo_de_xspeed() -> Variant:
	var map := H.flat_floor_map()
	var sw := LayerSwitcher.create(1, "LayerChange_Switch", Rect2i(100, 116, 16, 48), -1)
	var p := H.make_player(map, ReplayInput.new())
	p.set_pixel_position(108, 140)
	var r := []
	p.gsp = 0
	LayerSwitcher.apply_all(p, [sw])
	r.append(p.collision_layer_index)
	p.gsp = 1
	LayerSwitcher.apply_all(p, [sw])
	r.append(p.collision_layer_index)
	p.gsp = 0
	LayerSwitcher.apply_all(p, [sw])
	r.append(p.collision_layer_index)
	p.gsp = -1
	LayerSwitcher.apply_all(p, [sw])
	r.append(p.collision_layer_index)
	# Fuera (px 70: caja [56, 84) no llega a 100): no cambia.
	p.set_pixel_position(70, 140)
	p.gsp = 1
	LayerSwitcher.apply_all(p, [sw])
	r.append(p.collision_layer_index)
	p.free()
	var a := LevelCollisionMap.Layer.A
	var b := LevelCollisionMap.Layer.B
	if r != [a, b, b, a, a]:
		return "capas: %s; esperado [A, B, B, A, A]" % str(r)
	return true
