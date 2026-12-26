class_name ClassicTilt
extends RefCounted
## Inclinación de ANIMATION = CLASSIC (A285, A338, A363): el ángulo del suelo
## redondeado a 8 posturas de 45°, sin que un bache haga dar tirones al dibujo.
## Solo dibujo: una instancia por animador, un update() por tick.

const C = preload("res://engine/physics_constants.gd")
const ANGLE_HALF := 0x80
const ANGLE_MASK := 0xFF

## Sonic 3 (loc_126A4), con el ángulo del suelo (0..255, MD):
## sector = ((ángulo - (1 si 0 < ángulo < $80)) + $10) >> 5 (byte).
const SECTOR_BIAS := 0x10
const SECTOR_SHIFT := 5
const SECTOR_STEP := 0x20
## Con sector anterior se mantiene mientras la diferencia con signo respecto a su
## centro no pase de $10 + este margen.
const MARGIN := 8
## El margen solo salva baches: pasados esta distancia (subpíxeles) y estos ticks
## dentro de él, manda el suelo. Un bache mide un tile; los ticks cuentan cuando
## se cruza en un par de ellos.
const HOLD_DISTANCE := 24 << C.SUBPIXEL_SHIFT
const HOLD_TICKS := 8
## Tras girar no vuelve a la postura anterior en estos ticks, salvo que el suelo
## se aparte más de RETURN_LIMIT (90°). Seguir girando, como en un loop, no espera.
const RETURN_TICKS := 8
const RETURN_LIMIT := 0x40

## Postura actual (0..7, sentido horario en pantalla); -1 sin pose que gire.
var sector := -1
var _previous := -1
var _age := 0
var _held_distance := 0
var _held_ticks := 0


func reset() -> void:
	sector = -1
	_previous = -1
	_age = 0
	_release_hold()


## Avanza un tick y devuelve la postura.
func update(p: Player) -> int:
	_age += 1
	var next := _wanted(p)
	if next == sector or _returns_too_soon(next, p.ground_angle):
		return sector
	_previous = sector
	sector = next
	_age = 0
	_release_hold()
	return sector


## Postura que pide el suelo, contando el margen contra baches.
func _wanted(p: Player) -> int:
	var floor_sector := sector_from_angle(p.ground_angle)
	if floor_sector == sector:
		_release_hold()
		return sector
	# En el aire no hay baches: manda el ángulo.
	if not p.grounded:
		return floor_sector
	_held_distance += absi(p.gsp)
	_held_ticks += 1
	if _held_distance >= HOLD_DISTANCE and _held_ticks >= HOLD_TICKS:
		return floor_sector
	return sector_step(p.ground_angle, sector)


func _returns_too_soon(next: int, angle: int) -> bool:
	return next == _previous and _age < RETURN_TICKS and _distance(angle, sector) <= RETURN_LIMIT


func _release_hold() -> void:
	_held_distance = 0
	_held_ticks = 0


## Sector del ángulo, sin estado (Sonic_Animate).
static func sector_from_angle(angle: int) -> int:
	var a := angle & ANGLE_MASK
	if a > 0 and a < ANGLE_HALF:
		a -= 1
	return ((a + SECTOR_BIAS) & ANGLE_MASK) >> SECTOR_SHIFT


## Regla con margen (A285), función pura: conserva previous_sector dentro del
## margen; al pasarlo, el del ángulo (puede saltar más de uno). Negativo: ninguno.
static func sector_step(angle: int, previous_sector: int) -> int:
	if previous_sector < 0 or _distance(angle, previous_sector) > SECTOR_BIAS + MARGIN:
		return sector_from_angle(angle)
	return previous_sector


## Diferencia entre el ángulo y el centro del sector, sin signo.
static func _distance(angle: int, of_sector: int) -> int:
	var center := of_sector * SECTOR_STEP
	return absi(((angle - center + ANGLE_HALF) & ANGLE_MASK) - ANGLE_HALF)
