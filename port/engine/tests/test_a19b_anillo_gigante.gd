extends RefCounted
## A19b: anillo gigante de Final Fall (Active 28). Frame 9 G9 #163 y G211
## #1932-#1943; frame 10 G6 #97 y G206 #1847-#1858.
## Los valores esperados son literales sacados de los eventos y de los layouts.

const H := preload("res://engine/tests/helpers.gd")
const C = preload("res://engine/physics_constants.gd")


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
