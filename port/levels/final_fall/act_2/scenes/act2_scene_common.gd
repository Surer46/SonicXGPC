class_name FinalFallAct2SceneCommon
extends RefCounted
## Lo común de las tres escenas de Final Fall Acto 2 (A230): señales hacia la
## vista, escala entera, caja del jugador, freno y bloqueo de control compartido.
##
## Las escenas no conocen el dibujo ni el audio: avisan con señales.
## Tiempos, posiciones y velocidades son de la escena (no física del jugador),
## con aritmética entera escalada por `SCALE := 40` para que 0.5, 0.25, 0.2, 0.1
## y 9.5/2 sean exactos sin acumular coma flotante.

signal sound_requested(sample_name: String)
signal music_requested(action: String, sample_name: String, value: int)
signal effect_requested(effect_name: String, pos: Vector2i)
signal shake_requested(amount: int)
signal background_requested(state: int)

## Factor entero para posiciones y velocidades exactas de la escena.
## En base 40: 1.0 = 40, 0.5 = 20, 0.25 = 10, 0.2 = 8, 0.1 = 4, 9.5 = 380.
const SCALE := 40

## Caja de colisión por defecto del jugador (28x28 alrededor de su centro).
const PLAYER_HALF_W := 14
const PLAYER_HALF_H := 14

## --- Constantes de freno de jugador (#2133-#2136) ---
const BRAKE_THRESHOLD_PX := 5
const BRAKE_FAST_SUB := 128 ## 0.5 px/tick en subpíxeles (1/256)
const BRAKE_SLOW_SUB := 26 ## ~0.1 px/tick en subpíxeles (25.6 -> 26)
const BRAKE_MAX_TICKS := 300


func _to_px(scaled_value: int) -> int:
	@warning_ignore("integer_division")
	return scaled_value / SCALE


func _player_overlaps(p: Player, rect: Rect2i) -> bool:
	var pr := Rect2i(
		p.pixel_x() - PLAYER_HALF_W,
		p.pixel_y() - PLAYER_HALF_H,
		PLAYER_HALF_W * 2,
		PLAYER_HALF_H * 2,
	)
	return pr.intersects(rect)


func _apply_brake(p: Player) -> void:
	var thresh := BRAKE_THRESHOLD_PX * 256
	if p.grounded:
		if p.gsp > thresh:
			p.gsp -= BRAKE_FAST_SUB
		elif p.gsp > 0:
			p.gsp = maxi(0, p.gsp - BRAKE_SLOW_SUB)
	else:
		if p.xsp > thresh:
			p.xsp -= BRAKE_FAST_SUB
		elif p.xsp > 0:
			p.xsp = maxi(0, p.xsp - BRAKE_SLOW_SUB)


func _find_player_by_id(players: Array, pid: int) -> Player:
	if pid == -1:
		return null
	for raw in players:
		var p := raw as Player
		if p != null and is_instance_valid(p) and p.get_instance_id() == pid:
			return p
	return null


## Bloqueo de control compartido por las tres escenas: un jugador puede estar
## bloqueado por varias a la vez y solo se libera cuando no le queda ninguna.
class Locks:
	extends RefCounted

	## id del jugador -> {player: Player, scenes: Array[String]}.
	var _entries: Dictionary = {}

	func lock(scene_id: String, p: Player) -> void:
		if p == null or not is_instance_valid(p):
			return
		var pid := p.get_instance_id()
		if not _entries.has(pid):
			_entries[pid] = {"player": p, "scenes": []}
		var scenes: Array = _entries[pid]["scenes"]
		if not (scene_id in scenes):
			scenes.append(scene_id)
		p.control_locked = true

	func unlock_scene(scene_id: String) -> void:
		var done_ids: Array[int] = []
		for pid: int in _entries.keys():
			var entry: Dictionary = _entries[pid]
			var scenes: Array = entry["scenes"]
			scenes.erase(scene_id)
			if scenes.is_empty():
				var p: Variant = entry["player"]
				if is_instance_valid(p):
					p.control_locked = false
				done_ids.append(pid)
		for pid in done_ids:
			_entries.erase(pid)

	func unlock_all() -> void:
		for pid: int in _entries.keys():
			var entry: Dictionary = _entries[pid]
			var p: Variant = entry["player"]
			if is_instance_valid(p):
				p.control_locked = false
		_entries.clear()

	func prune(players: Array) -> void:
		var remove_ids: Array[int] = []
		for pid: int in _entries.keys():
			var entry: Dictionary = _entries[pid]
			var p: Variant = entry["player"]
			if not is_instance_valid(p):
				remove_ids.append(pid)
				continue
			var in_level := false
			for raw in players:
				if raw == p:
					in_level = true
					break
			if not in_level or p.dead or p.drowning:
				p.control_locked = false
				remove_ids.append(pid)
		for pid in remove_ids:
			_entries.erase(pid)

	func has(pid: int) -> bool:
		return _entries.has(pid)

	func erase(pid: int) -> bool:
		return _entries.erase(pid)

	## Jugadores bloqueados por una escena, en el orden en que se bloquearon.
	func players_locked_by(scene_id: String) -> Array[Player]:
		var out: Array[Player] = []
		for pid in _entries:
			var entry: Dictionary = _entries[pid]
			if scene_id in entry["scenes"]:
				var p: Variant = entry["player"]
				if is_instance_valid(p):
					out.append(p)
		return out
