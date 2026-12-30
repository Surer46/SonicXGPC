class_name LevelSession
extends Node
## Une el nivel que se está jugando con la partida de Data Select (A149).
##
## Cada escena de nivel jugada sola la monta con attach(). Encadena los actos en
## el orden de ActCatalog, vuelve a la pantalla de origen al acabarse los actos o
## las vidas y, solo si el nivel se abrió desde una partida (Data Select o
## CONTINUE, incluida NO SAVE), lleva personaje, vidas, puntos y esmeraldas
## entre SaveStore y la simulación. La simulación no conoce este módulo.
##
## El disco solo se escribe al entrar en el acto (todavía tras el telón) y al
## terminar el fundido de salida, nunca en mitad del juego.

## Escena a la que se pasa (acto siguiente o pantalla de origen).
signal scene_requested(scene_path: String)

const NODE_NAME := "LevelSession"
## El mismo fundido de salida en blanco de los menús.
const FADE_OUT_TICKS := DataSelectScreen.FADE_OUT_TICKS
const FADE_LAYER := 128
## Espera con el jugador sin vidas antes de salir, para que suene la música de
## Game Over (ESTIMADO: 10 s).
const GAME_OVER_WAIT_TICKS := 600

## Vidas y puntos que RESTART lleva a la escena recargada.
static var _restart_carry: Dictionary = {}

## Escudo con el que se superó un acto y escena que lo recibe (A344). No se
## guarda en la partida.
static var _shield_carry: Dictionary = {}

var auto_change_scene: bool = true
## Grabador de los últimos segundos de juego (solo compilaciones de depuración).
var _recorder: PlayRecorder = null
## Puntos con los que se entró al acto.
var _entry_score := 0
var _entry_shield := 0
## true si el nivel se abrió desde una partida o desde NO SAVE.
var in_session: bool = false

var _scene: Node = null
var _level: Node = null
var _scene_path := ""
var _target := ""
var _progress: Dictionary = {}
var _leaving: bool = false
var _fade_tick: int = 0
var _game_over_tick: int = 0
var _fade_rect: ColorRect = null


## Monta la sesión sobre una escena de nivel ya armada (con su propiedad level,
## Level o FlightLevel) y aplica la partida a sus jugadores.
static func attach(scene: Node) -> LevelSession:
	var session := LevelSession.new()
	session.name = NODE_NAME
	scene.add_child(session)
	session._bind(scene)
	return session


## Zona y act_index de una escena del catálogo; vacío si no está en él.
static func progress_for_scene(scene_path: String) -> Dictionary:
	for zone in ActCatalog.ZONES:
		var acts: Array = zone["actos"]
		for i in acts.size():
			if str(acts[i]["escena"]) == scene_path:
				return {"zone_id": str(zone["id"]), "act_index": i}
	return {}


func fade_rect() -> ColorRect:
	return _fade_rect


func _bind(scene: Node) -> void:
	_scene = scene
	_scene_path = scene.scene_file_path
	_level = scene.get("level") as Node
	in_session = MenuRoutes.launched_from_save and MenuRoutes.launched_act_scene == _scene_path
	if _level == null:
		return
	if GameProgress.is_debug_build() and _level is Level:
		print("DEBUG_A561: montando PlayRecorder; debug=", GameProgress.is_debug_build(), "level=", _level.get_class(), "players=", (_level as Level).players.size())
		var lv := _level as Level
		_recorder = PlayRecorder.new()
		var vs := Vector2i(427, 240)
		if lv.camera != null:
			vs = lv.camera.screen_size()
		_recorder.begin(_scene_path, vs, lv.players.size())
		_scene.add_child(_recorder)
	if in_session:
		_enter_act()
	_apply_restart()
	_apply_shield()
	var act_end := _level.get("act_end") as ActEnd
	if act_end != null:
		act_end.act_finished.connect(_on_act_finished)
	if _level.has_signal("victory_finished"):
		_level.connect("victory_finished", _on_victory_finished)


func _enter_act() -> void:
	var progress := progress_for_scene(_scene_path)
	if not progress.is_empty():
		SaveStore.update_progress(progress)
	var slot := SaveStore.get_slot(SaveStore.active_slot)
	var lives := int(slot.get("lives", SaveStore.DEFAULT_LIVES))
	# Una partida sin vidas empieza de nuevo con las de fábrica.
	if lives <= 0:
		lives = SaveStore.DEFAULT_LIVES
	for player in _level.get("players"):
		player.lives = lives
		player.score = int(slot.get("score", 0))
	var save_state := _level.get("save_state") as SaveState
	if save_state != null:
		save_state.set_emerald_flags(slot.get("emeralds", []))
		# Los anillos gigantes ya usados de este acto no reaparecen (#1933).
		var used: Dictionary = slot.get("special_rings_used", {})
		for id in used.get(_scene_path, []):
			save_state.use_ring((_level as Level).zone.act, int(id))


func is_leaving() -> bool:
	return _leaving


## RESTART: la escena recargada conserva las vidas de ahora y vuelve a los
## puntos con los que se entró.
func prepare_restart() -> void:
	var players: Array = _level.get("players")
	if not players.is_empty():
		_restart_carry = {"scene": _scene_path, "lives": players[0].lives, "score": _entry_score}
		_carry_shield(_scene_path, _entry_shield)


func _apply_restart() -> void:
	var carry := _restart_carry
	_restart_carry = {}
	var players: Array = _level.get("players")
	if str(carry.get("scene", "")) == _scene_path and not players.is_empty():
		players[0].lives = int(carry["lives"])
		players[0].score = int(carry["score"])
	if not players.is_empty():
		_entry_score = players[0].score


static func _carry_shield(scene_path: String, shield: int) -> void:
	_shield_carry = {"scene": scene_path, "shield": shield}


func _apply_shield() -> void:
	var carry := _shield_carry
	_shield_carry = {}
	var players: Array = _level.get("players")
	if players.is_empty() or not players[0] is Player:
		return
	if str(carry.get("scene", "")) == _scene_path:
		players[0].shield = int(carry["shield"])
	_entry_shield = players[0].shield


## Progreso al superar el acto: el acto siguiente (o este, si es el último),
## el acto que se acaba de terminar en last_finished, y las vidas y los puntos
## del primer jugador. game_complete no se toca.
func _finished_progress(next_scene: String) -> Dictionary:
	var progress := progress_for_scene(next_scene if next_scene != "" else _scene_path)
	var finished := progress_for_scene(_scene_path)
	if not finished.is_empty():
		progress["last_finished"] = finished
	var players: Array = _level.get("players")
	if not players.is_empty():
		progress["lives"] = players[0].lives
		progress["score"] = players[0].score
	return progress


func _on_act_finished(_next_frame: int) -> void:
	if _leaving:
		return
	var next_scene := ActCatalog.next_act_scene(_scene_path)
	if in_session:
		_progress = _finished_progress(next_scene)
	var dest := next_scene if next_scene != "" else _origin_scene()
	var cutscene := ActCatalog.cutscene_after(_scene_path)
	var target := dest
	if cutscene != "":
		MenuRoutes.set_cutscene_return(dest)
		target = cutscene
	_start_fade(target)
	if next_scene != "":
		_carry_shield(next_scene, _level.players[0].shield)
		MenuRoutes.launched_act_scene = next_scene


## El vuelo ya termina en fundido y su escena pasa sola a la cinemática, que
## lleva al acto siguiente del catálogo: aquí solo se guarda.
func _on_victory_finished() -> void:
	var next_scene := ActCatalog.next_act_scene(_scene_path)
	if in_session:
		SaveStore.update_progress(_finished_progress(next_scene))
	MenuRoutes.launched_act_scene = next_scene


func _origin_scene() -> String:
	return MenuRoutes.DATA_SELECT_SCENE if in_session else MenuRoutes.ACT_SELECT_SCENE


func _physics_process(_delta: float) -> void:
	step()


## Un tick fijo: cuenta la espera sin vidas y avanza el fundido de salida.
func step() -> void:
	if _level == null:
		return
	if _recorder != null:
		var lv := _level as Level
		_recorder.tick(lv.players, lv.tick_count)
	if not _leaving:
		if _all_game_over():
			_game_over_tick += 1
			if _game_over_tick >= GAME_OVER_WAIT_TICKS:
				# Sin vidas no se guarda nada: la partida queda como al entrar.
				_start_fade(_origin_scene())
		return
	if _fade_tick >= FADE_OUT_TICKS:
		return
	_fade_tick += 1
	_fade_rect.color.a = float(_fade_tick) / float(FADE_OUT_TICKS)
	if _fade_tick == FADE_OUT_TICKS:
		_leave()


func _all_game_over() -> bool:
	var players: Array = _level.get("players")
	for player in players:
		if not player.game_over:
			return false
	return not players.is_empty()


func _start_fade(target: String) -> void:
	_leaving = true
	_target = target
	# El fundido ya da tiempo a cargar el acto siguiente.
	if auto_change_scene and is_inside_tree():
		LevelGate.prepare(target)
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	layer.layer = FADE_LAYER
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)


## Con la pantalla ya en blanco: guarda y cambia de escena.
func _leave() -> void:
	if not _progress.is_empty():
		SaveStore.update_progress(_progress)
	scene_requested.emit(_target)
	if auto_change_scene and _target != "" and is_inside_tree():
		LevelGate.go(get_tree(), _target)
