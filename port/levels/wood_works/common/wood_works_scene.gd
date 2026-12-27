extends "res://levels/shared/act_scene.gd"
## Lo común a las dos escenas de Wood Works. El montaje está en
## levels/shared/act_scene.gd; cada acto solo declara su número y su nombre.

const RULES := preload("res://levels/wood_works/common/wood_works_rules.gd")
const ACT_CARD := preload("res://levels/wood_works/common/wood_works_act_card.gd")

var act_number := 1


func _create_zone() -> ZoneRules:
	return RULES.new(act_number)


func _start_act_card() -> ActCard:
	return ACT_CARD.start(self, level, act_number)


## Los dos actos acaban en cápsula (Active 44), cada uno con su número.
## Sin jefe portado no hay quien libere la cámara de jefe: la arena no la fija y
## se llega andando a la cápsula. Con el jefe en BOSSES vuelve sola.
func _build_level(p_screen: Vector2i, p_decor: bool, p_input: InputSource,
		character: int) -> bool:
	if not super._build_level(p_screen, p_decor, p_input, character):
		return false
	if level.act_end == null:
		return true
	level.act_end.set_ending(PhysicsConstants.ACT_END_KIND_CAPSULE, act_number)
	if not level.bosses.any(func(b: BossActor) -> bool: return b.ends_act()):
		level.act_end.set_boss_camera(-1, -1)
	return true
