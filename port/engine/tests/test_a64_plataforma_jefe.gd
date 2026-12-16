extends RefCounted
## Bloque A64: las plataformas de Eggman (bossplatform, calificador 15) son de una sola cara:
## se atraviesan desde abajo y solo se aterriza encima al caer (SolidObject.top_solid).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")

const BX := 400
## Cara superior en 700, pies de pie en 799: 99 px, como en el original (1231 y 1330).
const BY := 725
const STAND_Y := 780


static func _lv(bp: BossPlatform = null) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, null, 9)
	lv.set_objects([], [], [], [], [], [], [])
	if bp != null:
		lv.boss_platforms = [bp]
	return lv


static func _grounded(lv: Level, x: int, source: InputSource = null) -> Player:
	if source == null:
		source = ReplayInput.new()
	var p := lv.add_player(source, x, STAND_Y)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


static func _jump_source(ticks: int) -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(false, false, false, false, true, true), 1)
	r.add(InputState.make(false, false, false, false, false, true), ticks - 1)
	return r


## Salto vertical desde el suelo bajo el centro y junto a cada borde: atraviesa la plataforma
## al subir sin perder velocidad (misma trayectoria que sin plataforma hasta aterrizar) y
## aterriza encima justo en la cara superior.
func test_salto_atraviesa_y_aterriza_centro_y_bordes() -> Variant:
	for x: int in [BX, BX - (C.BOSS_PLATFORM_HALF_WIDTH - 1), BX + (C.BOSS_PLATFORM_HALF_WIDTH - 1)]:
		var bp := BossPlatform.create(391, "bossplatform", BX, BY)
		var lv := _lv(bp)
		var p := _grounded(lv, x, _jump_source(80))
		var ref := _lv()
		var pr := _grounded(ref, x, _jump_source(80))
		var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
		var tray: Array = []
		var ref_tray: Array = []
		var landed_tick := -1
		var min_feet := 99999
		for t in 80:
			lv.tick()
			ref.tick()
			var feet := p.pixel_y() + p.height_radius
			min_feet = mini(min_feet, feet)
			if landed_tick < 0:
				if bp.is_standing(p):
					landed_tick = t
				else:
					tray.append([p.pixel_y(), p.ysp])
					ref_tray.append([pr.pixel_y(), pr.ysp])
		var landed_ok: bool = bp.is_standing(p) and p.grounded and p.standing_on == bp
		var align_ok: bool = p.pixel_y() + p.height_radius == bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
		var crossed_above := min_feet < top
		lv.free()
		ref.free()
		if tray != ref_tray:
			return "x %d: la plataforma cambio la trayectoria al subir" % x
		if not crossed_above or landed_tick < 0:
			return "x %d: no atraveso/aterrizo (min pies %d, tope %d, tick %d)" % [x, min_feet, top, landed_tick]
		if not landed_ok or not align_ok:
			return "x %d: al aterrizar mal: encima %s, pies %d, tope %d" % [x, str(landed_ok),
				p.pixel_y() + p.height_radius, bp.y - C.BOSS_PLATFORM_HALF_HEIGHT]
	return true


## Knuckles (JUMP_FORCE_KNUCKLES = 1536, sube 85,3 px) no llega a la cara superior (99 px), pero
## sus pies quedan dentro de la tolerancia de 16 px y aterriza igual que en Sonic 3.
func test_knuckles_aterriza_con_su_salto() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var p := _grounded(lv, BX)
	p.grounded = false
	p.jumping = false
	p.rolling = true
	p.rolljumping = false
	p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	p.y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	p.ysp = -C.JUMP_FORCE_KNUCKLES
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var min_feet := 99999
	var landed_tick := -1
	for t in 80:
		lv.tick()
		if landed_tick < 0 and bp.is_standing(p):
			landed_tick = t
			continue
		if landed_tick < 0:
			min_feet = mini(min_feet, p.pixel_y() + p.height_radius)
	var landed_ok: bool = bp.is_standing(p) and p.grounded and p.standing_on == bp
	var align_ok: bool = p.pixel_y() + p.height_radius == bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var near := min_feet - top
	lv.free()
	if min_feet <= top or near > C.TOP_SOLID_TOLERANCE or landed_tick < 0:
		return "Knuckles: min pies %d (tope %d), tick %d" % [min_feet, top, landed_tick]
	if not landed_ok or not align_ok:
		return "Knuckles: no quedo encima (%s) o mal alineado" % str(landed_ok)
	return true


## Tolerancia: cayendo con los pies 16 px por debajo de la cara superior aterriza; con 17 no.
func test_tolerancia_16_aterriza_17_no() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var p := lv.add_player(ReplayInput.new(), BX, STAND_Y)
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	p.set_pixel_position(BX, top + C.TOP_SOLID_TOLERANCE - p.height_radius)
	p.grounded = false
	p.ysp = 0x100
	var r16 := SolidObject.top_solid(bp, p, C.BOSS_PLATFORM_HALF_WIDTH, C.BOSS_PLATFORM_HALF_HEIGHT,
		C.BOSS_PLATFORM_HALF_HEIGHT)
	var on16 := bp.is_standing(p) and p.standing_on == bp and p.grounded
	var feet16 := p.pixel_y() + p.height_radius
	bp.set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.grounded = false
	p.set_pixel_position(BX, top + C.TOP_SOLID_TOLERANCE + 1 - p.height_radius)
	p.ysp = 0x100
	var y17_before := p.pixel_y()
	var r17 := SolidObject.top_solid(bp, p, C.BOSS_PLATFORM_HALF_WIDTH, C.BOSS_PLATFORM_HALF_HEIGHT,
		C.BOSS_PLATFORM_HALF_HEIGHT)
	var off17 := not bp.is_standing(p) and not p.grounded and p.pixel_y() == y17_before
	lv.free()
	if r16 != SolidObject.TOP or not on16 or feet16 != top:
		return "16 px: d4 %d, encima %s, pies %d (tope %d)" % [r16, str(on16), feet16, top]
	if r17 != SolidObject.NONE or not off17:
		return "17 px: d4 %d, fuera %s" % [r17, str(off17)]
	return true


## Subiendo (ysp < 0) nunca aterriza, ni con los pies justo en la cara superior.
func test_subiendo_nunca_aterriza() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var p := lv.add_player(ReplayInput.new(), BX, STAND_Y)
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var bad := []
	for dy: int in [0, 8, C.TOP_SOLID_TOLERANCE]:
		p.set_pixel_position(BX, top + dy - p.height_radius)
		p.grounded = false
		p.ysp = -0x100
		var r := SolidObject.top_solid(bp, p, C.BOSS_PLATFORM_HALF_WIDTH, C.BOSS_PLATFORM_HALF_HEIGHT,
			C.BOSS_PLATFORM_HALF_HEIGHT)
		if r != SolidObject.NONE or bp.is_standing(p) or p.grounded or p.ysp != -0x100:
			bad.append([dy, r, bp.is_standing(p)])
	lv.free()
	if not bad.is_empty():
		return "subiendo aterrizo: %s" % str(bad)
	return true


## Caminar contra su costado no frena: misma x y xsp que sin plataforma; sin empuje.
func test_caminar_contra_costado_no_frena() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, 790)
	var lv := _lv(bp)
	# bp.y 790: la caja (top 765, fondo 815) tapa el cuerpo del jugador en el suelo.
	var p := _grounded(lv, 350, ReplayInput.new().add(InputState.make(false, true), 100))
	var ref := _lv()
	var pr := _grounded(ref, 350, ReplayInput.new().add(InputState.make(false, true), 100))
	var diff := []
	var pushed := false
	for t in 100:
		lv.tick()
		ref.tick()
		if p.pixel_x() != pr.pixel_x() or p.xsp != pr.xsp:
			diff.append([t, p.pixel_x(), pr.pixel_x(), p.xsp, pr.xsp])
		if p.pushing or bp.is_pushing(p):
			pushed = true
	var passed: bool = p.pixel_x() > BX + C.BOSS_PLATFORM_HALF_WIDTH
	var stood := bp.is_standing(p)
	var px := p.pixel_x()
	lv.free()
	ref.free()
	if not diff.is_empty():
		return "el costado freno: %s" % str(diff[0])
	if pushed or stood or not passed:
		return "costado: empuje %s, encima %s, paso %s (x %d)" % [str(pushed), str(stood), str(passed), px]
	return true


## De pie encima se hunde y sube como antes; al caminar fuera del borde la suelta y cae.
func test_encima_se_hunde_sube_y_sale_del_borde() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var p := lv.add_player(ReplayInput.new(), BX, top - C.SONIC_HEIGHT_RADIUS - 20)
	p.grounded = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	for t in 80:
		lv.tick()
	var sunk := [bp.is_standing(p), p.grounded, bp.steps, bp.y,
		p.pixel_y() + p.height_radius == bp.y - C.BOSS_PLATFORM_HALF_HEIGHT]
	# Camina a la derecha hasta salir del borde (bx + 30) y cae al suelo.
	p.input_source = ReplayInput.new().add(InputState.make(false, true), 150)
	var release_x := -1
	var standing_at_release := true
	for t in 150:
		lv.tick()
		if release_x < 0 and not bp.is_standing(p):
			release_x = p.pixel_x()
			standing_at_release = p.on_object or p.grounded
	var released := [release_x, p.on_object, p.standing_on == bp, p.grounded, p.pixel_y(),
		bp.steps, bp.y]
	lv.free()
	if sunk != [true, true, 15, BY + 3, true]:
		return "encima: %s" % str(sunk)
	if release_x < BX + C.BOSS_PLATFORM_HALF_WIDTH or standing_at_release:
		return "al salir del borde: %s" % str(released)
	if released[1] != false or released[2] != false or released[3] != true or released[4] != STAND_Y:
		return "tras caer: %s" % str(released)
	if released[5] != 0 or released[6] != BY:
		return "la plataforma no volvio a subir: %s" % str(released)
	return true


## Muerto cayendo sobre la plataforma la atraviesa y nunca queda encima (con la
## guarda de _is_helpless el aterrizaje de top_solid no se aplica).
func test_muerto_sobre_plataforma_la_atraviesa() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var p := lv.add_player(ReplayInput.new(), BX, STAND_Y)
	PlayerHealth.kill(p)
	p.set_pixel_position(BX, top - p.height_radius - 10)
	p.ysp = 0x100
	var landed := []
	for t in 40:
		lv.tick()
		if bp.is_standing(p) or p.on_object or p.standing_on != null:
			landed.append([t, p.pixel_y(), p.ysp])
			break
	var feet := p.pixel_y() + p.height_radius
	lv.free()
	if not landed.is_empty():
		return "muerto aterrizo: %s" % str(landed[0])
	if feet <= top + C.TOP_SOLID_TOLERANCE:
		return "muerto no atraveso: pies %d, tope %d" % [feet, top]
	return true


## Muerto de pie encima: se suelta en el siguiente tick y deja de estar encima.
func test_muerto_de_pie_encima_se_suelta() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var p := lv.add_player(ReplayInput.new(), BX, top - C.SONIC_HEIGHT_RADIUS - 20)
	p.grounded = false
	for t in 40:
		lv.tick()
	var landed: bool = bp.is_standing(p) and p.grounded
	PlayerHealth.kill(p)
	lv.tick()
	var after := [bp.is_standing(p), p.on_object, p.standing_on == bp, p.grounded]
	lv.free()
	if not landed:
		return "no llego a estar encima"
	if after != [false, false, false, false]:
		return "muerto de pie no se solto: %s" % str(after)
	return true


## Ahogandose: tampoco aterriza en la plataforma aunque caiga dentro de la tolerancia.
func test_ahogandose_no_aterriza() -> Variant:
	var bp := BossPlatform.create(391, "bossplatform", BX, BY)
	var lv := _lv(bp)
	var top := bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	var p := lv.add_player(ReplayInput.new(), BX, STAND_Y)
	p.set_pixel_position(BX, top + 8 - p.height_radius)
	p.grounded = false
	p.ysp = 0x100
	p.drowning = true
	var r := SolidObject.top_solid(bp, p, C.BOSS_PLATFORM_HALF_WIDTH, C.BOSS_PLATFORM_HALF_HEIGHT,
		C.BOSS_PLATFORM_HALF_HEIGHT)
	var after := [r, bp.is_standing(p), p.grounded, p.on_object]
	lv.free()
	if after != [SolidObject.NONE, false, false, false]:
		return "ahogandose: %s" % str(after)
	return true
