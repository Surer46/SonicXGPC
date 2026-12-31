class_name BonusResults
extends RefCounted
## Resultados de una fase de bonus ganada: premios, conteo y salida. Simulación
## pura; la vista lee los valores. Guía: docs/eventos/bonus-stages.md, §2.6.

signal fanfare
signal blip
signal jingle
signal flashed
signal finished

const _C := preload("res://engine/physics_constants.gd")
## El periodo del 'Blip' en milésimas de tick (1000 por tick), sin decimales.
const _BLIP_PERIOD := _C.BONUS_RESULT_BLIP_MS * _C.BONUS_CLOCK_TICKS_PER_SECOND
const _UNITS_PER_TICK := 1000

## T: ticks desde la victoria. Los rótulos entran entre BONUS_RESULT_SLIDE_*_T.
var t := 0
## Premios que quedan por contar.
var link_bonus := 0
var ring_bonus := 0
var orb_bonus := 0
## specialtotal: empieza en los puntos de la fase y recibe los premios.
var total := 0
## Premios ya pasados a la puntuación.
var awarded := 0
## La fase ya no avanza (T > 40).
var flight_stopped := false
var done := false

## T en que acabó el conteo y sonó 'Jingle'; -1 mientras se cuenta.
var _jingle_t := -1
var _blip_units := 0


func _init(blue_orbs: int, rings: int, max_link_chain: int, score: int) -> void:
	orb_bonus = blue_orbs * _C.BONUS_RESULT_ORB_VALUE
	ring_bonus = rings * _C.BONUS_RESULT_RING_VALUE
	link_bonus = max_link_chain * _C.BONUS_RESULT_LINK_VALUE
	total = score


func step() -> void:
	if done:
		return
	t += 1
	flight_stopped = t > _C.BONUS_RESULT_STOP_T
	if t == _C.BONUS_RESULT_FANFARE_T + 1:
		fanfare.emit()
	if t <= _C.BONUS_RESULT_TALLY_T:
		return
	if _jingle_t < 0:
		_tally()
		return
	var waited := t - _jingle_t
	if waited == _C.BONUS_RESULT_FLASH_TICKS:
		flashed.emit()
	if waited >= _C.BONUS_RESULT_EXIT_TICKS:
		done = true
		finished.emit()


## Un paso por tick, en orden: combo, anillos y orbes.
func _tally() -> void:
	if orb_bonus > 0:
		_blip_units += _UNITS_PER_TICK
		if _blip_units >= _BLIP_PERIOD:
			_blip_units -= _BLIP_PERIOD
			blip.emit()
	var amount := 0
	if link_bonus > 0:
		amount = mini(link_bonus, _C.BONUS_RESULT_TALLY_STEP)
		link_bonus -= amount
	elif ring_bonus > 0:
		amount = mini(ring_bonus, _C.BONUS_RESULT_TALLY_STEP)
		ring_bonus -= amount
	elif orb_bonus > 0:
		amount = mini(orb_bonus, _C.BONUS_RESULT_TALLY_STEP)
		orb_bonus -= amount
	total += amount
	awarded += amount
	if link_bonus + ring_bonus + orb_bonus == 0:
		_jingle_t = t
		jingle.emit()
