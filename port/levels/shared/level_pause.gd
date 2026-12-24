class_name LevelPause
extends Node
## Une el menú de pausa (PauseMenu) con la escena de nivel que se juega: congela
## y reanuda, y atiende RESTART, CHECKPOINT y EXIT.
##
## La escena aporta level (Level o FlightLevel), player, hud, touch_controls y
## act_card; hud y touch_controls pueden llegar más tarde (montaje repartido).

## Escena a la que se pasa con RESTART (la misma) o EXIT.
signal scene_requested(scene_path: String)

const NODE_NAME := "LevelPause"
const TITLE_TEXTURE := "res://assets/final_fall/images/7684.png"

var auto_change_scene := true
var menu: PauseMenu = null

var _scene: Node = null
var _level: Node = null
var _previous_mode := Node.PROCESS_MODE_INHERIT
var _was_suppressed := false
## A271: CHECKPOINT espera al telón; el nivel sigue congelado.
var _holding := false


static func attach(scene: Node) -> LevelPause:
	var pause := LevelPause.new()
	pause.name = NODE_NAME
	scene.add_child(pause)
	pause._bind(scene)
	return pause


func _bind(scene: Node) -> void:
	_scene = scene
	_level = scene.get("level") as Node
	var view: Vector2i = _level.call("hud_view_size") if _level.has_method("hud_view_size") \
			else _level.get("camera").screen_size()
	menu = PauseMenu.new()
	menu.title_texture_path = TITLE_TEXTURE
	menu.can_open = _can_open
	menu.checkpoint_state = _checkpoint_state
	menu.options_factory = _make_options
	menu.open_button_rect = _hud_button_rect
	_name_place()
	add_child(menu)
	menu.setup(view, UserSettings.active(), TouchAvailability.is_mobile())
	menu.opened.connect(_freeze)
	menu.opened.connect(MenuAudio.pause)
	menu.resume_cued.connect(MenuAudio.resume)
	menu.resumed.connect(_unfreeze)
	menu.restart_requested.connect(_on_restart)
	menu.checkpoint_requested.connect(_on_checkpoint)
	menu.exit_requested.connect(_on_exit)
	menu.view_changed.connect(_on_view_changed)
	menu.cursor_cued.connect(MenuAudio.cursor)
	menu.accept_cued.connect(MenuAudio.accept)
	menu.back_cued.connect(MenuAudio.back)
	_connect_touch()


## Entrega al menú el nombre de zona y acto y el destino de EXIT.
func _name_place() -> void:
	var progress := LevelSession.progress_for_scene(_scene.scene_file_path)
	for zone in ActCatalog.ZONES:
		if not progress.is_empty() and str(zone["id"]) == str(progress["zone_id"]):
			var acts: Array = zone["actos"]
			menu.zone_label = str(zone["nombre"])
			# Una zona de un solo acto no lo nombra.
			if acts.size() > 1:
				menu.act_label = str(acts[int(progress["act_index"])]["nombre"])
	match MenuRoutes.exit_scene():
		MenuRoutes.ACT_SELECT_SCENE:
			menu.exit_hint = "RETURN TO ACT SELECT"
		MenuRoutes.DATA_SELECT_SCENE:
			menu.exit_hint = "RETURN TO DATA SELECT"
		MenuRoutes.MAIN_MENU_SCENE:
			menu.exit_hint = "RETURN TO THE MAIN MENU"


func _process(_delta: float) -> void:
	_connect_touch()


## El botón táctil de pausa del nivel abre el menú.
func _connect_touch() -> void:
	var touch := _touch()
	if touch != null and not touch.action_pressed.is_connected(_on_touch_action):
		touch.action_pressed.connect(_on_touch_action)


func _on_touch_action(action: StringName) -> void:
	if action == PauseMenu.ACTION:
		menu.open()


func _touch() -> TouchControls:
	var value: Variant = _scene.get("touch_controls")
	return value as TouchControls if is_instance_valid(value) else null


func _hud() -> LevelHud:
	var value: Variant = _scene.get("hud")
	return value as LevelHud if is_instance_valid(value) else null


func _hud_button_rect() -> Rect2:
	var hud := _hud()
	if hud == null or hud.pause_button == null or not hud.pause_button.visible:
		return Rect2()
	return Rect2(hud.pause_button.rect)


## No se pausa con la tarjeta del acto, muerto, en el fin de acto o victoria, ni
## durante el fundido de salida.
func _can_open() -> bool:
	if _level.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	var card: Variant = _scene.get("act_card")
	if is_instance_valid(card) and (card as ActCard).tick < ActCard.END_TICK:
		return false
	var session := _session()
	if session != null and session.is_leaving():
		return false
	var act_end: Variant = _level.get("act_end")
	if act_end != null and (act_end as ActEnd).finished != 0:
		return false
	if _level.get("victory") == true:
		return false
	for player: Variant in _level.get("players"):
		if player.gone or player.game_over or player.get("dead") == true:
			return false
		if player is FlightPlayer and player.state == FlightPlayer.State.DEFEATED:
			return false
	return not (_level.has_method("has_captured_players") and _level.call("has_captured_players"))


func _session() -> LevelSession:
	return _scene.get_node_or_null(LevelSession.NODE_NAME) as LevelSession


func _checkpoint_state() -> PauseMenu.Checkpoint:
	var level := _level as Level
	if level == null:
		return PauseMenu.Checkpoint.HIDDEN
	if level.has_checkpoint(_scene.get("player")):
		return PauseMenu.Checkpoint.READY
	return PauseMenu.Checkpoint.LOCKED


func _make_options() -> Node2D:
	var panel := PauseOptionsPanel.new()
	panel.live_hud = _hud
	return panel


func _freeze() -> void:
	_previous_mode = _level.process_mode
	_level.process_mode = Node.PROCESS_MODE_DISABLED
	var touch := _touch()
	if touch != null:
		_was_suppressed = touch.suppressed
		touch.suppressed = true
	GameAudio.shared().set_gameplay_paused(true)


func _unfreeze() -> void:
	if _holding:
		return
	_level.process_mode = _previous_mode
	var touch := _touch()
	if touch != null:
		touch.suppressed = _was_suppressed
	var hud := _hud()
	if hud != null:
		hud.sync_touch_layout()
	# El botón que eligió CONTINUE (A, salto) no debe hacer saltar al volver.
	if InputMap.has_action(&"jump"):
		Input.action_release(&"jump")
	GameAudio.shared().set_gameplay_paused(false)


## Si la escena se presenta (A271), primero se oscurece y recoloca en negro.
func _on_checkpoint() -> void:
	if _scene.has_method("darken_then"):
		_holding = _scene.call("darken_then", _restart_in_the_dark)
	if not _holding:
		_restart_checkpoint()


func _restart_in_the_dark() -> void:
	# Antes de recolocar: la tarjeta congela sobre el nivel ya reanudado.
	_holding = false
	_unfreeze()
	_restart_checkpoint()


func _restart_checkpoint() -> void:
	(_level as Level).restart_from_checkpoint(_scene.get("player"))


func _on_restart() -> void:
	var session := _session()
	if session != null:
		session.prepare_restart()
	_leave(_scene.scene_file_path)


func _on_exit() -> void:
	_leave(MenuRoutes.exit_scene())


func _on_view_changed(view: Vector2i) -> void:
	if _scene != null and _scene.has_method("resize_view"):
		_scene.call("resize_view", view)


func _leave(target: String) -> void:
	# No stop_all(): el «aceptar» de YES tiene que oírse durante el cambio.
	GameAudio.shared().stop_music()
	GameAudio.shared().stop_effects()
	scene_requested.emit(target)
	if auto_change_scene and target != "" and is_inside_tree():
		LevelGate.go(get_tree(), target)
