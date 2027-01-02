class_name BonusDeparture
extends EmeraldDeparture
## Atiende la estrella del Lamp Post en el acto (A617): anota el billete y sale
## como con el anillo gigante, pero hacia el selector de bonus.

const BONUS_NODE_NAME := "BonusDeparture"


## Se conecta a los postes del acto; null si no tiene ninguno.
static func watch(act_scene: Node) -> BonusDeparture:
	var level: Level = act_scene.level
	if level.lamp_posts.is_empty():
		return null
	var node := BonusDeparture.new()
	node.name = BONUS_NODE_NAME
	node._scene = act_scene
	node._level = level
	act_scene.add_child(node)
	for lamp: LampPost in level.lamp_posts:
		lamp.bonus_entered.connect(node._on_entered)
	return node


func _on_entered(lamp: LampPost, p: Player) -> void:
	if tick >= 0:
		return
	var session := _scene.get_node_or_null(LevelSession.NODE_NAME) as LevelSession
	BonusTrip.depart(_scene, _level, p, lamp, session != null and session.in_session)
	_start()


func _leave() -> void:
	BonusTrip.travel(self, BonusTrip.SELECT_SCENE)
