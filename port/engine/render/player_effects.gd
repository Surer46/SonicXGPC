class_name PlayerEffects
extends Node2D
## Efectos visuales del jugador (A36): lo que los eventos del original crean o
## muestran alrededor de Sonic con sus sprites originales.
##
## SOLO DIBUJO: lee el estado y las señales de cada Player del nivel y nunca
## escribe en ellos ni en el generador aleatorio del nivel. Con o sin vista, la
## física, el orden de los ticks y los replays son idénticos.
##
## La crea LevelObjectsView como hija suya (junto a LevelEffects) y la avanza
## desde su tick(), una vez por tick del nivel. Soporta varios jugadores: cada
## Player en level.players tiene sus propios efectos.
##
## Cada efecto temporal lleva su propia edad en ticks (1 en el primer tick en
## que se ve), así que termina aunque esté fuera de la vista. El culling solo
## decide si se muestra. Un efecto terminado se libera en el acto: no quedan
## nodos huérfanos.
##
## Los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd). Citas del frame 9; las equivalentes del 10, en
## docs/DECISIONES.md (A36).

const PhysicsC = preload("res://engine/physics_constants.gd")

## Termina al acabar su animación (frame_count * max(repeat, 1) pasos).
const KIND_ONCE := &"once"

## Fusion: dirección 0 = derecha, 16 = izquierda.
const DIR_RIGHT := 0
const DIR_LEFT := 16

## Capa z de los efectos respecto al jugador (z 0 en Level, antes que Objects).
## En Objects (después de Level en el árbol): z 0 dibuja delante de Sonic y
## detrás de High (z 1); z -1 dibuja detrás de Sonic y delante de MiddleFront
## (z -1 en Decor, antes de Level).
const Z_FRONT := 0
const Z_BACK := -1

# --- 1. Boost (chaos dash) y Peel-out boom -----------------------------------
## 'Peel Out Boom' (F9 G86 #720, G3 #45; F10 G83 #646, G2 #47): frame -> handle.
## F9: handle 546 (anim 0, 6 imágenes, vel 50, repeat 1, dir 0/16).
## F10: handle 1336 (anim 0, 9 imágenes, vel 30, repeat 1, dir 0/16).
const BOOM_HANDLES := {9: 546, 10: 1336}
const ANIM_BOOM := 0

## 'starl 4' (F9 G86 #722-#724; F10 G83 #648-#650): estela de destellos del
## chaos dash. Handle 903 en ambos actos (anim 0, 6 imágenes, vel 49, repeat 2).
## #723: X = X('Player') + (Random(32) - 16), Y = Y('Player') + (Random(32) - 16).
## #724: se destruye al terminar la animación 0.
const HANDLE_BOOST_STAR := 903
const ANIM_BOOST_STAR := 0
const BOOST_STAR_SPREAD_MIN := -16
const BOOST_STAR_SPREAD_MAX := 15

## Semilla propia para el reparto visual (#723, #1202) sin tocar level.next_random().
# ESTIMADO: semilla fija determinista solo para el dibujo.
const VISUAL_RNG_SEED := 0x584736

# --- 2. Polvo: frenado (derrape), spindash y peel-out ------------------------
## 'Effects_Dust01' (handle 462, anim 4, 10 imágenes, vel 18, repeat 1 -> 56 ticks).
## - Frenado (M == 4): F9 G191 #1776-#1777 (F10 G186 #1691-#1692), at (0, 13),
##   pulso ((Master_Level.Z / 20) mod 2) == 0 con Special -7 (Z suma 1000/60 ms
##   por tick en #1834), vel 4, dir 448 (izq) / 224 (der).
## - Peel-out (M == 199, CS.G > 40): F9 G3 #47-#48 (F10 G2 #49-#50), at (0, 16),
##   dir 63488 (der -> sopla atrás-izq) / 62 (izq -> sopla atrás-der).
## - El original no tiene polvo al aterrizar.
const HANDLE_DUST := 462
const ANIM_DUST := 4
const SKID_DUST_OFFSET := Vector2i(0, 13)
const SKID_DIR_RIGHT := 6       # centro de direction(224) = bits 5, 6, 7
const SKID_DIR_LEFT := 8        # centro de direction(448) = bits 6, 7, 8
# ESTIMADO: velocidad Fusion Bouncing Ball (code=6 [4] en #1776/#1777) ≈ 0.5 px/tick.
const SKID_DUST_VEL_RIGHT := Vector2(0.25, -0.5)
const SKID_DUST_VEL_LEFT := Vector2(0.0, -0.5)
const PEELOUT_DUST_DIR_RIGHT := 14  # dentro de direction(63488) = bits 11..15
const PEELOUT_DUST_DIR_LEFT := 2    # dentro de direction(62) = bits 1..5
# ESTIMADO: velocidad de desplazamiento del polvo del peel-out (no fijada en #47/#48).
const PEELOUT_DUST_VEL_RIGHT := Vector2(-0.5, -0.25)
const PEELOUT_DUST_VEL_LEFT := Vector2(0.5, -0.25)
## Pulso de #1776/#1777: Master_Level.Z suma 1000/60 ms por tick (#1834).
const SKID_PULSE_NUM := 1000
const SKID_PULSE_DEN := 60
const SKID_PULSE_DIV := 20

## Polvo del spindash: 'Active 66' (handle 344, anim 0, 7 imágenes, vel 40,
## repeat 0 = bucle). F9 G192 #1780-#1781, #1784-#1785 (F10 G187 #1695-#1700):
## - Mirando der (Q == 1, #1780): dir 16 (65536), pos (-4, 13).
## - Mirando izq (Q == -1, #1781): dir 0 (1), pos (5, 13).
## - Se oculta cuando M != 5 (#1784); delante de Sonic (#1785, code=57).
const HANDLE_SPINDASH_DUST := 344
const ANIM_SPINDASH_DUST := 0
const SPINDASH_DUST_OFFSET_RIGHT := Vector2i(-4, 13)
const SPINDASH_DUST_OFFSET_LEFT := Vector2i(5, 13)

# --- 3. Escudos visibles (F9 G116-G119 #991-#1034; F10 equivalente) ----------
## Escudo normal (G116 #992-#994): 'Shield_Normal' (242, anim 0, 7 imág., vel
## 50, bucle). Para Sonic (#993): (X + 2, Y - 4), delante (code=57).
const HANDLE_SHIELD_NORMAL := 242
const SHIELD_NORMAL_OFFSET := Vector2i(2, -4)
## Escudo de fuego (G117 #997-#998, #1003-#1004): dos capas:
## - 'Shield_Flame_Back' (471, anim 0, 18 imág., vel 40, bucle) detrás de Sonic
##   (code=59 -> Z_BACK).
## - 'Shield_Flame_Front' (1003, anim 0, 18 imág., vel 40, bucle) delante de
##   Sonic (code=57 -> Z_FRONT).
## Posición: (0, -1) en bola (anim 7, #997), (0, -4) en el resto (#998).
## Oculto con invencibilidad (#1003).
const HANDLE_SHIELD_FLAME_BACK := 471
const HANDLE_SHIELD_FLAME_FRONT := 1003
const SHIELD_FLAME_OFFSET := Vector2i(0, -4)
const SHIELD_FLAME_ROLL_OFFSET := Vector2i(0, -1)
## Escudo eléctrico (G118 #1014-#1017): 'Shield_Magnetic' (311, anim 0, 16
## imág., vel 40, bucle), delante (code=57). Posición: (0, 0) en bola (#1014),
## (0, -2) en el resto (#1015). Oculto con invencibilidad (#1016).
const HANDLE_SHIELD_MAGNETIC := 311
const SHIELD_MAGNETIC_OFFSET := Vector2i(0, -2)
const SHIELD_MAGNETIC_ROLL_OFFSET := Vector2i(0, 0)
## Escudo de agua (G119 #1030-#1034): 'Shield_Aquatic' (1012, anim 0, 18 imág.,
## vel 40, bucle), delante (code=57). Posición: (0, 5) en bola (#1031), (0, 0)
## en el resto (#1030). Oculto con invencibilidad (#1033).
const HANDLE_SHIELD_AQUATIC := 1012
const SHIELD_AQUATIC_OFFSET := Vector2i(0, 0)
const SHIELD_AQUATIC_ROLL_OFFSET := Vector2i(0, 5)
const ANIM_SHIELD := 0

# --- 4. Invencibilidad (estrellas) y zapatillas ------------------------------
## Invencibilidad (F9 G149 #1201-#1203; F10 equivalente):
## - 'Active 30' (handle 1068, anim 0, 3 imág., vel 25, repeat 1 -> 12 ticks).
## - #1201: Timer every(50) (50 ms = 3 ticks a 60 Hz) mientras EvenMoreValues!
##   AltVal(2:C) > 0 (p.invincible).
## - #1202: X = X('Player') + Random(32) - 16, Y = Y('Player') + Random(32) - 16.
## - #1203: se destruye al acabar la animación 0.
## Nota: 'InvincibleMask' (1076, #1204-#1205) es una máscara de colisión oculta
## (code=26), no un sprite visible. Zapatillas (G150 #1208-#1210): el original
## no tiene estela ni afterimage.
const HANDLE_INVINCIBLE_STAR := 1068
const ANIM_INVINCIBLE_STAR := 0
const INVINCIBLE_STAR_INTERVAL_TICKS := 3
const INVINCIBLE_STAR_SPREAD_MIN := -16
const INVINCIBLE_STAR_SPREAD_MAX := 15


## Un efecto temporal con su sprite.
class Fx:
	extends RefCounted
	var sprite: Sprite2D = null
	var kind: StringName = KIND_ONCE
	var handle := -1
	var anim := 0
	var direction := DIR_RIGHT
	var data: PlayerAnimationData.Direction = null
	## Posición del hotspot al crearse (en píxeles).
	var x := 0.0
	var y := 0.0
	## Velocidad por tick (en píxeles).
	var vx := 0.0
	var vy := 0.0
	## Ticks vividos (1 en el primero).
	var age := 0
	## Jugador que originó el efecto (solo referencia de lectura).
	var owner_id := 0
	## Para efectos acoplados al jugador (spindash, escudos): etiqueta y pasada.
	var tag: StringName = &""
	var seen := 0


var _level: Level = null
## Efectos con edad propia, en orden de creación.
var _timed: Array = []
## Efectos acoplados al jugador mientras dure su estado (spindash, escudos).
var _attached: Array = []
var _pass := 0
## Última animación deducida por jugador (para detectar frenado continuo).
var _prev_anim := {}
## Estado previo del pulso de frenado (#1776/#1777, Special -7) por jugador.
var _skid_pulse := {}
## Ticks consecutivos en invencibilidad por jugador (#1201, every 50 ms = 3 ticks).
var _invincible_ticks := {}
## Clave de _direction() -> Direction (o null).
var _cache := {}
## Generador propio para desplazamientos visuales aleatorios (nunca toca Level).
var _rng := RandomNumberGenerator.new()


func setup(level: Level) -> void:
	_level = level
	_rng.seed = VISUAL_RNG_SEED
	_connect_players()


## Un tick de dibujo, después del tick del nivel. near_rect y culling son los de
## la vista de objetos.
func tick(near_rect: Rect2i, culling: bool) -> void:
	if _level == null or not is_instance_valid(_level):
		return
	_pass += 1
	_connect_players()
	_watch_players()
	_step_timed()
	_drop_attached()
	for fx: Fx in _timed + _attached:
		_cull(fx, near_rect, culling)


## Cuántos efectos hay vivos (temporales + acoplados).
func count() -> int:
	return _timed.size() + _attached.size()


## Todos los efectos vivos (para pruebas).
func get_alive() -> Array:
	return _timed + _attached


## Efectos vivos del object_handle (para pruebas), en orden de creación.
func of_handle(handle: int) -> Array:
	return get_alive().filter(func(fx: Fx) -> bool: return fx.handle == handle)


## Efectos vivos originados por un jugador concreto (para pruebas).
func of_player(p: Player) -> Array:
	var pid := p.get_instance_id()
	return get_alive().filter(func(fx: Fx) -> bool: return fx.owner_id == pid)


# --- Señales de los jugadores ------------------------------------------------

func _connect_players() -> void:
	for p: Player in _level.players:
		if not is_instance_valid(p):
			continue
		if not p.effect_requested.is_connected(_on_player_effect):
			p.effect_requested.connect(_on_player_effect.bind(p))


func _on_player_effect(effect_name: String, offset: Vector2i, facing_left: bool, p: Player) -> void:
	if not is_instance_valid(p):
		return
	var base := Vector2i(p.pixel_x(), p.pixel_y()) + offset
	var dir := DIR_LEFT if facing_left else DIR_RIGHT
	if effect_name == PhysicsC.PEELOUT_BOOM_EFFECT:
		var handle: int = BOOM_HANDLES.get(_level.frame_index, BOOM_HANDLES[9])
		_spawn(KIND_ONCE, handle, ANIM_BOOM, dir, base, Vector2.ZERO, Z_FRONT, p)
	elif effect_name == PhysicsC.CHAOS_DASH_STAR_EFFECT:
		var jitter := Vector2i(
			_rng.randi_range(BOOST_STAR_SPREAD_MIN, BOOST_STAR_SPREAD_MAX),
			_rng.randi_range(BOOST_STAR_SPREAD_MIN, BOOST_STAR_SPREAD_MAX)
		)
		_spawn(KIND_ONCE, HANDLE_BOOST_STAR, ANIM_BOOST_STAR, DIR_RIGHT, base + jitter, Vector2.ZERO, Z_FRONT, p)
	elif effect_name == PhysicsC.PEELOUT_DUST_EFFECT:
		var dust_dir := PEELOUT_DUST_DIR_LEFT if facing_left else PEELOUT_DUST_DIR_RIGHT
		var dust_vel := PEELOUT_DUST_VEL_LEFT if facing_left else PEELOUT_DUST_VEL_RIGHT
		_spawn(KIND_ONCE, HANDLE_DUST, ANIM_DUST, dust_dir, base, dust_vel, Z_FRONT, p)


# --- Lectura por tick del estado de cada jugador -----------------------------

func _watch_players() -> void:
	for p: Player in _level.players:
		if not is_instance_valid(p):
			continue
		var pid := p.get_instance_id()
		var prev_a: int = _prev_anim.get(pid, -1)
		var cur_a := PlayerAnimator.anim_for(p, prev_a)
		_prev_anim[pid] = cur_a
		_watch_skid(p, pid, cur_a)
		_watch_spindash(p)
		_watch_shield(p, cur_a)
		_watch_invincibility(p, pid)


## Polvo de frenado (F9 G191 #1776-#1777).
func _watch_skid(p: Player, pid: int, cur_anim: int) -> void:
	if cur_anim != PlayerAnimator.ANIM_SKID:
		_skid_pulse[pid] = false
		return
	var pulse := ((p.act_time * SKID_PULSE_NUM / SKID_PULSE_DEN) / SKID_PULSE_DIV) % 2 == 0
	var prev_pulse: bool = _skid_pulse.get(pid, false)
	_skid_pulse[pid] = pulse
	if pulse and not prev_pulse:
		var at := Vector2i(p.pixel_x(), p.pixel_y()) + SKID_DUST_OFFSET
		var d := SKID_DIR_LEFT if p.facing_left else SKID_DIR_RIGHT
		var vel := SKID_DUST_VEL_LEFT if p.facing_left else SKID_DUST_VEL_RIGHT
		_spawn(KIND_ONCE, HANDLE_DUST, ANIM_DUST, d, at, vel, Z_FRONT, p)


## Polvo del spindash (F9 G192 #1780-#1781, #1784-#1785).
func _watch_spindash(p: Player) -> void:
	if not p.spindash or p.dead or p.hurt or p.drowning:
		return
	var offset := SPINDASH_DUST_OFFSET_LEFT if p.facing_left else SPINDASH_DUST_OFFSET_RIGHT
	var dir := DIR_RIGHT if p.facing_left else DIR_LEFT
	_attach(p, &"spindash", HANDLE_SPINDASH_DUST, ANIM_SPINDASH_DUST, dir,
		Vector2i(p.pixel_x(), p.pixel_y()) + offset, Z_FRONT)


## Escudos alrededor de Sonic (F9 G116-G119 #991-#1034).
func _watch_shield(p: Player, cur_anim: int) -> void:
	if p.dead or p.shield == PlayerHealth.SHIELD_NONE:
		return
	var base := Vector2i(p.pixel_x(), p.pixel_y())
	var rolling_anim := cur_anim == PlayerAnimator.ANIM_ROLL
	match p.shield:
		PlayerHealth.SHIELD_NORMAL:
			_attach(p, &"shield", HANDLE_SHIELD_NORMAL, ANIM_SHIELD, DIR_RIGHT,
				base + SHIELD_NORMAL_OFFSET, Z_FRONT)
		PlayerHealth.SHIELD_FIRE:
			if p.invincible:
				return
			var off := SHIELD_FLAME_ROLL_OFFSET if rolling_anim else SHIELD_FLAME_OFFSET
			_attach(p, &"shield_back", HANDLE_SHIELD_FLAME_BACK, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_BACK)
			_attach(p, &"shield", HANDLE_SHIELD_FLAME_FRONT, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT)
		PlayerHealth.SHIELD_LIGHTNING:
			if p.invincible:
				return
			var off := SHIELD_MAGNETIC_ROLL_OFFSET if rolling_anim else SHIELD_MAGNETIC_OFFSET
			_attach(p, &"shield", HANDLE_SHIELD_MAGNETIC, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT)
		PlayerHealth.SHIELD_AQUA:
			if p.invincible:
				return
			var off := SHIELD_AQUATIC_ROLL_OFFSET if rolling_anim else SHIELD_AQUATIC_OFFSET
			_attach(p, &"shield", HANDLE_SHIELD_AQUATIC, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT)


## Estrellas de invencibilidad (F9 G149 #1201-#1203).
func _watch_invincibility(p: Player, pid: int) -> void:
	if not p.invincible or p.dead:
		_invincible_ticks[pid] = 0
		return
	var t: int = _invincible_ticks.get(pid, 0) + 1
	_invincible_ticks[pid] = t
	if t % INVINCIBLE_STAR_INTERVAL_TICKS == 1:
		var jitter := Vector2i(
			_rng.randi_range(INVINCIBLE_STAR_SPREAD_MIN, INVINCIBLE_STAR_SPREAD_MAX),
			_rng.randi_range(INVINCIBLE_STAR_SPREAD_MIN, INVINCIBLE_STAR_SPREAD_MAX)
		)
		var at := Vector2i(p.pixel_x(), p.pixel_y()) + jitter
		_spawn(KIND_ONCE, HANDLE_INVINCIBLE_STAR, ANIM_INVINCIBLE_STAR, DIR_RIGHT, at, Vector2.ZERO, Z_FRONT, p)


# --- Efectos acoplados al jugador (spindash, escudos) ------------------------

func _attach(p: Player, tag: StringName, handle: int, anim: int, direction: int,
		at: Vector2i, z: int) -> Fx:
	var pid := p.get_instance_id()
	var fx: Fx = null
	for a: Fx in _attached:
		if a.owner_id == pid and a.tag == tag and a.handle == handle and a.anim == anim:
			fx = a
			break
	if fx == null:
		fx = _new_fx(handle, anim, direction, z)
		if fx == null:
			return null
		fx.owner_id = pid
		fx.tag = tag
		_attached.append(fx)
	elif fx.direction != direction:
		var d := _direction(handle, anim, direction)
		if d != null:
			fx.data = d
			fx.direction = d.direction
	fx.seen = _pass
	fx.age += 1
	fx.sprite.z_index = z
	fx.sprite.position = Vector2(at)
	_show_frame(fx, _steps(fx.data, fx.age - 1))
	return fx


func _drop_attached() -> void:
	var keep: Array = []
	for fx: Fx in _attached:
		if fx.seen == _pass:
			keep.append(fx)
		else:
			_release(fx)
	_attached = keep


# --- Efectos con edad propia -------------------------------------------------

func _spawn(kind: StringName, handle: int, anim: int, direction: int,
		at: Vector2i, vel: Vector2, z: int, owner: Player) -> Fx:
	var fx := _new_fx(handle, anim, direction, z)
	if fx == null:
		return null
	fx.kind = kind
	fx.x = float(at.x)
	fx.y = float(at.y)
	fx.vx = vel.x
	fx.vy = vel.y
	fx.owner_id = owner.get_instance_id() if owner != null else 0
	# Hasta su primer tick() no se ve.
	fx.sprite.visible = false
	_timed.append(fx)
	return fx


func _step_timed() -> void:
	var keep: Array = []
	for fx: Fx in _timed:
		fx.age += 1
		if _update(fx):
			keep.append(fx)
		else:
			_release(fx)
	_timed = keep


## Pone imagen y posición según la edad. false = terminado.
func _update(fx: Fx) -> bool:
	var steps := _steps(fx.data, fx.age - 1)
	if fx.kind == KIND_ONCE:
		var total := fx.data.frame_count() * maxi(fx.data.repeat, 1)
		if steps >= total:
			return false
	if fx.age > 1:
		fx.x += fx.vx
		fx.y += fx.vy
	_show_frame(fx, steps)
	fx.sprite.position = Vector2(roundf(fx.x), roundf(fx.y))
	return true


# --- Sprites -----------------------------------------------------------------

## Imágenes avanzadas en ticks ticks (acumulador de PlayerAnimator, como
## LevelEffects).
static func _steps(d: PlayerAnimationData.Direction, ticks: int) -> int:
	return clampi(d.speed, 0, PlayerAnimator.SPEED_MAX) * ticks / PlayerAnimator.FRAME_STEP


func _direction(handle: int, anim: int, direction: int) -> PlayerAnimationData.Direction:
	var key := handle * 1000000 + anim * 1000 + direction
	if not _cache.has(key):
		var data := PlayerAnimationData.for_object(handle)
		var d: PlayerAnimationData.Direction = null
		if data != null and data.has_animation(anim):
			d = data.get_direction(anim, direction)
			if d == null:
				d = data.get_direction(anim, data.directions(anim)[0])
		else:
			push_error("PlayerEffects: sin animación %d del objeto %d" % [anim, handle])
		_cache[key] = d
	return _cache[key]


## Fx nuevo con su sprite ya en el árbol; null si no hay datos.
func _new_fx(handle: int, anim: int, direction: int, z: int) -> Fx:
	var d := _direction(handle, anim, direction)
	if d == null:
		return null
	var fx := Fx.new()
	fx.handle = handle
	fx.anim = anim
	fx.direction = d.direction
	fx.data = d
	fx.sprite = Sprite2D.new()
	fx.sprite.centered = false
	fx.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.sprite.z_index = z
	add_child(fx.sprite)
	_show_frame(fx, 0)
	return fx


## Imagen número steps (repite por repeat_frame si pasa el final, p. ej. repeat 2
## en starl 4).
func _show_frame(fx: Fx, steps: int) -> void:
	var n := fx.data.frame_count()
	var f: int
	if steps < n:
		f = steps
	else:
		var back := clampi(fx.data.repeat_frame, 0, n - 1)
		f = back + (steps - n) % (n - back)
	fx.sprite.texture = fx.data.textures[f]
	fx.sprite.offset = Vector2(-fx.data.hotspots[f])


## Visible solo si su imagen toca la vista ampliada.
func _cull(fx: Fx, near_rect: Rect2i, culling: bool) -> void:
	if not culling:
		fx.sprite.visible = true
		return
	var size := fx.sprite.texture.get_size()
	var reach := int(maxf(size.x, size.y))
	fx.sprite.visible = near_rect.grow(reach).has_point(Vector2i(fx.sprite.position))


func _release(fx: Fx) -> void:
	remove_child(fx.sprite)
	fx.sprite.free()
