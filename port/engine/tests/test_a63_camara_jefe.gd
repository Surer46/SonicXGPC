extends RefCounted
## A63 / A270: la Y de la cámara de jefe del Acto 1 es la de Sonic de pie en el suelo de la
## arena, esté donde esté Sonic (suelo, plataforma o aire).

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


static func _step_with(lv: Level, inp: ReplayInput, jump_pressed := false,
		jump_held := false) -> void:
	inp.add(InputState.make(false, false, false, false, jump_pressed, jump_held), 1)
	lv.tick()


## Espera a que la vista llegue a su Y y B al máximo; devuelve [cam_y, error].
static func _settle(lv: Level) -> Array:
	for _i in 240:
		lv.tick()
		if lv.act_end.boss_z and lv.act_end.boss_b == C.BOSS_CAM_B_MAX:
			break
	if not lv.act_end.boss_z:
		return [0, "la vista no llegó a su Y (boss_b=%d)" % lv.act_end.boss_b]
	if lv.camera.min_y != lv.camera.cam_y or lv.camera.max_y != lv.camera.cam_y:
		return [0, "límites Y no clavados: min=%d max=%d cam_y=%d" % [
			lv.camera.min_y, lv.camera.max_y, lv.camera.cam_y]]
	return [lv.camera.cam_y, ""]


static func _reference_cam_y() -> Array:
	var lv := _load_act1()
	lv.add_player(ReplayInput.new(), ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var res := _settle(lv)
	lv.free()
	return res


## Fijada desde el suelo, subir a la plataforma no la mueve.
func test_suelo_referencia_y_subir_a_plataforma_no_mueve() -> Variant:
	var lv := _load_act1()
	var p := lv.add_player(ReplayInput.new(), ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var ref := _settle(lv)
	if ref[1] != "":
		var err: String = ref[1]
		lv.free()
		return err
	var ref_y: int = ref[0]
	p.set_pixel_position(PLATFORM_RIGHT_X, PLATFORM_SPAWN_Y)
	p.grounded = false
	p.on_object = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	var stood_on_platform := false
	var got_y := ref_y
	for _i in 60:
		lv.tick()
		if p.grounded and p.on_object:
			stood_on_platform = true
		if lv.camera.cam_y != ref_y:
			got_y = lv.camera.cam_y
			break
	lv.free()
	if not stood_on_platform:
		return "Sonic no se apoyó en la plataforma tras fijar la cámara"
	if got_y != ref_y:
		return "la cámara se movió al subir a la plataforma: ref=%d got=%d" % [ref_y, got_y]
	return true


## Sonic sobre la plataforma desde el principio: la Y es la misma que desde el suelo.
func test_sobre_plataforma_da_la_misma_y() -> Variant:
	var ref := _reference_cam_y()
	if ref[1] != "":
		return ref[1]
	var lv := _load_act1()
	var p := lv.add_player(ReplayInput.new(), PLATFORM_RIGHT_X, PLATFORM_SPAWN_Y)
	var got := _settle(lv)
	var on_platform := p.on_object
	lv.free()
	if not on_platform:
		return "Sonic no está sobre la plataforma"
	if got[1] != "":
		return got[1]
	return true if got[0] == ref[0] else "cam_y sobre plataforma: esperada %d, obtenida %d" % [
		ref[0], got[0]]


## Saltando mientras la vista va a su sitio: llega a la misma Y.
func test_en_el_aire_da_la_misma_y() -> Variant:
	var ref := _reference_cam_y()
	if ref[1] != "":
		return ref[1]
	var lv := _load_act1()
	var inp := ReplayInput.new()
	var p := lv.add_player(inp, ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var jumped := false
	for _i in 200:
		_step_with(lv, inp, p.grounded, true)
		jumped = jumped or not p.grounded
		if lv.act_end.boss_z and lv.act_end.boss_b == C.BOSS_CAM_B_MAX:
			break
	var z := lv.act_end.boss_z
	var y := lv.camera.cam_y
	lv.free()
	if not jumped or not z:
		return "saltó=%s llegó=%s" % [str(jumped), str(z)]
	return true if y == ref[0] else "cam_y saltando: esperada %d, obtenida %d" % [ref[0], y]


## reset_boss_camera reinicia el estado y repetir el bloqueo da la misma cam_y.
func test_reset_boss_camera_y_repetir_da_lo_mismo() -> Variant:
	var lv := _load_act1()
	lv.add_player(ReplayInput.new(), ARENA_FLOOR_X, ARENA_FLOOR_SPAWN_Y)
	var first := _settle(lv)
	if first[1] != "":
		var err: String = first[1]
		lv.free()
		return err
	lv.act_end.reset_boss_camera(lv.camera)
	if lv.eggman != null:
		lv.eggman.reset_spawn()
	var after_reset := [lv.act_end.boss_z, lv.act_end.boss_b,
		lv.camera.max_y > lv.camera.min_y]
	var second := _settle(lv)
	lv.free()
	if after_reset != [false, 0, true]:
		return "tras reset: %s" % str(after_reset)
	if second[1] != "":
		return second[1]
	return true if second[0] == first[0] else "tras reset: y=%d (esperada %d)" % [second[0], first[0]]
