class_name SolidObject
extends RefCounted
## Rutinas de objeto sólido de Sonic 2 (s2disasm, s2.asm), portadas tal cual
## para UN jugador (las variantes _SingleCharacter; el objeto llama una vez por
## jugador en el orden de level.players). Bloque A6.
##
## - solid_always: SolidObject_Always_SingleCharacter (L35138) +
##   SolidObject_cont (L35412).
## - sloped_solid: SlopedSolid_SingleCharacter (L35192) + SlopedSolid_cont
##   (L35331).
## - top_solid: PlatformObject de Sonic 2 (solo cara superior).
## - Comunes: SolidObject_ChkBounds, _LeftRight, _SideAir, _TestClearPush,
##   Solid_NotPushing, _TopBottom, _InsideBottom, _Squash, _Landed,
##   RideObject_SetRide (L36054), MvSonicOnPtfm (L35709) y MvSonicOnSlope
##   (L35736). Rama sin fixBugs.
##
## Devuelven el d4 de S2: NONE (0), SIDE (1), TOP (-1, aterrizó), BOTTOM (-2).
## Las posiciones del objeto y del jugador se comparan en píxeles enteros (la
## palabra alta de x_pos / y_pos); los empujones (sub.w d0,x_pos(a1), etc.)
## mueven la palabra de píxeles y CONSERVAN el subpíxel.
##
## Diferencias con S2 (anotadas en la entrega A6):
## - Aplastado entre objeto y suelo (SolidObject_Squash): KillCharacter desde
##   A7 (PlayerHealth.kill).
## - Hueco más estrecho que el jugador entre el objeto y una pared (A365): quien
##   cae en él aterriza sobre el objeto. S2 lo empujaría dentro de la pared, de
##   donde no se puede salir ni saltando.
## - Debug_placement_mode no existe.
## - Las animaciones del jugador (Walk al dejar de empujar) no existen.

const C = preload("res://engine/physics_constants.gd")

const NONE := 0
const SIDE := 1
const TOP := -1
const BOTTOM := -2


## SolidObject_Always_SingleCharacter. d1 = medio ancho, d2 = medio alto
## (al saltar), d3 = medio alto (al caminar, para MvSonicOnPtfm).
static func solid_always(obj: LevelObject, p: Player, d1: int, d2: int, d3: int) -> int:
	if obj.is_standing(p):
		if _left_platform(obj, p, d1):
			_leave(obj, p)
			return NONE
		mv_on_ptfm(obj, p, d3)
		return NONE
	# SolidObject_cont.
	var d0 := p.pixel_x() - obj.x + d1
	if d0 < 0 or d0 > d1 * 2:
		return _test_clear_push(obj, p)
	var h := d2 + p.height_radius
	var dy := p.pixel_y() - obj.y + C.SOLID_Y_MARGIN + h
	if dy < 0:
		return _test_clear_push(obj, p)
	dy &= C.SOLID_Y_WRAP_MASK
	var d4 := h * 2
	if dy >= d4:
		return _test_clear_push(obj, p)
	return _chk_bounds(obj, p, d0, d1, h, dy, d4)


## PlatformObject de Sonic 2: plataforma de una sola cara (calificador 15).
## Solo aterriza si el jugador cae (ysp >= 0) y sus pies estan entre la cara
## superior y TOP_SOLID_TOLERANCE px por debajo. Sin choque lateral ni de
## cabeza, sin empujar ni aplastar. De pie encima reutiliza el arrastre de
## solid_always.
static func top_solid(obj: LevelObject, p: Player, d1: int, d2: int, d3: int) -> int:
	# Muerto o ahogandose no aterriza (solid_always ya lo trata en _chk_bounds) y,
	# si muere de pie encima, se suelta.
	if is_helpless(p):
		if obj.is_standing(p):
			release(obj, p)
		return NONE
	if obj.is_standing(p):
		if _left_platform(obj, p, d1):
			_leave(obj, p)
			return NONE
		mv_on_ptfm(obj, p, d3)
		return NONE
	if p.ysp < 0:
		return NONE
	var d0 := p.pixel_x() - obj.x + d1
	if d0 < 0 or d0 >= d1 * 2:
		return NONE
	var top := obj.y - d2
	var dy := p.pixel_y() + p.height_radius - top
	# A607: quien viene andando del terreno pasa aunque los pies queden un poco
	# por encima.
	var reach := -C.SOLID_Y_MARGIN if p.continues_step() else 0
	if dy < reach or dy > C.TOP_SOLID_TOLERANCE:
		return NONE
	p.set_pixel_y_keep_sub(top - p.height_radius)
	ride(obj, p)
	return TOP


## SlopedSolid_SingleCharacter. slope = alturas por cada 2 px (bytes con
## signo), flip = render_flags.x_flip del objeto.
static func sloped_solid(obj: LevelObject, p: Player, d1: int, d2: int, slope: Array, flip: bool) -> int:
	if obj.is_standing(p):
		if _left_platform(obj, p, d1):
			_leave(obj, p)
			return NONE
		_mv_on_slope(obj, p, d1, slope, flip)
		return NONE
	# SlopedSolid_cont.
	var d0 := p.pixel_x() - obj.x + d1
	if d0 < 0 or d0 > d1 * 2:
		return _test_clear_push(obj, p)
	var d5 := d0
	if flip:
		# "not.w d5 / add.w d3,d5" (d3 = 2*d1). Con d0 == 2*d1 da -1 y S2 lee
		# fuera de la tabla (lsr.w de $FFFF): aquí se usa la columna 0, que es
		# la que corresponde al borde (riesgo anotado en la entrega A6).
		d5 = maxi(d1 * 2 - d0 - 1, 0)
	d5 >>= 1
	var rel := _sext8((int(slope[d5]) - int(slope[0])) & 0xFF)
	var top := obj.y - rel
	var h := d2 + p.height_radius
	var dy := p.pixel_y() - top + C.SOLID_Y_MARGIN + h
	if dy < 0:
		return _test_clear_push(obj, p)
	var d4 := h * 2
	if dy >= d4:
		return _test_clear_push(obj, p)
	return _chk_bounds(obj, p, d0, d1, h, dy, d4)


## Rama de standing de *_SingleCharacter: el jugador deja el objeto si está
## en el aire o si su x salió de [xo - d1, xo + d1) ("bmi" / "blo").
static func _left_platform(obj: LevelObject, p: Player, d1: int) -> bool:
	if not p.grounded:
		return true
	var d0 := p.pixel_x() - obj.x + d1
	return d0 < 0 or d0 >= d1 * 2


## Salida de quien estaba de pie (_left_platform). A607 (se aparta de S2): si
## salió andando por un lado, Player.step_off_side decide si sigue en el suelo.
static func _leave(obj: LevelObject, p: Player) -> void:
	# El bit de standing puede quedar puesto sin que esté encima (teletransporte).
	var walked := p.grounded and p.standing_on == obj
	release(obj, p)
	if walked:
		p.step_off_side()


## loc_197B2: bclr on_object, bset in_air, bclr del bit de standing.
static func release(obj: LevelObject, p: Player) -> void:
	p.on_object = false
	if p.standing_on == obj:
		p.standing_on = null
	p.grounded = false
	obj.set_standing(p, false)


## MvSonicOnPtfm: y = yo - d3 - y_radius. No corre con obj_control < 0
## (ahogándose) ni muerto. El ajuste de x (x_pos(a0) - d4) vale 0: los
## objetos de A6 no se mueven.
static func mv_on_ptfm(obj: LevelObject, p: Player, d3: int) -> void:
	if is_helpless(p):
		return
	p.set_pixel_y_keep_sub(obj.y - d3 - p.height_radius)


## Jugador sin control por muerte o ahogo: ni aterriza en plataformas de una
## sola cara ni lo arrastra la que tenga debajo.
static func is_helpless(p: Player) -> bool:
	return p.drowning or p.dead


## MvSonicOnSlope: solo con on_object; d0 = (xj - xo + d1) >> 1, volteado
## "not.w d0 / add.w d1,d0"; y = yo - slope[d0] - y_radius.
static func _mv_on_slope(obj: LevelObject, p: Player, d1: int, slope: Array, flip: bool) -> void:
	if not p.on_object:
		return
	var d0 := ((p.pixel_x() - obj.x + d1) & 0xFFFF) >> 1
	if flip:
		d0 = d1 - 1 - d0
	p.set_pixel_y_keep_sub(obj.y - _sext8(int(slope[d0])) - p.height_radius)


## SolidObject_ChkBounds: decide entre lados (LeftRight) y arriba/abajo
## (TopBottom) por cuál borde está más cerca. h = d2 + y_radius,
## d4 = 2 * h.
static func _chk_bounds(obj: LevelObject, p: Player, d0: int, d1: int, h: int, dy: int, d4: int) -> int:
	if p.drowning:
		return _test_clear_push(obj, p)
	if p.dead:
		return NONE
	var dist_x := d0
	if d0 > d1:
		d0 -= d1 * 2
		dist_x = -d0
	var dist_y := dy
	if dy > h:
		dy = dy - C.SOLID_Y_MARGIN - d4
		dist_y = -dy
	if dist_x > dist_y:
		return _top_bottom(obj, p, d0, dist_y, dy)
	if dy >= 0 and _falls_in_narrow_gap(p, d0):
		return _land(obj, p, dy)
	return _left_right(obj, p, d0, dist_y)


## El jugador cae y, al apartarlo d0 px del objeto, quedaría dentro de una pared
## (A365).
static func _falls_in_narrow_gap(p: Player, d0: int) -> bool:
	if p.grounded or p.ysp < 0 or d0 == 0 or p.collision_map == null:
		return false
	return PlayerTerrain.wall_room(p, -signi(d0)) < absi(d0)


## SolidObject_LeftRight.
static func _left_right(obj: LevelObject, p: Player, d0: int, dist_y: int) -> int:
	if dist_y <= C.SOLID_SIDE_AIR_LIMIT:
		return _side_air(obj, p)
	var stop := false
	if d0 < 0:
		stop = p.xsp < 0      # InsideRight: "bpl.s SolidObject_AtEdge"
	elif d0 > 0:
		stop = p.xsp >= 0     # "bmi.s SolidObject_AtEdge"
	if stop:
		p.gsp = 0
		p.xsp = 0
	# SolidObject_AtEdge.
	p.x_sub -= d0 << C.SUBPIXEL_SHIFT
	if not p.grounded:
		return _side_air(obj, p)
	obj.set_pushing(p, true)
	p.pushing = true
	return SIDE


## SolidObject_SideAir: Solid_NotPushing y colisión de lado.
static func _side_air(obj: LevelObject, p: Player) -> int:
	_not_pushing(obj, p)
	return SIDE


## SolidObject_TestClearPush: si el objeto tenía el bit de empuje de este
## jugador, lo borra (y el pushing del jugador). Sin colisión.
static func _test_clear_push(obj: LevelObject, p: Player) -> int:
	if obj.is_pushing(p):
		_not_pushing(obj, p)
	return NONE


static func _not_pushing(obj: LevelObject, p: Player) -> void:
	obj.set_pushing(p, false)
	p.pushing = false


## SolidObject_TopBottom / _InsideBottom / _Squash / _Landed.
static func _top_bottom(obj: LevelObject, p: Player, d0: int, dist_y: int, dy: int) -> int:
	if dy < 0:
		if p.ysp == 0:
			# SolidObject_Squash.
			if not p.grounded:
				return BOTTOM
			if absi(d0) < C.SOLID_SQUASH_LIMIT:
				return _left_right(obj, p, d0, dist_y)
			PlayerHealth.kill(p)
			return BOTTOM
		if p.ysp > 0:
			return BOTTOM
		p.y_sub -= dy << C.SUBPIXEL_SHIFT
		p.ysp = 0
		return BOTTOM
	if dy >= C.SOLID_LAND_LIMIT:
		return _test_clear_push(obj, p)
	# SolidObject_Landed.
	var rel := obj.width_pixels + p.pixel_x() - obj.x
	if (rel < 0 or rel >= obj.width_pixels * 2) and not _falls_in_narrow_gap(p, d0):
		return NONE
	if p.ysp < 0:
		return NONE
	return _land(obj, p, dy)


## Deja al jugador de pie sobre obj. dy lleva sumado SOLID_Y_MARGIN.
static func _land(obj: LevelObject, p: Player, dy: int) -> int:
	p.y_sub -= (dy - C.SOLID_Y_MARGIN + 1) << C.SUBPIXEL_SHIFT
	ride(obj, p)
	return TOP


## RideObject_SetRide: el jugador queda de pie sobre obj.
static func ride(obj: LevelObject, p: Player) -> void:
	if p.on_object and p.standing_on != null:
		(p.standing_on as LevelObject).set_standing(p, false)
	p.standing_on = obj
	p.ground_angle = 0
	p.ysp = 0
	p.gsp = p.xsp
	# A607: de un sólido a otro a la misma altura no ha caído.
	if not p.grounded and not p.continues_step():
		p.reset_on_floor()
	p.on_object = true
	p.grounded = true
	obj.set_standing(p, true)


static func _sext8(b: int) -> int:
	b &= 0xFF
	return b - 0x100 if b >= 0x80 else b
