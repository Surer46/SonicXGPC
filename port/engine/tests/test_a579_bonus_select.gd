extends RefCounted
## Pruebas de BonusSelect (A579): reglas del selector de fases de bonus.
## Verifica disponibilidad por esmeraldas, saltos del cursor, señales y bloqueo
## tras elegir una fase.

const SelectScript = preload("res://levels/bonus_stages/bonus_select.gd")


func _make_emeralds(indices: Array[int]) -> Array[bool]:
	var arr: Array[bool] = []
	arr.resize(SelectScript.SLOT_COUNT)
	for i in SelectScript.SLOT_COUNT:
		arr[i] = indices.has(i)
	return arr


func test_only_emeralds_1_and_4_available_and_skips_2_3():
	var records := [
		{"best_link": 12, "best_score": 3400, "best_orbs": 50},
		{},
		{},
		{"best_link": 5, "best_score": 1000, "best_orbs": 20},
		{},
		{},
		{},
	]
	var sel = SelectScript.new(_make_emeralds([0, 3]), records)
	var moved_count := [0]
	var chosen_phases: Array[int] = []
	var denied_count := [0]
	sel.moved.connect(func(): moved_count[0] += 1)
	sel.chosen.connect(func(phase: int): chosen_phases.append(phase))
	sel.denied.connect(func(): denied_count[0] += 1)

	if sel.cursor != 0:
		return "cursor inicial esperaba 0, fue %d" % sel.cursor
	if not sel.is_available(0) or not sel.is_available(3):
		return "fases 1 y 4 deberían estar disponibles"
	if sel.is_available(1) or sel.is_available(2) or sel.is_available(4) or sel.is_available(5) or sel.is_available(6):
		return "solo fases 1 y 4 deberían estar disponibles"
	if sel.records_of(0).get("best_score") != 3400 or sel.records_of(3).get("best_orbs") != 20:
		return "records_of() no devolvió los récords esperados"

	# Izquierda desde la primera disponible no se mueve.
	sel.move(-1)
	if sel.cursor != 0 or moved_count[0] != 0:
		return "move(-1) en la primera disponible no debe mover ni emitir moved"

	# Derecha salta las casillas 2 y 3 (índices 1 y 2) hasta la 4 (índice 3).
	sel.move(1)
	if sel.cursor != 3 or moved_count[0] != 1:
		return "move(1) debía saltar a índice 3 (cursor=%d, moved=%d)" % [sel.cursor, moved_count[0]]

	# Derecha desde la última disponible no se mueve.
	sel.move(1)
	if sel.cursor != 3 or moved_count[0] != 1:
		return "move(1) en la última disponible no debe mover ni emitir moved"

	# Izquierda vuelve a la 1 (índice 0).
	sel.move(-1)
	if sel.cursor != 0 or moved_count[0] != 2:
		return "move(-1) debía volver a índice 0 (cursor=%d, moved=%d)" % [sel.cursor, moved_count[0]]

	# Confirmar elige fase 1 y bloquea entrada posterior.
	sel.confirm()
	if chosen_phases != [1] or not sel.locked:
		return "confirm() debía emitir chosen(1) y bloquear, fue %s locked=%s" % [chosen_phases, sel.locked]
	sel.move(1)
	sel.confirm()
	sel.choose(3)
	if sel.cursor != 0 or chosen_phases != [1] or moved_count[0] != 2 or denied_count[0] != 0:
		return "tras elegir no debe aceptar más entrada"
	return true


func test_single_emerald_never_moves():
	var sel = SelectScript.new(_make_emeralds([4]))
	var moved_count := [0]
	sel.moved.connect(func(): moved_count[0] += 1)
	if sel.cursor != 4:
		return "cursor inicial esperaba 4, fue %d" % sel.cursor
	sel.move(-1)
	sel.move(1)
	if sel.cursor != 4 or moved_count[0] != 0:
		return "con una sola esmeralda el cursor no debe moverse (cursor=%d, moved=%d)" % [sel.cursor, moved_count[0]]
	return true


func test_all_seven_emeralds_reach_every_slot():
	var sel = SelectScript.new(_make_emeralds([0, 1, 2, 3, 4, 5, 6]))
	var visited: Array[int] = [sel.cursor]
	for _i in 6:
		sel.move(1)
		visited.append(sel.cursor)
	if visited != [0, 1, 2, 3, 4, 5, 6]:
		return "recorrido derecha inesperado: %s" % [visited]
	sel.confirm()
	if sel.chosen_phase != 7:
		return "confirm() esperaba fase 7, fue %d" % sel.chosen_phase
	return true


func test_no_emeralds_confirm_does_nothing():
	var sel = SelectScript.new(_make_emeralds([]))
	var chosen_count := [0]
	var moved_count := [0]
	sel.chosen.connect(func(_p: int): chosen_count[0] += 1)
	sel.moved.connect(func(): moved_count[0] += 1)
	if sel.cursor != -1:
		return "sin esmeraldas el cursor esperaba -1, fue %d" % sel.cursor
	sel.move(-1)
	sel.move(1)
	sel.confirm()
	if chosen_count[0] != 0 or moved_count[0] != 0 or sel.locked:
		return "sin esmeraldas no debe moverse ni elegir"
	return true


func test_choose_blocked_emits_denied_and_available_chooses():
	var sel = SelectScript.new(_make_emeralds([0, 3]))
	var denied_count := [0]
	var chosen_phases: Array[int] = []
	var moved_count := [0]
	sel.denied.connect(func(): denied_count[0] += 1)
	sel.chosen.connect(func(phase: int): chosen_phases.append(phase))
	sel.moved.connect(func(): moved_count[0] += 1)

	sel.choose(1)
	sel.choose(2)
	sel.choose(-1)
	sel.choose(7)
	if denied_count[0] != 4 or not chosen_phases.is_empty() or sel.locked:
		return "choose() en bloqueada o fuera de rango debía emitir denied sin elegir (denied=%d)" % denied_count[0]

	sel.choose(3)
	if chosen_phases != [4] or not sel.locked or sel.cursor != 3 or moved_count[0] != 0:
		return "choose(3) debía elegir fase 4 directamente (chosen=%s, cursor=%d, moved=%d)" % [chosen_phases, sel.cursor, moved_count[0]]
	return true
