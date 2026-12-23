class_name DeathEggActor
extends RefCounted
## Actor de la cinemática Death Egg Fall (A230).
##
## Antes eran diccionarios sueltos con claves de texto. Los campos comunes
## (posición, animación, tinta) viven aquí y cada subclase añade los suyos, con
## los nombres de los valores alterables y banderas de Fusion que usaba el
## original. `state()` vuelca todos los campos de un actor para comparar
## corridas tick a tick.

var id: String = ""
var handle: int = 0
var pos := Vector2.ZERO
var order: int = 0
var anim: int = 0
var dir: int = 0
var frame: int = 0
var image: int = 0
var accum: int = 0
var loops: int = 0
var anim_finished := false
var blend := "normal"
var alpha := 1.0
var visible := true
var speed_override := 0
## speed_override solo existía tras _set_actor_anim; se conserva esa presencia.
var has_speed_override := false


## Rellena lo común y devuelve el actor para encadenar en una línea.
func setup(p_id: String, p_handle: int, p_pos: Vector2, p_order: int, p_anim: int,
		p_dir: int, p_blend: String, p_alpha: float) -> DeathEggActor:
	id = p_id
	handle = p_handle
	pos = p_pos
	order = p_order
	anim = p_anim
	dir = p_dir
	blend = p_blend
	alpha = p_alpha
	return self


## X de anclaje de la banda lateral del dibujo (por omisión, la posición).
func anchor_for_draw() -> float:
	return pos.x


## Todos los campos del actor, para la huella de A230.
func state() -> Dictionary:
	var d := {
		"id": id, "handle": handle, "pos": pos, "order": order, "anim": anim,
		"dir": dir, "frame": frame, "image": image, "accum": accum, "loops": loops,
		"anim_finished": anim_finished, "blend": blend, "alpha": alpha,
		"visible": visible,
	}
	if has_speed_override:
		d["speed_override"] = speed_override
	return d


## Nube del fondo (handle de CLOUD_SPEEDS).
class Cloud extends DeathEggActor:
	var speed := 0.0
	var width := 0.0
	var hotspot_x := 0.0

	func state() -> Dictionary:
		var d := super()
		d["speed"] = speed
		d["width"] = width
		d["hotspot_x"] = hotspot_x
		return d


## Flicky que sale volando tras el Tornado.
class Flicky extends DeathEggActor:
	var move_vel := Vector2.ZERO

	func state() -> Dictionary:
		var d := super()
		d["move_vel"] = move_vel
		return d


## Trozo D1..D6 con su movimiento Bouncing Ball (la dirección va en `dir`).
class Debris extends DeathEggActor:
	var move_vel := Vector2.ZERO

	func state() -> Dictionary:
		var d := super()
		d["move_vel"] = move_vel
		return d


## Super Sonic entrando a la escena (#34-#37).
class SuperSonic extends DeathEggActor:
	var alive := false
	var alt_a := 0

	func state() -> Dictionary:
		var d := super()
		d["alive"] = alive
		d["alt_a"] = alt_a
		return d


## Sonic montado en el Tornado (#59).
class Rider extends DeathEggActor:
	var alive := false

	func state() -> Dictionary:
		var d := super()
		d["alive"] = alive
		return d


## Sonic sorprendido, despedido en parábola (#45).
class Surprised extends DeathEggActor:
	var falling := false
	var vx := 0.0
	var vy := 0.0

	func state() -> Dictionary:
		var d := super()
		d["falling"] = falling
		d["vx"] = vx
		d["vy"] = vy
		return d


## Tornado, con sus alterables y banderas (#50-#56, #74).
class Tornado extends DeathEggActor:
	var alt_a := 0
	var alt_b := 0
	var alt_c := 0.0
	var alt_d := 0
	var alt_e := 0
	var alt_f := 0
	var flag_4 := false
	var flag_5 := false

	func state() -> Dictionary:
		var d := super()
		d["alt_a"] = alt_a
		d["alt_b"] = alt_b
		d["alt_c"] = alt_c
		d["alt_d"] = alt_d
		d["alt_e"] = alt_e
		d["alt_f"] = alt_f
		d["flag_4"] = flag_4
		d["flag_5"] = flag_5
		return d


## ME 2 (Master Emerald) que baja al Tornado (#58, #60-#61, #75-#76...).
class Me2 extends DeathEggActor:
	var alive := false
	var alt_a := 0
	var alt_h := 0.0
	var flag_1 := false
	var flag_99 := false

	func state() -> Dictionary:
		var d := super()
		d["alive"] = alive
		d["alt_a"] = alt_a
		d["alt_h"] = alt_h
		d["flag_1"] = flag_1
		d["flag_99"] = flag_99
		return d


## ME (Master Emerald) final, con la bandera 5.
class Me extends DeathEggActor:
	var flag_5 := false

	func state() -> Dictionary:
		var d := super()
		d["flag_5"] = flag_5
		return d


## Metal Sonic embistiendo por una ruta (#62).
class MetalDive extends DeathEggActor:
	var active := false
	var done := false

	func state() -> Dictionary:
		var d := super()
		d["active"] = active
		d["done"] = done
		return d


## Death Egg: sube, se para y cae (#94, #69, #88).
class DeathEgg extends DeathEggActor:
	var falling := false
	var move_vel := Vector2.ZERO

	func state() -> Dictionary:
		var d := super()
		d["falling"] = falling
		d["move_vel"] = move_vel
		return d


## Metal Sonic con la Master Emerald (#80-#86).
class MetalMe extends DeathEggActor:
	var alt_a := 0.0
	var alt_b := 0
	var alt_c := 0
	var alt_d := 0
	var flag_0 := false

	func state() -> Dictionary:
		var d := super()
		d["alt_a"] = alt_a
		d["alt_b"] = alt_b
		d["alt_c"] = alt_c
		d["alt_d"] = alt_d
		d["flag_0"] = flag_0
		return d


## Cohete del Tornado dañado (#59).
class Rocket extends DeathEggActor:
	var alt_a := 0
	var alt_b := 0

	func state() -> Dictionary:
		var d := super()
		d["alt_a"] = alt_a
		d["alt_b"] = alt_b
		return d


## Explosión normal o de trozo, con su ancla de banda lateral.
class Explosion extends DeathEggActor:
	var anchor_x := 0.0

	func anchor_for_draw() -> float:
		return anchor_x

	func state() -> Dictionary:
		var d := super()
		d["anchor_x"] = anchor_x
		return d


## Explosión del Death Egg: posición acumulada además de la dibujada.
class BossExplosion extends DeathEggActor:
	var move_vel := Vector2.ZERO
	var pos_accum := Vector2.ZERO
	var anchor_x := 0.0

	func anchor_for_draw() -> float:
		return anchor_x

	func state() -> Dictionary:
		var d := super()
		d["move_vel"] = move_vel
		d["pos_accum"] = pos_accum
		d["anchor_x"] = anchor_x
		return d


## Destello de la Master Emerald.
class Sparkle extends DeathEggActor:
	var anchor_x := 0.0

	func anchor_for_draw() -> float:
		return anchor_x

	func state() -> Dictionary:
		var d := super()
		d["anchor_x"] = anchor_x
		return d
