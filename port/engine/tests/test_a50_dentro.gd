extends RefCounted
## A50: Sonic no se mete dentro del terreno al caminar o rodar bajo un saliente.
##
## Causa (medida con el mono de port/.scratch/a50_mono.gd en Final Fall Acto 1):
## en el suelo, el sensor de pared mira 8 px por DEBAJO del centro (CalcRoomInFront,
## S2) y no ve un techo o saliente que baja por delante. En Acto 1, capa A, el
## saliente que arranca en x = 3515 y baja hasta y = 2079 sobre un pasillo hacia el
## suelo en y = 2096 dejaba el centro de Sonic dentro del sólido. PlayerGround.body_clip_guard
## deshace el avance cuando la cabeza se hunde height_radius - BODY_CLIP_MARGIN px.

const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a3_terreno.gd")


## Píxel sólido para cuerpo y paredes (celda FULL con la columna de su altura).
static func _solid(m: LevelCollisionMap, px: int, py: int) -> bool:
	var t := m.get_cell_at(LevelCollisionMap.Layer.A, px, py)
	if t == null or not t.is_solid_all_sides():
		return false
	var h := t.heights[px & 15]
	var ry := py & 15
	if h > 0:
		return ry >= 16 - h
	if h < 0:
		return ry < -h
	return false


## Caso real (sonda, punto (3103, 2023), semilla 22): cae a (3512, 2076) y corre a
## la derecha con la derecha mantenida. Sin la guardia el centro llegaba a x = 3519
## (dentro del saliente) con gsp subiendo.
func test_caminar_bajo_saliente_no_mete_el_centro() -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var p := H.make_player(m, H.hold(true, false, 40))
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.x_sub = (3512 << 8) + 183
	p.y_sub = (2076 << 8) + 138
	p.gsp = 108
	p.xsp = 108
	p.ysp = 0
	p.grounded = true
	var err: Variant = true
	for f in range(1, 41):
		p.step()
		if _solid(m, p.pixel_x(), p.pixel_y()) or _solid(m, p.pixel_x() + 7, p.pixel_y()):
			err = "el centro o el costado quedó dentro del saliente en el tick %d (x=%d, y=%d)" % [f, p.pixel_x(), p.pixel_y()]
			break
	if err is bool and p.pixel_x() > 3514:
		err = "avanzó hasta x=%d bajo el saliente (esperado <= 3514)" % p.pixel_x()
	if err is bool and not p.grounded:
		err = "dejó de estar en el suelo"
	p.free()
	return err


## Ya dentro del saliente (x = 3519), con la izquierda mantenida debe salir: la
## guardia solo actúa si la cabeza se hunde más que antes de moverse.
func test_ya_dentro_puede_salir_hacia_atras() -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var p := H.make_player(m, H.hold(false, true, 60))
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.x_sub = (3519 << 8)
	p.y_sub = (2076 << 8)
	p.grounded = true
	for _i in 60:
		p.step()
	var dx := 3519 - p.pixel_x()
	p.free()
	if dx <= 40:
		return "solo se alejó %d px hacia la izquierda (esperado > 40)" % dx
	return true


## La guardia no estorba lo permitido en S2: un pasillo bajo de 32 px (Acto 1,
## y = 1734..1765 desde x = 6879) se recorre de pie rozando el techo con la cabeza.
func test_pasillo_bajo_se_recorre() -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var p := H.make_player(m, H.hold(true, false, 90))
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.set_pixel_position(6789, 1747)
	for _i in 90:
		p.step()
	var x := p.pixel_x()
	p.free()
	if x < 6950:
		return "se detuvo en x=%d en el pasillo bajo (esperado > 6950)" % x
	return true
