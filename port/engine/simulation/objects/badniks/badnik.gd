class_name Badnik
extends LevelObject
## Base común de los badniks (bloque A9).
##
## Cada subclase mueve su badnik en step(level) (enteros y subpíxeles, 60
## ticks) y define su caja de contacto (touch_hw / touch_hh). Lo común vive
## aquí:
##
## - Touch_Enemy de Sonic 2 (lo llama TouchResponse): si el jugador es
##   invencible, hace spindash o rueda (el salto también rueda), el badnik se
##   destruye (Touch_KillEnemy: rebote y cadena de puntos); si no, el jugador
##   recibe daño (Touch_ChkHurt).
## - Rebote del original (#1715, #1719, #2171, #2174): G = min(-5, -G), en
##   subpíxeles ysp = min(-$500, -ysp). Siempre sube al menos 5 px/frame.
## - Cadena: chain_bonus del jugador + 1 y puntos de la tabla del original
##   (badnikkillpoints, #2252-2263): 100, 200, 500, 1000 y 10000 desde el
##   quinto, sumados 32 ticks después de destruir el badnik. El jugador la
##   reinicia al tocar el suelo (Sonic_ResetOnFloor). El Motobug da 100 fijos
##   inmediatos y no entra en la cadena (uses_chain_score() = false).
## - Explosión y animal: solo la señal destroyed (sin gráficos en A9).
## - Cada badnik reacciona al jugador vivo más cercano (nearest_player), así
##   que funciona con varios jugadores (regla 6c).
## - Destruido no vuelve (bit de respawn de S2); MarkObjGone lo descarga y lo
##   recarga en su posición del layout (reset_spawn de cada subclase).
##
## Nota: en el acto 1 original la Mantis y la Butterfly no suman cadena; aquí
## usan la cadena común de badniks (salvo Motobug, uses_chain_score() = false).

const C = preload("res://engine/physics_constants.gd")

## Explosión + animal + puntos (sin gráficos todavía).
signal destroyed(badnik: Badnik, points: int, by: Player)

## Media caja de contacto (Touch_Sizes de S2).
var touch_hw := C.BADNIK_DEFAULT_TOUCH_HALF
var touch_hh := C.BADNIK_DEFAULT_TOUCH_HALF
## Subpíxeles de la posición (x_pos / y_pos de 16.8).
var x_sub := 0
var y_sub := 0
## true = mira a la izquierda.
var facing_left := true
## Destruido (no se recarga).
var dead := false


## Rellena los datos comunes del layout.
func setup(p_id: int, p_name: String, px: int, py: int, hw: int, hh: int) -> void:
	id = p_id
	object_name = p_name
	kind = "enemy"
	x = px
	y = py
	spawn_x = px
	spawn_y = py
	touch_hw = hw
	touch_hh = hh
	width_pixels = hw
	_sync_sub()


func gone_is_static() -> bool:
	return true


## Se puede tocar (collision_flags != 0).
func touchable() -> bool:
	return loaded and not dead


## true si entra en la cadena con retraso de 32 ticks (false en Motobug).
func uses_chain_score() -> bool:
	return true


## true si el jugador destruye un badnik normal al tocarlo (invencible,
## boost, spindash o rodando).
static func player_attacks(p: Player) -> bool:
	return p.invincible or p.is_boosting() or p.spindash or p.rolling


## true si p, al tocar este badnik, lo ataca: en bola o con un golpe propio de
## su ficha.
func attacked_by(p: Player) -> bool:
	return player_attacks(p) or p.character.hits_from_below(p, Vector2i(x, y))


## Touch_Enemy: destruye o hace daño. Devuelve true si se destruyó.
func touch(p: Player, level: Node) -> bool:
	if attacked_by(p):
		kill_by(p, level)
		return true
	PlayerHealth.touch_chk_hurt(p, x, level as Level)
	return false


## Destruye el badnik: rebote del original (G = min(-5, -G)), cadena y puntos.
func kill_by(p: Player, level: Node = null) -> void:
	p.ysp = _rebound_ysp(p)
	var points := C.MOTOBUG_KILL_POINTS
	if uses_chain_score():
		p.chain_bonus += 1
		var table: Array = C.BADNIK_CHAIN_POINTS
		points = table[mini(p.chain_bonus - 1, table.size() - 1)]
		if level != null:
			level.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
		else:
			p.score += points
	else:
		p.score += points
	destroy()
	request_sound(level, ObjectSampleNames.BADNIK_DESTROY)
	destroyed.emit(self, points, p)


## ysp tras destruirlo: el rebote del original o, en un golpe desde abajo, el de
## Touch_EnemyNormal de S3.
func _rebound_ysp(p: Player) -> int:
	if not p.character.hits_from_below(p, Vector2i(x, y)):
		return mini(C.BADNIK_BOUNCE_MIN_Y, -p.ysp)
	if p.ysp < 0:
		return p.ysp + C.TAILS_HIT_REBOUND_STEP
	if p.pixel_y() >= y:
		return p.ysp - C.TAILS_HIT_REBOUND_STEP
	return -p.ysp


## Lo quita del nivel sin puntos (Destroy de Fusion).
func destroy() -> void:
	dead = true
	active = false


## Jugador vivo más cercano (distancia |dx| + |dy|; empate: el primero de
## level.players). null si no hay ninguno.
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


## true si p está dentro de +-rx en x y +-ry en y (comparaciones estrictas
## de Fusion: x > px - rx y x < px + rx).
func in_range(p: Player, rx: int, ry: int) -> bool:
	return p != null and absi(x - p.pixel_x()) < rx and absi(y - p.pixel_y()) < ry


## El nivel lo avanza si está cargado y vivo; las subclases implementan
## _think(level).
func step(level: Node) -> void:
	if not loaded or dead:
		return
	_think(level)


func _think(_level: Node) -> void:
	pass


## Pega el badnik al suelo con TileSensor (capa A). Devuelve false si no hay
## suelo cerca (d fuera de [BADNIK_FLOOR_MIN, BADNIK_FLOOR_MAX)), como el
## ObjFloorDist de los caminantes de S1.
func stick_to_floor(level: Node, y_radius: int) -> bool:
	var map: LevelCollisionMap = level.collision_map
	if map == null:
		return true
	var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, y_radius)
	if d < C.BADNIK_FLOOR_MIN or d >= C.BADNIK_FLOOR_MAX:
		return false
	y += d
	y_sub = (y << C.SUBPIXEL_SHIFT) | (y_sub & C.SUBPIXEL_MASK)
	return true


## Copia x / y a los subpíxeles (fracción a 0).
func _sync_sub() -> void:
	x_sub = x << C.SUBPIXEL_SHIFT
	y_sub = y << C.SUBPIXEL_SHIFT


## Copia los subpíxeles a x / y.
func _sync_pixels() -> void:
	x = x_sub >> C.SUBPIXEL_SHIFT
	y = y_sub >> C.SUBPIXEL_SHIFT


## Crea un proyectil en el nivel (Level.add_projectile).
func spawn(level: Node, proj: BadnikProjectile) -> void:
	level.add_projectile(proj)


## MarkObjGone: recargado en su posición del layout. Destruido no vuelve.
func reset_spawn() -> void:
	super.reset_spawn()
	_sync_sub()
	facing_left = true
	_reset_state()


## Estado propio de la subclase al recargarse.
func _reset_state() -> void:
	pass
