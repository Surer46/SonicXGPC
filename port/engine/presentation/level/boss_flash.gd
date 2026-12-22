class_name BossFlash
extends RefCounted
## 'Boss Destroy' de los jefes (A58): el destello blanco que llena la esquina de
## la vista cuando Eggman o Fang pierden (handle 900 en el Acto 1, 1176 en el
## Acto 2).
##
## El objeto del .mfa lleva dos transiciones Fade: entra de alfa 0 a 1 en 250 ms
## y, cuando los eventos lo destruyen (#2025 Eggman; #143 Fang), sigue en
## pantalla 1000 ms desvaneciéndose antes de liberarse.
##
## Solo lleva el estado del destello (edad y alfa): no conoce nodos ni el nivel.
## LevelEffects decide si algún jefe tiene flash_on, llama a step() y dibuja o
## suelta el sprite con alpha().

## 'Boss Destroy': entrada de alfa 0 a 1 en 250 ms (15 ticks a 60 Hz, #2024 / #141).
const FADE_IN_TICKS := 15
## Salida de alfa 1 a 0 en 1000 ms (60 ticks, #2025 / #143), y entonces se libera.
const FADE_OUT_TICKS := 60

## 'Shield Flash' (F10 #949-#953): blanco (248, 252, 248), transparencia 16/128
## durante 8 ticks; después sube 8 por tick hasta 128 y se quita.
const SHIELD_TRANSP_MAX := 128
const SHIELD_START_TRANSP := 16
const SHIELD_HOLD_TICKS := 8
const SHIELD_FADE_STEP := 8
const SHIELD_COLOR := Color8(248, 252, 248)

## El destello ya se encendió y no ha terminado.
var _on := false
## Ticks de entrada vividos (tope FADE_IN_TICKS).
var _age := 0
## Alfa que se dibuja ahora.
var _alpha := 0.0
## Verdadero en la salida (flash_on ya se apagó).
var _fading := false
## Alfa con la que empezó la salida.
var _start_alpha := 0.0
## Ticks de salida vividos.
var _fade_age := 0
## Estado del destello de escudo ('Shield Flash').
var _shield_active := false
var _shield_ticks := 0
var _shield_transp := 0


## Avanza un tick. on = el jefe tiene flash_on este tick. Devuelve true mientras
## el destello se dibuja (alfa mayor que 0).
func step(on: bool) -> bool:
	if not _on:
		if not on:
			return false
		_on = true
		_age = 0
		_alpha = 0.0
		_fading = false
	elif on and _fading:
		# Se vuelve a encender antes de terminar la salida: sube desde el alfa que
		# tenga, sin saltar a 1 de golpe.
		_fading = false
		_age = roundi(_alpha * float(FADE_IN_TICKS))
	if not _fading:
		if on:
			_age = mini(_age + 1, FADE_IN_TICKS)
			_alpha = clampf(float(_age) / float(FADE_IN_TICKS), 0.0, 1.0)
			return true
		# Se apaga: sale desde el alfa que tenga, también a mitad de la entrada.
		_fading = true
		_start_alpha = _alpha
		_fade_age = 0
	_fade_age += 1
	_alpha = clampf(_start_alpha * (1.0 - float(_fade_age) / float(FADE_OUT_TICKS)), 0.0, 1.0)
	return _alpha > 0.0


## Alfa actual del destello.
func alpha() -> float:
	return _alpha


## Olvida el destello: el siguiente step() con on empieza la entrada de nuevo.
func reset() -> void:
	_on = false
	_age = 0
	_alpha = 0.0
	_fading = false
	_start_alpha = 0.0
	_fade_age = 0
	_shield_active = false
	_shield_ticks = 0
	_shield_transp = 0


## Activa el destello de escudo ('Shield Flash', F10 #949-#953).
func trigger_shield() -> void:
	_shield_active = true
	_shield_ticks = 0
	_shield_transp = SHIELD_START_TRANSP
	_alpha = float(SHIELD_TRANSP_MAX - SHIELD_START_TRANSP) / float(SHIELD_TRANSP_MAX)


## Avanza un tick del destello de escudo. Devuelve true mientras siga visible.
func step_shield() -> bool:
	if not _shield_active:
		return false
	_shield_ticks += 1
	if _shield_ticks > SHIELD_HOLD_TICKS:
		_shield_transp += SHIELD_FADE_STEP
		if _shield_transp >= SHIELD_TRANSP_MAX:
			_shield_active = false
			_alpha = 0.0
			return false
	_alpha = float(SHIELD_TRANSP_MAX - _shield_transp) / float(SHIELD_TRANSP_MAX)
	return true
