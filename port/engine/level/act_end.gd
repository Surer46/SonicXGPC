class_name ActEnd
extends RefCounted
## Fin de acto de Final Fall (bloque A14): variables EvenMoreValues del fin de acto, cámara de
## jefe (G213 sin el jefe G214), letrero (G215), cápsula (G216) y cuenta de bonos (G217).
## Eventos: docs/eventos/final-fall-fin-de-acto.txt. Cada método cita su evento.
##
## Variables de EvenMoreValues que usan estos grupos:
##   D = finished        fin de acto (#2048 letrero, #2064 cápsula)
##   F = tally_frames    contador de la cuenta de bonos (#2088)
##   G = final_frames    contador final (#2109 / #2110)
##   H = end_kind        1 = letrero, 2 = cápsula (inicial por frame, ver ACT_END_KIND_BY_FRAME)
##   I = boss_is_defeated  jefe derrotado (#2026, lo pone boss_defeated())
##   J = capsule_ready   cápsula lista (#2061: I == 1 y H == 2)
##
## Sin autoload ni singleton (regla 6c): lo crea y lo avanza un Level. No reproduce audio: pide
## los samples por sound_requested(name) con el nombre del sample de Fusion.

const C = preload("res://engine/physics_constants.gd")

## Sample de Fusion que hay que reproducir ('boss', 'zoneend', 'Blip', 'Jingle', ...).
signal sound_requested(sample_name: String)

var finished := 0
var tally_frames := 0
var final_frames := 0
var end_kind := C.ACT_END_KIND_DEFAULT
var boss_is_defeated := 0
var capsule_ready := 0


## H inicial del frame (9 -> 1, 10 -> 2; otro -> letrero).
static func end_kind_for_frame(frame_index: int) -> int:
	return int(C.ACT_END_KIND_BY_FRAME.get(frame_index, C.ACT_END_KIND_DEFAULT))


static func create(frame_index: int) -> ActEnd:
	var a := ActEnd.new()
	a.end_kind = end_kind_for_frame(frame_index)
	return a


## Gancho público (#2026): el jefe fue derrotado. Solo cambia I; el letrero y la cápsula lo leen.
func boss_defeated() -> void:
	boss_is_defeated = 1
