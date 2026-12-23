class_name MenuGoBack
extends RefCounted
## Gestión común del botón o gesto Atrás de Android (`quit_on_go_back` y
## `NOTIFICATION_WM_GO_BACK_REQUEST`) para menús, pausa y cinemáticas saltables.

static var _holders: Array[int] = []
static var _default_quit_on_go_back := true


static func handle_notification(owner: Node, what: int, on_back: Callable) -> void:
	match what:
		Node.NOTIFICATION_ENTER_TREE:
			hold(owner)
		Node.NOTIFICATION_EXIT_TREE:
			release(owner)
		Node.NOTIFICATION_WM_GO_BACK_REQUEST:
			if on_back.is_valid():
				on_back.call()


static func hold(owner: Node) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	var tree := owner.get_tree()
	if tree == null:
		return
	_prune_invalid()
	var id := owner.get_instance_id()
	if _holders.is_empty():
		_default_quit_on_go_back = tree.quit_on_go_back
	if not _holders.has(id):
		_holders.append(id)
	tree.quit_on_go_back = false


static func release(owner: Node) -> void:
	if owner == null:
		return
	var id := owner.get_instance_id()
	var idx := _holders.find(id)
	if idx < 0:
		return
	_holders.remove_at(idx)
	_prune_invalid()
	if _holders.is_empty():
		var tree := owner.get_tree() if owner.is_inside_tree() else Engine.get_main_loop() as SceneTree
		if tree != null:
			tree.quit_on_go_back = _default_quit_on_go_back


static func active_holder_count() -> int:
	_prune_invalid()
	return _holders.size()


static func _prune_invalid() -> void:
	var kept: Array[int] = []
	for id in _holders:
		if is_instance_id_valid(id):
			kept.append(id)
	_holders = kept
