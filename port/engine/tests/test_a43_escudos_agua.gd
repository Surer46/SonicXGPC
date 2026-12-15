extends RefCounted
## Bloque A43: al entrar al agua se pierden el escudo de fuego y el eléctrico
## (decisión de Zuy, docs/DECISIONES.md, "Escudos al ahogarse y en el agua").
## El original no los quita en Obj01_InWater (#1043): la regla es del port.
## El normal y el de burbuja (agua) se conservan; fuera del agua no cambia
## ninguno; el estado es por jugador (uno que entra no toca el escudo de otro).

const H := preload("res://engine/tests/helpers.gd")


static func _empty_map() -> LevelCollisionMap:
	return LevelCollisionMap.create(64, 64)


## Jugador en el aire en (x, y) px con agua en water_y. ysp 1001 lo mete bajo
## el agua en el primer tick (como en test_a4_agua.gd); 0 lo deja fuera.
static func _air_player(wl: WaterLevel, y_px: int, ysp: int) -> Player:
	var p := H.make_air_player(_empty_map(), ReplayInput.new().add(InputState.new(), 10), 200 * 256, y_px * 256, 0, ysp)
	p.water_level = wl
	return p


func test_entrar_pierde_fuego_y_electrico() -> Variant:
	for shield: int in [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_LIGHTNING]:
		var p := _air_player(WaterLevel.create(100), 100, 1001)
		p.shield = shield
		H.step_level(p.water_level, [p])
		var got := [p.underwater, p.shield]
		p.free()
		if got != [true, PlayerHealth.SHIELD_NONE]:
			return "escudo %d al entrar: %s, esperado [true, %d]" % [shield, str(got), PlayerHealth.SHIELD_NONE]
	return true


func test_entrar_conserva_normal_y_agua() -> Variant:
	for shield: int in [PlayerHealth.SHIELD_NORMAL, PlayerHealth.SHIELD_AQUA]:
		var p := _air_player(WaterLevel.create(100), 100, 1001)
		p.shield = shield
		H.step_level(p.water_level, [p])
		var got := [p.underwater, p.shield]
		p.free()
		if got != [true, shield]:
			return "escudo %d al entrar: %s, esperado [true, %d]" % [shield, str(got), shield]
	return true


func test_fuera_del_agua_no_cambia_ninguno() -> Variant:
	for shield: int in [PlayerHealth.SHIELD_NONE, PlayerHealth.SHIELD_NORMAL,
			PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_LIGHTNING, PlayerHealth.SHIELD_AQUA]:
		var p := _air_player(WaterLevel.create(100), 50, 0)
		p.shield = shield
		H.step_level(p.water_level, [p])
		var got := [p.underwater, p.shield]
		p.free()
		if got != [false, shield]:
			return "escudo %d fuera del agua: %s, esperado [false, %d]" % [shield, str(got), shield]
	return true


func test_un_jugador_entra_y_no_toca_el_de_otro() -> Variant:
	var wl := WaterLevel.create(100)
	var a := _air_player(wl, 100, 1001)
	var b := _air_player(wl, 50, 0)
	a.shield = PlayerHealth.SHIELD_FIRE
	b.shield = PlayerHealth.SHIELD_LIGHTNING
	H.step_level(wl, [a, b])
	var got := [a.underwater, a.shield, b.underwater, b.shield]
	a.free()
	b.free()
	if got != [true, PlayerHealth.SHIELD_NONE, false, PlayerHealth.SHIELD_LIGHTNING]:
		return "dos jugadores: %s, esperado [true, %d, false, %d]" % [
			str(got), PlayerHealth.SHIELD_NONE, PlayerHealth.SHIELD_LIGHTNING]
	return true
