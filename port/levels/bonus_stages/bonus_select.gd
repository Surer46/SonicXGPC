class_name BonusSelect
extends RefCounted
## Reglas del selector de fases de bonus (frame 5, "Bonus Stage Controller").
## Simulación pura: no lee teclado ni pantalla y no conoce el dibujo.
## Orden de casillas (§1.2): 1 verde, 2 azul claro, 3 morada, 4 naranja, 5 azul,
## 6 gris, 7 roja (índices 0..6, números de fase 1..7).
##
## Regla decidida por Zuy: solo se puede entrar en las fases cuya esmeralda se
## tiene. Izquierda y derecha saltan a la siguiente casilla disponible y se
## quedan quietas si no hay más; el cursor empieza en la primera disponible.

signal moved
signal chosen(phase: int)
signal denied

const SLOT_COUNT := 7

var cursor := -1
var chosen_phase := 0
var locked := false

var _emeralds: Array[bool] = []
var _records: Array[Dictionary] = []


func _init(p_emeralds: Array, p_records: Array = []) -> void:
	_emeralds.resize(SLOT_COUNT)
	_records.resize(SLOT_COUNT)
	for i in SLOT_COUNT:
		_emeralds[i] = i < p_emeralds.size() and bool(p_emeralds[i])
		if i < p_records.size() and typeof(p_records[i]) == TYPE_DICTIONARY:
			_records[i] = (p_records[i] as Dictionary).duplicate()
		else:
			_records[i] = {}
		if cursor == -1 and _emeralds[i]:
			cursor = i


## true si la casilla i (0..6) tiene su esmeralda obtenida y se puede jugar.
func is_available(slot: int) -> bool:
	return slot >= 0 and slot < SLOT_COUNT and _emeralds[slot]


## Copia de los récords guardados para la casilla i (0..6).
func records_of(slot: int) -> Dictionary:
	if slot < 0 or slot >= SLOT_COUNT:
		return {}
	return _records[slot].duplicate()


## Mueve el cursor a la siguiente casilla disponible hacia la izquierda (-1)
## o derecha (+1). Si no hay otra en ese sentido, no se mueve ni emite moved.
func move(direction: int) -> void:
	if locked or cursor < 0 or direction == 0:
		return
	var step := signi(direction)
	var candidate := cursor + step
	while candidate >= 0 and candidate < SLOT_COUNT:
		if _emeralds[candidate]:
			cursor = candidate
			moved.emit()
			return
		candidate += step


## Confirma la casilla bajo el cursor. Sin fases disponibles no hace nada.
func confirm() -> void:
	if locked or cursor < 0 or not is_available(cursor):
		return
	chosen_phase = cursor + 1
	locked = true
	chosen.emit(chosen_phase)


## Selección directa (p. ej. toque en pantalla). Una bloqueada emite denied.
func choose(slot: int) -> void:
	if locked:
		return
	if not is_available(slot):
		denied.emit()
		return
	cursor = slot
	chosen_phase = slot + 1
	locked = true
	chosen.emit(chosen_phase)
