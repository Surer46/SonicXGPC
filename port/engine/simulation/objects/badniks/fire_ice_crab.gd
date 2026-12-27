class_name FireIceCrab
extends Badnik
## Cangrejo de fuego y hielo (A374; docs/eventos/peak-panic-objetos.md,
## A1 #1878-#1907, A2 #2060-#2089).
##
## - Patrulla con contador B de 0 a 280: 1..119 camina +1 px/tick (anim 1),
##   121..139 quieto (anim 0), 141..259 camina -1 px/tick (anim 1), 261..279
##   quieto (anim 0), B > 280 vuelve a 0 (#1880-#1885).
## - Con el jugador más cercano en +-130 x / +-130 y y recarga G == 0 suma
##   E += 1; con E > 40 pasa a ataque (D = 1, anim 0) (#1886-#1887).
## - D sube 1 por tick; D > 30 pasa a anim 6; al llegar al fotograma 11 de esa
##   animación (58 ticks a velocidad 19) fija F = 10; D > 120 vuelve a patrullar
##   con E = 0 y recarga G = 80 (#1888-#1891, #1897).
## - Mientras F > 0 crea cada tick un crabice en (+17, -12) y un crabfire en
##   (-17, -12): 10 pares (#1898).
## - Proyectil: rapidez 4 + azar(8) (unidad speed ≈ 1/8 px/tick, ESTIMADO),
##   vy = -(2 + azar(4)), y += vy / 2, vy += 0,25 (#1892, #1899-#1900).
##   Al chocar con terreno rebota una vez con vy = -3 (#1895-#1896).
##   El escudo de fuego desvía crabfire y el eléctrico desvía crabice
##   (vy = -8, rapidez = dir + 5) sin dañar al jugador (#1893-#1894, #1901-#1902).


## Proyectil de fuego (crabfire) o hielo (crabice) del cangrejo.
class Shot:
	extends BadnikProjectile

	var deflect_shield := PlayerHealth.SHIELD_NONE
	var deflect_xsp := 0
	var bounced := false

	func setup_crab_shot(p_name: String, px: int, py: int, p_xsp: int, p_ysp: int,
			p_deflect_shield: int, p_deflect_xsp: int) -> void:
		setup(p_name, px, py, p_xsp, p_ysp, C.FIRE_ICE_CRAB_SHOT_GRAVITY,
			C.FIRE_ICE_CRAB_SHOT_HW, C.FIRE_ICE_CRAB_SHOT_HH)
		destroy_on_hit = false
		deflect_shield = p_deflect_shield
		deflect_xsp = p_deflect_xsp

	## #1893-#1894, #1901-#1902: el escudo correspondiente desvía una sola vez
	## (Flag 0) y protege del daño; sin él daña sin destruirse.
	func touch(p: Player, level: Node) -> bool:
		if p.shield == deflect_shield:
			if not bounced:
				ysp = C.FIRE_ICE_CRAB_SHOT_DEFLECT_YSP
				xsp = deflect_xsp
				bounced = true
			return false
		return super.touch(p, level)

	## #1895-#1896: al solapar terreno con Flag 0 apagada rebota una vez (vy = -3).
	func step(level: Node) -> void:
		super.step(level)
		if not active or bounced:
			return
		var map: LevelCollisionMap = level.collision_map
		if map != null and TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, half_h) <= 0:
			ysp = C.FIRE_ICE_CRAB_SHOT_BOUNCE_YSP
			bounced = true


var patrol_count := 0
var detect_count := 0
var attack_timer := 0
var attack_anim_ticks := 0
var cooldown := 0
var burst_remaining := 0
var burst_triggered := false
var anim_id := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> FireIceCrab:
	var c := FireIceCrab.new()
	c.setup(p_id, p_name, px, py, C.FIRE_ICE_CRAB_TOUCH_HW, C.FIRE_ICE_CRAB_TOUCH_HH)
	c.facing_left = false
	return c


func _think(level: Node) -> void:
	if attack_timer == 0:
		_step_patrol()

	var p := nearest_player(level)
	if cooldown == 0 and in_range(p, C.FIRE_ICE_CRAB_RANGE_X, C.FIRE_ICE_CRAB_RANGE_Y):
		detect_count += 1

	if attack_timer == 0 and detect_count > C.FIRE_ICE_CRAB_DETECT_TICKS:
		attack_timer = 1
		anim_id = 0
		attack_anim_ticks = 0
		burst_triggered = false

	if attack_timer > 0:
		attack_timer += 1
		if attack_timer > C.FIRE_ICE_CRAB_ANIM_ATTACK_TICKS:
			if anim_id != 6:
				anim_id = 6
				attack_anim_ticks = 0
			else:
				attack_anim_ticks += 1

	if cooldown > 0:
		cooldown -= 1

	if attack_timer > C.FIRE_ICE_CRAB_ATTACK_END_TICKS:
		attack_timer = 0
		detect_count = 0
		cooldown = C.FIRE_ICE_CRAB_COOLDOWN_TICKS
		attack_anim_ticks = 0
		burst_triggered = false

	if anim_id == 6 and not burst_triggered and attack_anim_ticks == C.FIRE_ICE_CRAB_FIRE_DELAY_TICKS:
		burst_triggered = true
		burst_remaining = C.FIRE_ICE_CRAB_BURST_COUNT

	if burst_remaining > 0:
		_fire_pair(level)
		burst_remaining -= 1


func _step_patrol() -> void:
	patrol_count += 1
	if patrol_count > 0 and patrol_count < C.FIRE_ICE_CRAB_WALK_RIGHT_END:
		x_sub += C.FIRE_ICE_CRAB_PATROL_SPEED
		_sync_pixels()
		facing_left = false
		anim_id = 1
	elif patrol_count > C.FIRE_ICE_CRAB_IDLE_1_END and patrol_count < C.FIRE_ICE_CRAB_WALK_LEFT_END:
		x_sub -= C.FIRE_ICE_CRAB_PATROL_SPEED
		_sync_pixels()
		facing_left = true
		anim_id = 1
	elif patrol_count > C.FIRE_ICE_CRAB_PATROL_CYCLE:
		patrol_count = 0
	elif (patrol_count > C.FIRE_ICE_CRAB_WALK_RIGHT_END and patrol_count < C.FIRE_ICE_CRAB_IDLE_1_END) \
			or (patrol_count > C.FIRE_ICE_CRAB_WALK_LEFT_END and patrol_count < C.FIRE_ICE_CRAB_PATROL_CYCLE):
		anim_id = 0


func _fire_pair(level: Node) -> void:
	var lv := level as Level
	var ice_spd := C.FIRE_ICE_CRAB_SHOT_SPEED_BASE \
		+ (lv.next_random(C.FIRE_ICE_CRAB_SHOT_SPEED_RAND) if lv != null else 0)
	var ice_vy := C.FIRE_ICE_CRAB_SHOT_VY_BASE \
		+ (lv.next_random(C.FIRE_ICE_CRAB_SHOT_VY_RAND) if lv != null else 0)
	var ice := Shot.new()
	ice.setup_crab_shot("crabice",
		x + C.FIRE_ICE_CRAB_SHOT_OFFSET_X, y + C.FIRE_ICE_CRAB_SHOT_OFFSET_Y,
		ice_spd * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT,
		-ice_vy * C.FIRE_ICE_CRAB_SHOT_VY_HALF_UNIT,
		PlayerHealth.SHIELD_LIGHTNING,
		C.FIRE_ICE_CRAB_SHOT_DEFLECT_ICE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	ice.source = self
	spawn(level, ice)

	var fire_spd := C.FIRE_ICE_CRAB_SHOT_SPEED_BASE \
		+ (lv.next_random(C.FIRE_ICE_CRAB_SHOT_SPEED_RAND) if lv != null else 0)
	var fire_vy := C.FIRE_ICE_CRAB_SHOT_VY_BASE \
		+ (lv.next_random(C.FIRE_ICE_CRAB_SHOT_VY_RAND) if lv != null else 0)
	var fire := Shot.new()
	fire.setup_crab_shot("crabfire",
		x - C.FIRE_ICE_CRAB_SHOT_OFFSET_X, y + C.FIRE_ICE_CRAB_SHOT_OFFSET_Y,
		-fire_spd * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT,
		-fire_vy * C.FIRE_ICE_CRAB_SHOT_VY_HALF_UNIT,
		PlayerHealth.SHIELD_FIRE,
		-C.FIRE_ICE_CRAB_SHOT_DEFLECT_FIRE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	fire.source = self
	spawn(level, fire)


func _reset_state() -> void:
	facing_left = false
	patrol_count = 0
	detect_count = 0
	attack_timer = 0
	attack_anim_ticks = 0
	cooldown = 0
	burst_remaining = 0
	burst_triggered = false
	anim_id = 0
