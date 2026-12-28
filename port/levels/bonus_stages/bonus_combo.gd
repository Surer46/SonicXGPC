class_name BonusCombo
extends RefCounted
## Combo («link») de las fases de bonus: simulación pura.
## Guía: docs/eventos/bonus-stages.md, §2.2 y §3 (B1 #107-#112, #177-#186).
##
## No conoce el dibujo ni los objetos que lo alimentan: los aros, orbes y el
## acelerón llaman a add(), on_boost() y reset().

## Valor de SpecialValues.E (ticks de duración del combo).
var duration_ticks := 0
## SpecialValues.C: número de eslabones acumulados en la cadena actual.
var count := 0
## SpecialValues.D: ticks que quedan antes de que se corte el combo.
var timer := 0
## linkbonus2: mayor valor alcanzado por link_chain().
var max_link_chain := 0
## SpecialValues.Q: true si ya se usó el acelerón para alargar este eslabón.
var boost_used := false


func _init(p_duration_ticks: int) -> void:
	duration_ticks = p_duration_ticks


## Eslabón visible y multiplicador de puntos: C - 1 cuando C > 1; si no, 0.
func link_chain() -> int:
	return maxi(count - 1, 0)


## Multiplicador aplicado a los puntos de orbes azules y aros (linkchain + 1).
func score_multiplier() -> int:
	return link_chain() + 1


## true cuando el combo está activo (B1 #110, #179, #180: C > 1).
func is_active() -> bool:
	return count > 1


## Suma un eslabón desde cualquier recogida válida (orbe, escudo, vida o aro).
func add() -> void:
	count += 1
	timer = duration_ticks
	boost_used = false
	max_link_chain = maxi(max_link_chain, link_chain())


## Primer acelerón tras una recogida con combo activo (B1 #179, #180).
## Devuelve true si el acelerón contó como eslabón.
func on_boost() -> bool:
	if not is_active() or boost_used:
		return false
	count += 1
	timer = duration_ticks
	boost_used = true
	max_link_chain = maxi(max_link_chain, link_chain())
	return true


## Corta el combo de golpe (peligro Active 15, B1 #69).
func reset() -> void:
	count = 0
	timer = 0
	boost_used = false


## Avanza un tick. Durante el aro de lanzamiento (B1 #108) el reloj se pausa.
func step(launching: bool) -> void:
	if not launching and timer > 0:
		timer -= 1
	if timer == 0:
		reset()
	elif not is_active():
		boost_used = false
