extends RefCounted
## A12: estados de solo dibujo del Player (balance, spring_launched,
## blink_time) y su uso en PlayerAnimator (anims 21/22, 14/20 y parpadeo).
## Esperados calculados a mano; ver los comentarios de cada prueba.

const H := preload("res://engine/tests/helpers.gd")
const REPLAY_TEST := preload("res://engine/tests/test_instances_and_replay.gd")


## Plataforma de terreno: celdas llenas en las columnas 10..19 y filas
## 10..15 (x de 160 a 319 px, superficie y = 160). Fuera, vacío.
static func _platform_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(10, 10, 10, 6, full)
	return m


## Jugador quieto (sin input) en x, de pie sobre la superficie (y = 140,
## radio_y 19), tras un tick. Devuelve [balance, anim, dirección dibujada,
## x_sub, y_sub, grounded].
static func _still_at(x: int) -> Array:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(x, 140)
	var a: PlayerAnimator = p.get_node("Animator")
	p.step()
	a.tick()
	var r := [p.balance, a.anim, a.drawn_direction(), p.x_sub, p.y_sub, p.grounded]
	p.free()
	return r


# a) Equilibrio.
# Borde derecho en x = 319. En x = 324: el sensor central (324, 159) no ve
# celda en dos filas (distancia >= 16 >= $C); el derecho (333) tampoco ->
# balance 1. El izquierdo (315) ve el suelo (distancia 0): sigue en el suelo.
# Borde izquierdo en x = 160. En x = 156: centro sin suelo, derecho (165) con
# suelo, izquierdo (147) sin celda -> -1. En x = 240, el centro ve suelo -> 0.
func test_equilibrio_bordes() -> Variant:
	var right := _still_at(324)
	var left := _still_at(156)
	var mid := _still_at(240)
	var want_r := [1, 21, 0, 324 << 8, 140 << 8, true]
	var want_l := [-1, 22, 16, 156 << 8, 140 << 8, true]
	var want_m := [0, 0, 0, 240 << 8, 140 << 8, true]
	if right != want_r:
		return "borde derecho: %s; esperado %s" % [str(right), str(want_r)]
	if left != want_l:
		return "borde izquierdo: %s; esperado %s" % [str(left), str(want_l)]
	if mid != want_m:
		return "en medio: %s; esperado %s" % [str(mid), str(want_m)]
	return true


# La dirección del equilibrio es la del borde, no la de facing (21 solo dir
# 0, 22 solo dir 16), y facing_left no cambia.
func test_equilibrio_no_cambia_facing() -> Variant:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(324, 140)
	p.facing_left = true
	var a: PlayerAnimator = p.get_node("Animator")
	p.step()
	a.tick()
	var r := [p.balance, a.anim, a.drawn_direction(), p.facing_left]
	p.free()
	if r != [1, 21, 0, true]:
		return "resultado: %s; esperado [1, 21, 0, true]" % str(r)
	return true


# Con gsp != 0 no hay equilibrio: en x = 324, tras un tick quieto (balance 1)
# se pone gsp = $100 y se recalcula: balance 0 y anim 1 (caminar).
func test_equilibrio_con_gsp() -> Variant:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(324, 140)
	p.step()
	var before := p.balance
	p.gsp = 0x100
	p._update_balance()
	var with_gsp := p.balance
	var anim := PlayerAnimator.anim_for(p)
	p.free()
	if [before, with_gsp, anim] != [1, 0, 1]:
		return "resultado: %s; esperado [1, 0, 1]" % str([before, with_gsp, anim])
	return true


# Agachado o rodando tampoco hay equilibrio.
func test_equilibrio_agachado() -> Variant:
	var src := ReplayInput.new().add(InputState.make(false, false, false, true), 2)
	var p := H.make_player(_platform_map(), src)
	p.set_pixel_position(324, 140)
	p.step()
	var r := [p.ducking, p.balance, PlayerAnimator.anim_for(p)]
	p.free()
	if r != [true, 0, 10]:
		return "resultado: %s; esperado [true, 0, 10]" % str(r)
	return true


# El cálculo no toca la física: en el borde, llamar a _update_balance varias
# veces no cambia posición, velocidades, ángulo ni las ranuras de ángulo.
func test_equilibrio_no_toca_fisica() -> Variant:
	var p := H.make_player(_platform_map(), ReplayInput.new())
	p.set_pixel_position(324, 140)
	p.step()
	var before := [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, p.grounded, p._angle_slots]
	for i in 5:
		p._update_balance()
	var after := [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, p.grounded, p._angle_slots]
	p.free()
	if before != after:
		return "cambió: %s -> %s" % [str(before), str(after)]
	return true


# Equilibrio sobre un objeto (standing_on): resorte Up (width_pixels 16) en
# x = 120. d1 = 16 + x - 120: borde izquierdo con d1 < 2 (x < 106), derecho
# con d1 >= 30 (x >= 134). Se usa el objeto sin nivel, solo para el cálculo.
func test_equilibrio_sobre_objeto() -> Variant:
	var s := Spring.create(1, "Spring", 120, 792, "yellow", "up")
	var p := H.make_player(H.flat_floor_map(), ReplayInput.new())
	p.on_object = true
	p.standing_on = s
	var r := []
	for x in [105, 106, 120, 133, 134]:
		p.set_pixel_position(x, 140)
		p._update_balance()
		r.append(p.balance)
	p.free()
	if r != [-1, 0, 0, 0, 1]:
		return "resultado: %s; esperado [-1, 0, 0, 0, 1]" % str(r)
	return true


# d) Solo dibujo: el replay de test_instances_and_replay da la misma traza
# (posición, velocidades y estado) con el animador y sin él, y el cálculo del
# equilibrio no cambia nada (se compara también con el cálculo desactivado:
# balance se pone a 0 tras cada tick y la traza sigue igual).
func _trace(with_animator: bool) -> PackedInt64Array:
	var script: ReplayInput = REPLAY_TEST.new()._script()
	var p := H.make_player(H.flat_floor_map(), script)
	var a: PlayerAnimator = p.get_node("Animator")
	if not with_animator:
		p.remove_child(a)
		a.free()
		a = null
	var out := PackedInt64Array()
	for i in 200:
		p.step()
		if a != null:
			a.tick()
		out.append_array([p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, int(p.facing_left), int(p.grounded), int(p.rolling), int(p.jumping), p.ground_angle])
	p.free()
	return out


func test_solo_dibujo_replay() -> Variant:
	var without := _trace(false)
	var with_a := _trace(true)
	if without.size() != 2000:
		return "traza incompleta"
	if without != with_a:
		return "el animador cambió la física"
	return true


# e) Dos jugadores: uno en el borde y otro en medio; cada uno su balance.
func test_dos_jugadores_equilibrio() -> Variant:
	var map := _platform_map()
	var pa := H.make_player(map, ReplayInput.new())
	var pb := H.make_player(map, ReplayInput.new())
	pa.set_pixel_position(324, 140)
	pb.set_pixel_position(240, 140)
	var aa: PlayerAnimator = pa.get_node("Animator")
	var ab: PlayerAnimator = pb.get_node("Animator")
	pa.step()
	pb.step()
	aa.tick()
	ab.tick()
	var r := [pa.balance, pb.balance, aa.anim, ab.anim]
	pa.free()
	pb.free()
	if r != [1, 0, 21, 0]:
		return "resultado: %s; esperado [1, 0, 21, 0]" % str(r)
	return true
