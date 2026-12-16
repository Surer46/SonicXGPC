extends RefCounted
## A63: la cámara de jefe del Acto 1 no se congela con Sonic sobre una plataforma
## ni mientras la cámara todavía se mueve en vertical.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"

## Plataformas del jefe en Acto 1 (x 11218 y 11480; suelo en y ~1330).
const ARENA_FLOOR_X := 11360
const ARENA_FLOOR_SPAWN_Y := 1300
const PLATFORM_RIGHT_X := 11479
const PLATFORM_SPAWN_Y := 1200


static func _load_act1() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(FF1, WATER, 9, Vector2i.ZERO, LAYOUT)
	return lv


static func _step_with(lv: Level, inp: ReplayInput, left := false,
		jump_pressed := false, jump_held := false) -> void:
	inp.add(InputState.make(left, false, false, false, jump_pressed, jump_held), 1)
	lv.tick()


## Congela la cámara desde el suelo de la arena y devuelve [cam_y, error].
static func _lock_from_floor(lv: Level, p: Player) -> Array:
	for _i in 240:
		lv.tick()
		if lv.act_end.boss_z:
			break
	if not lv.act_end.boss_z:
		return [0, "no se congeló desde el suelo (boss_b=%d, grounded=%s, on_object=%s)" % [
			lv.act_end.boss_b, str(p.grounded), str(p.on_object)]]
	if lv.camera.min_y != lv.camera.cam_y or lv.camera.max_y != lv.camera.cam_y:
		return [0, "límites Y no clavados: min=%d max=%d cam_y=%d" % [
			lv.camera.min_y, lv.camera.max_y, lv.camera.cam_y]]
	return [lv.camera.cam_y, ""]


static func _reference_cam_y() -> Array:
	var lv := _load_act1()
	var p := lv.add_player(ReplayInput.new(), ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var res := _lock_from_floor(lv, p)
	lv.free()
	return res


## Fijarse desde el suelo da la altura de referencia; ya fijada, subir a la plataforma no la mueve.
func test_suelo_referencia_y_subir_a_plataforma_no_mueve() -> Variant:
	var lv := _load_act1()
	var p := lv.add_player(ReplayInput.new(), ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var ref := _lock_from_floor(lv, p)
	if ref[1] != "":
		var err: String = ref[1]
		lv.free()
		return err
	var ref_y: int = ref[0]
	# Subir a la plataforma de la derecha: la cámara ya está fijada y no debe moverse.
	p.set_pixel_position(PLATFORM_RIGHT_X, PLATFORM_SPAWN_Y)
	p.grounded = false
	p.on_object = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	var stood_on_platform := false
	var moved := false
	var got_y := ref_y
	for _i in 60:
		lv.tick()
		if p.grounded and p.on_object:
			stood_on_platform = true
		if lv.camera.cam_y != ref_y:
			moved = true
			got_y = lv.camera.cam_y
			break
	var locked := lv.act_end.boss_z
	lv.free()
	if not stood_on_platform:
		return "Sonic no se apoyó en la plataforma tras fijar la cámara"
	if moved or not locked:
		return "la cámara se movió al subir a la plataforma: ref=%d got=%d boss_z=%s" % [
			ref_y, got_y, str(locked)]
	return true


## Sonic sobre la plataforma desde antes de boss_b = 100 y 120 ticks más: no se congela
## (aunque #1961 sí pide el combate). Al bajar al suelo se congela en la misma cam_y de referencia.
func test_sobre_plataforma_no_congela_hasta_bajar_al_suelo() -> Variant:
	var ref := _reference_cam_y()
	if ref[1] != "":
		return ref[1]
	var ref_y: int = ref[0]
	var lv := _load_act1()
	var fights := []
	lv.act_end.boss_fight_requested.connect(func() -> void: fights.append(1))
	var inp := ReplayInput.new()
	var p := lv.add_player(inp, PLATFORM_RIGHT_X, PLATFORM_SPAWN_Y)
	# Dejar que aterrice en la plataforma antes de que boss_b llegue a 100.
	var landed_on_platform := false
	for _i in 60:
		_step_with(lv, inp)
		if p.grounded and p.on_object:
			landed_on_platform = true
			break
	var b_at_land := lv.act_end.boss_b
	if not landed_on_platform or b_at_land >= C.BOSS_CAM_B_MAX:
		var err := "no aterrizó en la plataforma antes de boss_b=100 (landed=%s, boss_b=%d)" % [
			str(landed_on_platform), b_at_land]
		lv.free()
		return err
	# Avanzar hasta boss_b == 100 sobre la plataforma.
	for _i in 120:
		_step_with(lv, inp)
		if lv.act_end.boss_b == C.BOSS_CAM_B_MAX:
			break
	if lv.act_end.boss_b != C.BOSS_CAM_B_MAX:
		var err := "boss_b no llegó a 100 sobre la plataforma (%d)" % lv.act_end.boss_b
		lv.free()
		return err
	# 120 ticks más sobre la plataforma: no debe congelarse en ninguno.
	var locked_on_platform := false
	var left_platform := false
	for _i in 120:
		if lv.act_end.boss_z:
			locked_on_platform = true
			break
		if not p.on_object:
			left_platform = true
			break
		_step_with(lv, inp)
	var locked_after_120 := lv.act_end.boss_z
	if locked_on_platform or locked_after_120 or left_platform:
		var err := "sobre plataforma 120 ticks: locked=%s after=%s left=%s cam_y=%d" % [
			str(locked_on_platform), str(locked_after_120), str(left_platform), lv.camera.cam_y]
		lv.free()
		return err
	if fights.size() != 1:
		var err := "#1961 debió iniciar el combate sobre la plataforma (fights=%d)" % fights.size()
		lv.free()
		return err
	# Bajar al suelo caminando hacia la izquierda y esperar a que la cámara se congele.
	for _i in 60:
		_step_with(lv, inp, true)
		if not p.on_object and not p.grounded:
			break
	for _i in 180:
		_step_with(lv, inp)
		if lv.act_end.boss_z:
			break
	var final_z := lv.act_end.boss_z
	var final_y := lv.camera.cam_y
	var final_on_obj := p.on_object
	lv.free()
	if not final_z:
		return "no se congeló al bajar al suelo (on_object=%s, cam_y=%d)" % [
			str(final_on_obj), final_y]
	if final_y != ref_y:
		return "cam_y distinta al bajar de la plataforma: esperada %d, obtenida %d" % [ref_y, final_y]
	return true


## En el aire al llegar boss_b a 100: no se congela hasta aterrizar y queda en la misma cam_y.
func test_en_el_aire_al_llegar_a_100_espera_aterrizaje() -> Variant:
	var ref := _reference_cam_y()
	if ref[1] != "":
		return ref[1]
	var ref_y: int = ref[0]
	var lv := _load_act1()
	var inp := ReplayInput.new()
	var p := lv.add_player(inp, ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	# Esperar hasta boss_b == 85 en el suelo, luego saltar para cruzar boss_b == 100 en el aire.
	for _i in 120:
		_step_with(lv, inp)
		if lv.act_end.boss_b >= 85 and p.grounded:
			break
	var air_at_100 := false
	var locked_in_air := false
	for i in 30:
		_step_with(lv, inp, false, i == 0, true)
		if lv.act_end.boss_b == C.BOSS_CAM_B_MAX:
			if not p.grounded:
				air_at_100 = true
			if lv.act_end.boss_z:
				locked_in_air = true
			break
	if not air_at_100 or locked_in_air:
		var err := "al llegar a 100 en el aire: air=%s locked=%s" % [
			str(air_at_100), str(locked_in_air)]
		lv.free()
		return err
	# Seguir ticks hasta aterrizar y congelarse.
	for _i in 180:
		_step_with(lv, inp)
		if lv.act_end.boss_z:
			break
	var final_z := lv.act_end.boss_z
	var final_y := lv.camera.cam_y
	lv.free()
	if not final_z:
		return "no se congeló tras aterrizar (cam_y=%d)" % final_y
	if final_y != ref_y:
		return "cam_y distinta tras aterrizar: esperada %d, obtenida %d" % [ref_y, final_y]
	return true


## reset_boss_camera reinicia el estado y repetir el bloqueo da la misma cam_y.
func test_reset_boss_camera_y_repetir_da_lo_mismo() -> Variant:
	var lv := _load_act1()
	var inp := ReplayInput.new()
	var p := lv.add_player(inp, ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var first := _lock_from_floor(lv, p)
	if first[1] != "":
		var err: String = first[1]
		lv.free()
		return err
	var y1: int = first[0]
	lv.act_end.reset_boss_camera(lv.camera)
	if lv.eggman != null:
		lv.eggman.reset_spawn()
	var after_reset := [lv.act_end.boss_z, lv.act_end.boss_b]
	# Repetir empezando sobre la plataforma y bajando al suelo.
	p.set_pixel_position(PLATFORM_RIGHT_X, PLATFORM_SPAWN_Y)
	p.grounded = false
	p.on_object = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	inp.frames.clear()
	inp.cursor = 0
	for _i in 150:
		_step_with(lv, inp)
	var locked_on_plat := lv.act_end.boss_z
	for _i in 60:
		_step_with(lv, inp, true)
		if not p.on_object and not p.grounded:
			break
	for _i in 180:
		_step_with(lv, inp)
		if lv.act_end.boss_z:
			break
	var y2 := lv.camera.cam_y
	var z2 := lv.act_end.boss_z
	lv.free()
	if after_reset != [false, 0]:
		return "tras reset: %s" % str(after_reset)
	if locked_on_plat:
		return "tras reset se congeló sobre la plataforma"
	if not z2 or y2 != y1:
		return "tras reset y bajar: z=%s y=%d (esperada %d)" % [str(z2), y2, y1]
	return true
