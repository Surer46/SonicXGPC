extends RefCounted
## A545: los giros de Wood Works que el medidor daba por fallidos, recorridos
## desde una llegada del nivel (docs/eventos/wood-works-revision.md, sección 4).
## Las llegadas salen de tools/giros/alcanzables.gd ("real"); ninguna necesita
## objetos, así que basta la colisión del acto.

const T := preload("res://engine/tests/test_a485_giros_360.gd")

const LAYER_A := LevelCollisionMap.Layer.A
const LAYER_B := LevelCollisionMap.Layer.B
const TICKS := 120
const SETTLE_TICKS := 30
## Altura del centro sobre el suelo al colocar al jugador.
const DROP := 26
## Margen para dar un punto del recorrido por visitado.
const NEAR := Vector2i(16, 16)
const MIN_SPEED := 0x400


## Ticks desde la salida: [centro, en el suelo, gsp].
static func _ride(act: String, start: Vector2i, layer: int, dir: int, speed: int,
		rolling: bool) -> Array:
	var level: Level = T._make_level(T.ACTS[act])
	var pilot := T.Pilot.new()
	var p := level.add_player(pilot, start.x, start.y - DROP)
	p.invincible = true
	p.collision_layer_index = layer
	level.camera.set_target(p)
	level.camera.reset_to_target()
	for i in SETTLE_TICKS:
		level.tick()
		if p.grounded and p.gsp == 0:
			break
	pilot.dir = dir
	p.facing_left = dir < 0
	p.gsp = speed * dir
	p.xsp = speed * dir
	if rolling:
		PlayerRoll.start_rolling(p)
	var track := []
	for i in TICKS:
		level.tick()
		track.append([Vector2i(p.pixel_x(), p.pixel_y()), p.grounded, p.gsp])
	level.free()
	return track


## Pasa por todos los puntos en orden y, del primero al último, sin despegarse
## ni perder la velocidad.
static func _follows(track: Array, points: Array) -> Variant:
	var next := 0
	for i in track.size():
		var at: Vector2i = track[i][0]
		if next > 0 and (not track[i][1] or absi(track[i][2]) < MIN_SPEED):
			return "tick %d: suelo %s, gsp %d en %s" % [i, track[i][1], track[i][2], at]
		var off: Vector2i = (at - points[next]).abs()
		if off.x <= NEAR.x and off.y <= NEAR.y:
			next += 1
			if next == points.size():
				return true
	return "no pasa por %s" % points[next]


func test_el_sitio_22_del_acto_1() -> Variant:
	var track := _ride("wood_works 1", Vector2i(5764, 841), LAYER_A, -1, 0xC00, false)
	return _follows(track, [Vector2i(5168, 839), Vector2i(5222, 791), Vector2i(5265, 827),
			Vector2i(5235, 886), Vector2i(5170, 912)])


## Sitio 65 del Acto 1: la pista acaba de verdad en la cara del tambor.
func test_el_sitio_65_del_acto_1_acaba_en_pared() -> Variant:
	var track := _ride("wood_works 1", Vector2i(13730, 288), LAYER_B, -1, 0xC00, false)
	var last: Array = track.back()
	var at: Vector2i = last[0]
	var stopped: bool = last[1] and absi(last[2]) < MIN_SPEED and at.y == 371 \
			and at.x >= 13286 and at.x <= 13292
	return true if stopped else "acaba en %s, suelo %s, gsp %d" % [at, last[1], last[2]]


func test_el_sitio_23_del_acto_2() -> Variant:
	var track := _ride("wood_works 2", Vector2i(7388, 2257), LAYER_A, -1, 0x1000, false)
	return _follows(track, [Vector2i(6945, 2208), Vector2i(7070, 1953), Vector2i(6950, 1738),
			Vector2i(6946, 1698), Vector2i(7002, 1574)])


## A este giro no entra ninguna llegada desde 300 px: se sale de la cima.
func test_el_sitio_29_del_acto_2() -> Variant:
	var track := _ride("wood_works 2", Vector2i(8592, 345), LAYER_A, 1, 0xE00, true)
	return _follows(track, [Vector2i(8714, 433), Vector2i(8839, 554), Vector2i(8881, 465),
			Vector2i(8790, 484), Vector2i(8860, 645), Vector2i(8992, 561)])


## Sitio 32 del Acto 2: Sonic baja la cúpula entera y solo la deja donde acaba
## su curva (y 1779).
func test_el_sitio_32_del_acto_2_acaba_al_pie_de_la_cupula() -> Variant:
	var track := _ride("wood_works 2", Vector2i(8756, 1726), LAYER_A, 1, 0x800, false)
	var whole: Variant = _follows(track, [Vector2i(8953, 1664), Vector2i(9084, 1712),
			Vector2i(9102, 1771)])
	if typeof(whole) != TYPE_BOOL:
		return whole
	for tick: Array in track:
		var at: Vector2i = tick[0]
		# Antes del giro hay un hueco que se salta.
		if not tick[1] and at.x > 9000:
			return true if at.y >= 1779 else "se suelta antes, en %s" % at
	return "no llega a dejar la cúpula"
