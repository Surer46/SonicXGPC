extends ZoneObject
## Base común de los badniks de zona (A474, A637).
##
## Centraliza la búsqueda del jugador vivo más cercano, el estado muerto y su
## descarga/reaparición, la comprobación de ataque (con `Badnik.player_attacks`)
## y el premio al morir (rebote, cadena de puntos, sonido y explosión).

const EXPLOSION_EFFECT := "Effects_Explosion01"

var dead := false


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	if dead:
		if not _has_active_parts():
			loaded = false
		else:
			update_near_view(camera_x, view_width)
		return
	super.mark_obj_gone(camera_x, view_width)


## true mientras queden restos, chispas, proyectiles o burbujas activos tras morir.
func _has_active_parts() -> bool:
	return false


func reset_spawn() -> void:
	super.reset_spawn()
	dead = false
	active = true


## Jugador vivo más cercano (distancia |dx| + |dy|; empate: primero en level.players).
func nearest_player(level: Node) -> Player:
	var best: Player = null
	var best_d := 0
	for p: Player in level.players:
		if p.dead or p.gone:
			continue
		var d := absi(p.pixel_x() - x) + absi(p.pixel_y() - y)
		if best == null or d < best_d:
			best = p
			best_d = d
	return best


## true si las hélices de Tails volando golpean el punto `at` desde abajo.
func is_tails_propeller_hit(p: Player, at: Vector2i) -> bool:
	return p.character_id == C.CHARACTER_TAILS and p.character.hits_from_below(p, at)


## true si el jugador destruye el cuerpo al tocarlo: ataque estándar de badnik,
## forma Super o planeo de Knuckles.
func player_attacks_body(p: Player, at: Vector2i) -> bool:
	if Badnik.player_attacks(p) or BossCombat.is_super(p):
		return true
	return p.character_id == C.CHARACTER_KNUCKLES and p.character.hits_from_below(p, at)


## Rebote vertical tras destruir el badnik (con ajuste +2 px/tick bajo el agua
## cuando `water_adjust` es true).
func standard_bounce_ysp(p: Player, water_adjust := true) -> int:
	var bounce := mini(-p.ysp, C.BADNIK_BOUNCE_MIN_Y)
	if water_adjust and p.underwater:
		bounce += C.BADNIK_UW_BOUNCE_ADD
	return bounce


## Aplica rebote, puntos en cadena, sonido y explosión al destruir un enemigo.
func award_kill(p: Player, level: Node, new_ysp: int, explosion_pos: Vector2i) -> void:
	p.ysp = new_ysp
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	level.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
	request_sound(level, ObjectSampleNames.BADNIK_DESTROY)
	effect_requested.emit(EXPLOSION_EFFECT, explosion_pos)


## Marca el badnik como muerto (y opcionalmente inactivo) y entrega su premio.
func kill_by(p: Player, level: Node, new_ysp: int, explosion_pos: Vector2i,
		deactivate := true) -> void:
	dead = true
	if deactivate:
		active = false
	award_kill(p, level, new_ysp, explosion_pos)
