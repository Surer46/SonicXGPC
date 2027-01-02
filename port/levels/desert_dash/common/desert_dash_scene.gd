extends "res://levels/shared/act_scene.gd"
## Lo común a las dos escenas de Desert Dash. El montaje está en
## levels/shared/act_scene.gd; cada acto solo declara su número y su nombre.

const RULES := preload("res://levels/desert_dash/common/desert_dash_rules.gd")
const ACT_CARD := preload("res://levels/desert_dash/common/desert_dash_act_card.gd")

var act_number := 1


func _create_zone() -> ZoneRules:
	return RULES.new(act_number)


func _start_act_card() -> ActCard:
	return ACT_CARD.start(self, level, act_number)


## El Acto 1 acaba en letrero (Active 41, creado tras vencer a Metal Sonic) y el
## Acto 2 en cápsula (Active 44 + Active object 18; docs/eventos/desert-dash-jefes.md §8).
func _build_level(p_screen: Vector2i, p_decor: bool, p_input: InputSource,
		character: int) -> bool:
	if not super._build_level(p_screen, p_decor, p_input, character):
		return false
	if level.act_end == null:
		return true
	var end_kind := PhysicsConstants.ACT_END_KIND_SIGNPOST if act_number == 1 \
			else PhysicsConstants.ACT_END_KIND_CAPSULE
	level.act_end.set_ending(end_kind, act_number)
	return true
