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
## - Rebote de Touch_KillEnemy: y_vel < 0 -> y_vel += $100; si no, con el
##   jugador por encima del badnik -> y_vel = -y_vel; si no, y_vel -= $100.
## - Cadena: chain_bonus del jugador + 1 y puntos de la tabla del original
##   (badnikkillpoints, #2252-2263): 100, 200, 500, 1000 y 10000 desde el
##   quinto. El jugador la reinicia al tocar el suelo (Sonic_ResetOnFloor).
## - Explosión y animal: solo la señal destroyed (sin gráficos en A9).
## - Cada badnik reacciona al jugador vivo más cercano (nearest_player), así
##   que funciona con varios jugadores (regla 6c).
## - Destruido no vuelve (bit de respawn de S2); MarkObjGone lo descarga y lo
##   recarga en su posición del layout (reset_spawn de cada subclase).
##
## Diferencias con el original (entrega A9): Fusion usa G = min(-5, -G) como
## rebote, el Motobug suma 100 fijos y la Mantis y la Butterfly del acto 1 no
## cuentan para la cadena; aquí todos usan la regla común de S2 + la tabla.

const C = preload("res://engine/physics_constants.gd")

## Explosión + animal + puntos (sin gráficos todavía).
signal destroyed(badnik: Badnik, points: int, by: Player)

## Media caja de contacto (Touch_Sizes de S2).
var touch_hw := 8
var touch_hh := 8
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


## Se puede tocar (collision_flags != 0).
func touchable() -> bool:
	return loaded and not dead


## Touch_Enemy: destruye o hace daño. Devuelve true si se destruyó.
func touch(p: Player, level: Node) -> bool:
	if p.invincible or p.spindash or p.rolling:
		kill_by(p)
		return true
	PlayerHealth.touch_chk_hurt(p, x, level as Level)
	return false


## Touch_KillEnemy: rebote, cadena y puntos.
func kill_by(p: Player) -> void:
	if p.ysp < 0:
		p.ysp += C.BADNIK_BOUNCE_Y
	elif p.pixel_y() < y:
		p.ysp = -p.ysp
	else:
		p.ysp -= C.BADNIK_BOUNCE_Y
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	p.score += points
	destroy()
	destroyed.emit(self, points, p)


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
