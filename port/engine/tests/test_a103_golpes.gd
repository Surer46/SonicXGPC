extends RefCounted

## Pruebas de A103: The Doomsday — los golpes solo empujan.
## Decisión de Zuy (2026-12-20): en The Doomsday los asteroides (mediano y
## grande) empujan a Sonic sin quitar anillos y SIN la animación de golpe: Sonic
## sigue con la de volar. Todo lo del robot se mantiene como estaba: el choque
## con su cuerpo, los cohetes y el láser siguen poniendo la animación de golpe,
## el láser sigue quitando FLIGHT_LASER_RING_LOSS anillos y los cohetes siguen
## sin quitarlos. No se borran lose_rings, rings_lost, FLIGHT_LASER_RING_LOSS,
## FLIGHT_HURT_RING_LOSS_TICKS ni hurt_timer.

const VIEW := Vector2i(427, 240)
const ASSETS := "res://assets/doomsday/escena.json"
const SONIC_OBJECT := 768
const DEATH_OBJECT := 727
const RINGS := 50


class IdleInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


static func _make_level(seed: int, with_boss: bool = true) -> Array:
	var lv := FlightLevel.new()
	lv.auto_step = false
	var hz := FlightHazards.new()
	lv.set_hazards(hz)
	var b := FlightBoss.new()
	b.hazards = hz
	lv.set_boss(b)
	lv.setup(VIEW, seed)
	lv.set_spawning_enabled(false)
	if not with_boss:
		lv.set_boss_enabled(false)
	var p := lv.add_player(IdleInput.new())
	return [lv, p]


static func _entry_to_active(lv: FlightLevel, p: FlightPlayer) -> void:
	var guard := 0
	while p.state == FlightPlayer.State.ENTERING and guard < 480:
		lv.tick()
		guard += 1


static func _view(assets, p: FlightPlayer) -> FlightPlayerView:
	var pv := FlightPlayerView.new()
	if not pv.setup(assets, p, SONIC_OBJECT, DEATH_OBJECT):
		pv.free()
		return null
	return pv


## Asteroide grande y mediano: empuje a la izquierda, anillos intactos,
## vista en ANIM_FLY y sin hurt_timer.
func test_asteroides_empujan_sin_anillos_ni_golpe() -> Variant:
	var assets := FlightSceneAssets.load_from_json(ASSETS)
	for size in [FlightHazards.AsteroidSize.MEDIUM, FlightHazards.AsteroidSize.LARGE]:
		var data := _make_level(103, false)
		var lv := data[0] as FlightLevel
		var p := data[1] as FlightPlayer
		var pv := _view(assets, p)
		if pv == null:
			lv.free()
			return "no se pudo crear FlightPlayerView"
		_entry_to_active(lv, p)

		p.rings = RINGS
		p.x_sub = 350 * 256
		p.xsp_sub = 0
		p.y_sub = 120 * 256
		lv.hazards.spawn_asteroid_at(size, 356.0, p.collision_y_px())
		lv.tick()
		pv.tick()

		var rings_ok := p.rings == RINGS
		var push_left := p.external_push_x_sub == -4 * 256
		var anim_fly := pv.current_anim == FlightPlayerView.ANIM_FLY
		var no_hurt := p.hurt_timer == 0
		var err := ""
		if not (rings_ok and push_left and anim_fly and no_hurt):
			err = "asteroide %d: rings=%d push_x_sub=%d anim=%d hurt_timer=%d" % [
				size, p.rings, p.external_push_x_sub, pv.current_anim, p.hurt_timer
			]
		pv.free()
		lv.free()
		if err != "":
			return err
	return true


## Choque con el cuerpo del jefe: empuje mediano, anillos intactos y animación de golpe.
func test_choque_jefe_ponen_anim_de_golpe() -> Variant:
	var assets := FlightSceneAssets.load_from_json(ASSETS)
	var data := _make_level(104, true)
	var lv := data[0] as FlightLevel
	var p := data[1] as FlightPlayer
	var b := lv.boss as FlightBoss
	var pv := _view(assets, p)
	if pv == null:
		lv.free()
		return "no se pudo crear FlightPlayerView"
	_entry_to_active(lv, p)

	p.state = FlightPlayer.State.ACTIVE
	p.rings = RINGS
	b.hp = 3
	b.state = FlightBoss.State.WAITING_HIT
	b.x_sub = p.x_sub
	p.y_sub = roundi(b.collision_y_px() * 256.0)

	lv.tick()
	pv.tick()

	var rings_ok := p.rings == RINGS
	var push_med := p.push_kind == FlightPlayer.PushKind.MEDIUM and p.external_push_x_sub == -4 * 256
	var hurt_anim := pv.current_anim == FlightPlayerView.ANIM_HURT
	var hurt_timer := p.hurt_timer == PhysicsConstants.FLIGHT_PUSH_MEDIUM_DURATION
	var hp_ok := b.hp == 2
	var err := ""
	if not (rings_ok and push_med and hurt_anim and hurt_timer and hp_ok):
		err = "jefe: rings=%d push_kind=%d push_x_sub=%d anim=%d hurt_timer=%d hp=%d" % [
			p.rings, p.push_kind, p.external_push_x_sub, pv.current_anim, p.hurt_timer, b.hp
		]
	pv.free()
	lv.free()
	if err != "":
		return err
	return true


## Cohete: empuje -3 px/tick, sin perder anillos, con animación de golpe.
func test_cohete_empuja_sin_anillos_con_anim_de_golpe() -> Variant:
	var assets := FlightSceneAssets.load_from_json(ASSETS)
	var data := _make_level(105, true)
	var lv := data[0] as FlightLevel
	var p := data[1] as FlightPlayer
	var b := lv.boss as FlightBoss
	var pv := _view(assets, p)
	if pv == null:
		lv.free()
		return "no se pudo crear FlightPlayerView"
	_entry_to_active(lv, p)

	p.state = FlightPlayer.State.ACTIVE
	p.rings = RINGS
	p.x_sub = 250 * 256
	p.y_sub = 120 * 256

	b.spawn_rocket_at(260.0, p.collision_y_px(), 0)
	lv.tick()
	pv.tick()

	var rings_ok := p.rings == RINGS
	var push_ok := p.hit_push_x_sub == -3 * 256 and p.hit_stun_timer == PhysicsConstants.FLIGHT_HIT_STUN_TICKS
	var hurt_anim := pv.current_anim == FlightPlayerView.ANIM_HURT
	var err := ""
	if not (rings_ok and push_ok and hurt_anim):
		err = "cohete: rings=%d hit_push_x_sub=%d hit_stun_timer=%d anim=%d" % [
			p.rings, p.hit_push_x_sub, p.hit_stun_timer, pv.current_anim
		]
	pv.free()
	lv.free()
	if err != "":
		return err
	return true


## Láser: empuje -3 px/tick, quita FLIGHT_LASER_RING_LOSS anillos, animación de golpe.
func test_laser_empuja_quita_anillos_con_anim_de_golpe() -> Variant:
	var assets := FlightSceneAssets.load_from_json(ASSETS)
	var data := _make_level(106, true)
	var lv := data[0] as FlightLevel
	var p := data[1] as FlightPlayer
	var b := lv.boss as FlightBoss
	var pv := _view(assets, p)
	if pv == null:
		lv.free()
		return "no se pudo crear FlightPlayerView"
	_entry_to_active(lv, p)

	p.state = FlightPlayer.State.ACTIVE
	p.rings = RINGS
	p.x_sub = 160 * 256
	p.y_sub = 120 * 256

	b.state = FlightBoss.State.WAITING_HIT
	b.x_sub = FlightBoss.rest_x_sub(VIEW)
	b.attack_tick = 0
	b.hp = PhysicsConstants.FLIGHT_BOSS_MAX_HP
	b.spawn_laser([p])

	# Fase de seguimiento (100 ticks) + aviso (30 ticks).
	for _t in range(130):
		p.rings = RINGS
		p.x_sub = 160 * 256
		lv.tick()
	# Siguiente tick: el láser está ACTIVO y pega al jugador una vez.
	lv.tick()
	pv.tick()

	var rings_ok := p.rings == RINGS - PhysicsConstants.FLIGHT_LASER_RING_LOSS
	var push_ok := p.hit_push_x_sub == -3 * 256 and p.hit_stun_timer == PhysicsConstants.FLIGHT_HIT_STUN_TICKS
	var hurt_anim := pv.current_anim == FlightPlayerView.ANIM_HURT
	var err := ""
	if not (rings_ok and push_ok and hurt_anim):
		err = "laser: rings=%d hit_push_x_sub=%d hit_stun_timer=%d anim=%d" % [
			p.rings, p.hit_push_x_sub, p.hit_stun_timer, pv.current_anim
		]
	pv.free()
	lv.free()
	if err != "":
		return err
	return true
