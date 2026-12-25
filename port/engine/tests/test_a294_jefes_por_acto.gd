extends RefCounted
## A294: los jefes y la arena salen de las reglas del acto, en su orden de tick.

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const COLLISION := "res://assets/final_fall/collision/act1.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"
const WATER := "res://assets/water/water.json"


static func _act1(rules: ZoneRules, character := PhysicsConstants.CHARACTER_SONIC) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.zone = rules
	lv.character_id = character
	lv.load_level(COLLISION, WATER, 9, Vector2i.ZERO, LAYOUT)
	return lv


## Con Knuckles el Acto 1 tiene a Fang (avanza antes de los Lamp Post) y a Eggman
## (después de los anillos gigantes), en ese orden, y sus dos plataformas de arena.
func test_acto_1_dos_jefes_en_orden() -> Variant:
	var lv := _act1(H.ff_rules(1), PhysicsConstants.CHARACTER_KNUCKLES)
	var got := [lv.bosses.map(func(b: BossActor) -> Array: return [b.id, b.steps_early(), b.ends_act()]),
		lv.boss_platforms.map(func(p: LevelObject) -> int: return p.id), lv.act_end.boss_required]
	lv.free()
	var want := [[[359, true, false], [84, false, true]], [391, 392], true]
	return true if got == want else "jefes, plataformas, exigido: %s" % str(got)


## Sin reglas de zona el motor no crea jefes ni arena.
func test_zona_neutra_sin_jefes() -> Variant:
	var lv := _act1(ZoneRules.new())
	var got := [lv.bosses.size(), lv.boss_platforms.size(), lv.act_end.boss_required]
	lv.free()
	return true if got == [0, 0, false] else "jefes, plataformas, exigido: %s" % str(got)
