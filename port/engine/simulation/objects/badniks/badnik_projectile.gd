class_name BadnikProjectile
extends LevelObject
## Proyectil de un badnik (bloque A9): bolas del Crabmeat, bala del
## Buzzbomber, Shooterbullet, flechas del Asteron y lengua de la Mantis.
##
## Se mueve en subpíxeles (x_sub += xsp, y_sub += ysp, ysp += gravity), no
## choca con el terreno (las balas de Fusion lo atraviesan) y se borra al
## salir del mapa o al acabar su vida (life > 0). Al tocar al jugador
## (TouchResponse, como Touch_Hurt de S2: rodar no lo destruye) le hace daño
## con Touch_ChkHurt y desaparece. Sin gráficos en A9.

const C = preload("res://engine/physics_constants.gd")

var x_sub := 0
var y_sub := 0
var xsp := 0
var ysp := 0
var gravity := 0
## Media caja de contacto.
var half_w := C.PROJECTILE_DEFAULT_HALF
var half_h := C.PROJECTILE_DEFAULT_HALF
## Ticks de vida que quedan (0 = sin límite).
var life := 0
## Badnik que lo creó.
var source: Badnik = null
## true si desaparece al herir (#1286: la bala del Buzzbomber no se destruye).
var destroy_on_hit := true
## true si desaparece al tocar a un jugador invencible o invulnerable post-golpe
## (#1716: Shooterbullet).
var destroy_on_invincible := false


static func create(p_name: String, px: int, py: int, p_xsp: int, p_ysp: int, p_gravity: int,
		hw: int, hh: int) -> BadnikProjectile:
	var b := BadnikProjectile.new()
	b.setup(p_name, px, py, p_xsp, p_ysp, p_gravity, hw, hh)
	return b


func setup(p_name: String, px: int, py: int, p_xsp: int, p_ysp: int, p_gravity: int,
		hw: int, hh: int) -> void:
	object_name = p_name
	kind = "projectile"
	x = px
	y = py
	spawn_x = px
	spawn_y = py
	x_sub = px << C.SUBPIXEL_SHIFT
	y_sub = py << C.SUBPIXEL_SHIFT
	xsp = p_xsp
	ysp = p_ysp
	gravity = p_gravity
	half_w = hw
	half_h = hh


func touchable() -> bool:
	return active


## Contacto con el jugador p. Devuelve true si el proyectil desaparece.
func touch(p: Player, level: Node) -> bool:
	var hurt := PlayerHealth.touch_chk_hurt(p, x, level as Level)
	var immune := not p.hurt and not p.dead and (p.invincible or p.invulnerable_time > 0)
	if (hurt and destroy_on_hit) or (immune and destroy_on_invincible):
		active = false
		return true
	return false


func step(level: Node) -> void:
	if not active:
		return
	x_sub += xsp
	y_sub += ysp
	ysp += gravity
	x = x_sub >> C.SUBPIXEL_SHIFT
	y = y_sub >> C.SUBPIXEL_SHIFT
	if life > 0:
		life -= 1
		if life == 0:
			active = false
			return
	var map: LevelCollisionMap = level.collision_map
	if map != null and (x < 0 or x >= map.width_px or y < 0 or y >= map.height_px):
		active = false
