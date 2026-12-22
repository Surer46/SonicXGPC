class_name AttractedRing
extends LevelObject
## Anillo atraído por el escudo eléctrico (A171, Obj_Attracted_Ring de S3K).
##
## Level lo crea cuando un Ring activo cae dentro del alcance de un jugador con
## PlayerHealth.SHIELD_LIGHTNING: el Ring pasa a inactivo y este objeto nace en
## su centro con velocidad 0. Sigue a ese jugador:
##   - cada eje acelera hacia él con RING_MAGNET_ACCEL;
##   - si la velocidad del eje va en sentido contrario, usa RING_MAGNET_TURN
##     (frena más deprisa);
##   - después, posición += velocidad (en subpíxeles).
## Atraviesa paredes y suelo (no consulta el mapa de colisión). Se recoge con la
## caja de Touch_Rings (Ring.touch_list). Si su jugador pierde el escudo, muere
## o sale del nivel, Level lo suelta como LostRing con su posición y velocidad.

const C = preload("res://engine/physics_constants.gd")

## Posición en subpíxeles (1/256 de píxel). x / y (LevelObject) es la palabra
## de píxeles, que actualiza step_ring().
var x_sub := 0
var y_sub := 0
var xsp := 0
var ysp := 0
## Jugador al que sigue.
var player: Player = null


static func create(px: int, py: int, p: Player) -> AttractedRing:
	var r := AttractedRing.new()
	r.kind = "attracted_ring"
	r.object_name = "attracted_ring"
	r.x = px
	r.y = py
	r.x_sub = px << C.SUBPIXEL_SHIFT
	r.y_sub = py << C.SUBPIXEL_SHIFT
	r.player = p
	return r


## Un tick de movimiento, por eje e independiente.
func step_ring() -> void:
	if not active or player == null:
		return
	var dx := player.pixel_x() - x
	if dx != 0:
		xsp += _accel(xsp, dx)
	x_sub += xsp
	x = x_sub >> C.SUBPIXEL_SHIFT
	var dy := player.pixel_y() - y
	if dy != 0:
		ysp += _accel(ysp, dy)
	y_sub += ysp
	y = y_sub >> C.SUBPIXEL_SHIFT


## Aceleración del eje: hacia el jugador; más fuerte si ya se movía en contra.
static func _accel(speed: int, delta: int) -> int:
	var dir := 1 if delta > 0 else -1
	if speed != 0 and (speed > 0) != (delta > 0):
		return C.RING_MAGNET_TURN * dir
	return C.RING_MAGNET_ACCEL * dir
