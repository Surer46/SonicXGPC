extends RefCounted
## Bloque A14: fin de acto de Final Fall (G213, G215, G216, G217, G226, #572/#573, #2088).
## Eventos en docs/eventos/final-fall-fin-de-acto.txt.

const C := preload("res://engine/physics_constants.gd")


## H inicial por frame (frame 9 -> 1, frame 10 -> 2) y boss_defeated() solo cambia I.
func test_estado_inicial_por_acto() -> Variant:
	var a1 := ActEnd.create(9)
	var a2 := ActEnd.create(10)
	var other := ActEnd.create(-1)
	var r := [a1.end_kind, a2.end_kind, other.end_kind]
	if r != [1, 2, 1]:
		return "H por frame: %s" % str(r)
	var before := [a1.finished, a1.tally_frames, a1.final_frames, a1.end_kind, a1.capsule_ready]
	a1.boss_defeated()
	var after := [a1.finished, a1.tally_frames, a1.final_frames, a1.end_kind, a1.capsule_ready]
	if before != after or a1.boss_is_defeated != 1 or a2.boss_is_defeated != 0:
		return "boss_defeated(): %s -> %s, I = %d" % [str(before), str(after), a1.boss_is_defeated]
	return true
