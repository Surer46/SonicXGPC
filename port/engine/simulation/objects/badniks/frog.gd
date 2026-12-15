class_name Frog
extends Badnik
## Frog / Mantis Badnik de Final Fall (eventos #1624-1663). Bloque A9.
##
## Original:
##   - Espera en reposo hasta que el jugador más cercano está delante a menos
##     de 100 px en x y +-100 px en y (#1645/#1646): salta verticalmente con
##     ysp = -$400 y gravedad +$22 (#1647) y aterriza en el suelo (TileSensor).
##   - En reposo previo y en el suelo sin atacar (flag 3 apagado y !animation(5),
##     #1625-#1626 negadas) mira hacia el jugador más cercano si X != jugador;
##     durante el salto (anim 5) y durante el ataque (flag 3 encendido) no gira.
##   - En el suelo (flag2): si está en +-100 x / +-130 y suma +2 por frame a
##     attack_count (#1629/#1630 duplicados); reinicia attack_count a 0 solo
##     cuando |dx| >= 100 (#1627-#1628).
##   - Cuando attack_count > 120 entra en ataque (flag3): en el tick 11 saca
##     la lengua (Tongue, vive 80 ticks) a +-27 px; al tocar al jugador lo
##     atrae hacia la rana (xsp +-2 px/frame, ysp 0) sin dañar (#1638/#1641).
##   - En el tick 121 del ataque vuelve a reposo.
##   - #1631: al entrar en ataque reinicia C a -Random(40) usando el generador
##     pseudoaleatorio con semilla fija de Level (replays deterministas).


## Lengua de la Mantis: atrae al jugador hacia el badnik sin dañarlo (#1638/#1641).
class Tongue:
	extends BadnikProjectile
	var pull_xsp := 0

	func touch(p: Player, _level: Node) -> bool:
		p.xsp = pull_xsp
		p.ysp = 0
		if p.grounded:
			p.gsp = pull_xsp
		active = false
		return true


var jumped := false
var landed := false
var attacking := false
var ysp := 0
var attack_count := 0
var attack_timer := 0
var tongue_spawned := false
## Referencia débil para evitar ciclo RefCounted (Tongue.source -> Frog).
var _active_tongue: WeakRef = null


static func create(p_id: int, p_name: String, px: int, py: int) -> Frog:
	var f := Frog.new()
	f.setup(p_id, p_name, px, py, C.FROG_TOUCH_HW, C.FROG_TOUCH_HH)
	f.facing_left = true
	return f


func _face_player(p: Player) -> void:
	if p != null and p.pixel_x() != x:
		facing_left = p.pixel_x() < x


func _think(level: Node) -> void:
	var p := nearest_player(level)
	if not jumped:
		# #1625/#1626 negadas: en reposo (anim 0 != 5, flag 3 apagado) gira hacia p.
		_face_player(p)
		if p != null:
			var ahead := (x - p.pixel_x()) if facing_left else (p.pixel_x() - x)
			var dy := absi(y - p.pixel_y())
			if ahead > 0 and ahead < C.FROG_JUMP_RANGE_X and dy < C.FROG_JUMP_RANGE_Y:
				jumped = true
				ysp = C.FROG_JUMP_YSP
		return

	if not landed:
		y_sub += ysp
		y = y_sub >> C.SUBPIXEL_SHIFT
		ysp += C.FROG_JUMP_GRAVITY
		if ysp > 0:
			var map: LevelCollisionMap = level.collision_map
			if map != null:
				var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, C.FROG_Y_RADIUS)
				if d <= 0:
					y += d
					y_sub = y << C.SUBPIXEL_SHIFT
					ysp = 0
					landed = true
		return

	if attacking:
		attack_timer += 1
		if attack_timer > C.FROG_TONGUE_TICK and not tongue_spawned:
			var t := Tongue.new()
			var dir := -1 if facing_left else 1
			t.setup("frog_tongue", x + dir * C.FROG_TONGUE_DX, y, 0, 0, 0,
				C.FROG_TONGUE_HW, C.FROG_TONGUE_HH)
			t.life = C.FROG_TONGUE_LIFE
			t.pull_xsp = -dir * C.FROG_TONGUE_PULL
			t.source = self
			_active_tongue = weakref(t)
			spawn(level, t)
			tongue_spawned = true
		if attack_timer > C.FROG_ATTACK_END:
			attacking = false
			attack_timer = 0
			tongue_spawned = false
			_active_tongue = null
		return

	# #1625-1626 negadas: en suelo sin atacar (flag 3 apagado, anim 1 != 5) gira.
	_face_player(p)
	# #1627-1628 reinician attack_count solo cuando |dx| >= 100.
	if in_range(p, C.FROG_ATTACK_RANGE_X, C.FROG_ATTACK_RANGE_Y):
		attack_count += C.FROG_ATTACK_STEP
		if attack_count > C.FROG_ATTACK_COUNT:
			attack_count = -level.next_random(C.FROG_ATTACK_RANDOM)
			attacking = true
			attack_timer = 0
			tongue_spawned = false
	elif p != null and absi(x - p.pixel_x()) >= C.FROG_ATTACK_RANGE_X:
		attack_count = 0


## #1637/#1640: al morir la Mantis borra su lengua activa.
func destroy() -> void:
	super.destroy()
	if _active_tongue != null:
		var t: Tongue = _active_tongue.get_ref() as Tongue
		if t != null:
			t.active = false
		_active_tongue = null


func _reset_state() -> void:
	jumped = false
	landed = false
	attacking = false
	ysp = 0
	attack_count = 0
	attack_timer = 0
	tongue_spawned = false
	_active_tongue = null
