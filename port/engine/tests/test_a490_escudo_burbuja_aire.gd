extends RefCounted
## Bloque A490: escudo de burbuja repone el aire bajo el agua.

const H := preload("res://engine/tests/helpers.gd")


static func _player(shield: int) -> Array:
	var wl := WaterLevel.create(0)
	var p := H.make_water_player(H.flat_floor_map(), ReplayInput.new().add(InputState.new(), 4000), wl)
	p.shield = shield
	var rec := {"warn": 0, "num": 0, "drown": 0}
	p.air_warning.connect(func() -> void: rec["warn"] += 1)
	p.air_countdown.connect(func(_n: int) -> void: rec["num"] += 1)
	p.drowned.connect(func() -> void: rec["drown"] += 1)
	return [wl, p, rec]


func test_burbuja_sostiene_aire() -> Variant:
	var setup := _player(PlayerHealth.SHIELD_AQUA)
	var wl: WaterLevel = setup[0]
	var p: Player = setup[1]
	var rec: Dictionary = setup[2]
	for _i in 3600:
		H.step_level(wl, [p])
	var got := [p.underwater, p.air_left, rec, p.dead, p.drowning]
	p.free()
	if got != [true, PhysicsConstants.AIR_START, {"warn": 0, "num": 0, "drown": 0}, false, false]:
		return "burbuja 3600 ticks: %s" % str(got)
	return true


func test_sin_escudo_ahoga_en_mismo_tick() -> Variant:
	var setup := _player(PlayerHealth.SHIELD_NONE)
	var wl: WaterLevel = setup[0]
	var p: Player = setup[1]
	var rec: Dictionary = setup[2]
	var drowned_at := -1
	for i in 2000:
		H.step_level(wl, [p])
		if rec["drown"] > 0:
			drowned_at = i + 1
			break
	var got := [drowned_at, p.air_left]
	p.free()
	if got != [1801, PhysicsConstants.AIR_START]:
		return "sin escudo: %s, esperado [1801, %d]" % [str(got), PhysicsConstants.AIR_START]
	return true


func test_gana_burbuja_con_aire_bajo() -> Variant:
	var setup := _player(PlayerHealth.SHIELD_NONE)
	var wl: WaterLevel = setup[0]
	var p: Player = setup[1]
	H.step_level(wl, [p])
	p.air_left = 5
	p.shield = PlayerHealth.SHIELD_AQUA
	H.step_level(wl, [p])
	var got := p.air_left
	p.free()
	if got != PhysicsConstants.AIR_START:
		return "aire tras ganar burbuja: %d" % got
	return true


func test_pierde_burbuja_cuenta_desde_inicio() -> Variant:
	var setup := _player(PlayerHealth.SHIELD_AQUA)
	var wl: WaterLevel = setup[0]
	var p: Player = setup[1]
	H.step_level(wl, [p])
	p.shield = PlayerHealth.SHIELD_NONE
	H.step_level(wl, [p])
	var got := [p.air_left, p._air_timer]
	p.free()
	if got != [PhysicsConstants.AIR_START, PhysicsConstants.AIR_SECOND_RELOAD - 1]:
		return "primer tick sin burbuja: %s" % str(got)
	return true


func test_escudo_normal_no_detiene_aire() -> Variant:
	var setup := _player(PlayerHealth.SHIELD_NORMAL)
	var wl: WaterLevel = setup[0]
	var p: Player = setup[1]
	for _i in 61:
		H.step_level(wl, [p])
	var got := p.air_left
	p.free()
	if got != PhysicsConstants.AIR_START - 2:
		return "escudo normal: %d, esperado %d" % [got, PhysicsConstants.AIR_START - 2]
	return true
