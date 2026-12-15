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
## Burbuja bajo el agua: sube con vaivén sinusoidal hasta la superficie (#1816-#1818).
const KIND_BUBBLE := &"bubble"

## Fusion: dirección 0 = derecha, 16 = izquierda.
const DIR_RIGHT := 0
const DIR_LEFT := 16

## Capa z de los efectos respecto al jugador (z 0 en Level, antes que Objects).
## En Objects (después de Level en el árbol): z 0 dibuja delante de Sonic y
## detrás de High (z 1); z -1 dibuja detrás de Sonic y delante de MiddleFront
## (z -1 en Decor, antes de Level).
const Z_FRONT := 0
const Z_BACK := -1

# --- Mezclas y transparencias del .mfa (A49) ---------------------------------
## Valor en HANDLE_BLENDS para mezcla aditiva (ADD 0x9 u OR 0x5 en el .mfa).
## Un entero positivo n representa BLEND n: alfa = (128 - n) / 128.
## Los handles fuera de la tabla usan tinta normal (0x0): sin material, alfa 1.
const BLEND_ADD := -1
const BLEND_ALPHA_MAX := 128.0
## Effects_Dust01 (462): BLEND 100 en el .mfa -> alfa (128 - 100) / 128.
const DUST_BLEND_VALUE := 100
## Shield_Normal (242): BLEND 48 inicial, #2302 (F10 #2239) pasa a 75.
const SHIELD_NORMAL_BLEND_VALUE := 75
## Tabla única handle -> mezcla compartida por PlayerEffects, LevelEffects y
## LevelObjectsView.
const HANDLE_BLENDS := {
	# ADD (0x9):
	424: BLEND_ADD,   # Effects_Explosion01
	913: BLEND_ADD,   # Explosion (estela de pedazos de explosión)
	1040: BLEND_ADD,  # Active 81 (bola de fuego de Eggman)
	1048: BLEND_ADD,  # Active 82 (llamas de Eggman)
	1068: BLEND_ADD,  # Active 30 (estrellas de invencibilidad)
	1116: BLEND_ADD,  # Active 42 (destello del letrero)
	# OR (0x5 -> ADD en Godot):
	546: BLEND_ADD,   # Peel Out Boom (Acto 1)
	1336: BLEND_ADD,  # Peel Out Boom (Acto 2)
	1084: BLEND_ADD,  # sparklegold (Acto 1)
	1332: BLEND_ADD,  # sparklegold (Acto 2)
	1146: BLEND_ADD,  # Bubble Small
	1154: BLEND_ADD,  # Bubble Small 2
	# BLEND n (alfa = (128 - n) / 128):
	462: DUST_BLEND_VALUE,          # Effects_Dust01 (polvo del peel-out y frenado)
	242: SHIELD_NORMAL_BLEND_VALUE, # Shield_Normal (#2302 -> 75)
}

## Material aditivo único compartido entre PlayerEffects, LevelEffects y LevelObjectsView.
static var _shared_add_mat: CanvasItemMaterial = null


## Devuelve el CanvasItemMaterial aditivo compartido (se crea una sola vez).
static func shared_add_material() -> CanvasItemMaterial:
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _shared_add_mat


## Aplica la mezcla o transparencia de HANDLE_BLENDS al sprite del objeto handle.
## Los handles fuera de la tabla quedan en tinta normal (sin material, alfa 1.0).
static func apply_blend(sprite: Sprite2D, handle: int) -> void:
	var blend: int = HANDLE_BLENDS.get(handle, 0)
	if blend == BLEND_ADD:
		sprite.material = shared_add_material()
		sprite.modulate.a = 1.0
	elif blend > 0:
		sprite.material = null
		sprite.modulate.a = (BLEND_ALPHA_MAX - float(blend)) / BLEND_ALPHA_MAX
	else:
		sprite.material = null
		sprite.modulate.a = 1.0

# --- 1. Boost (chaos dash) y Peel-out boom -----------------------------------
## 'Peel Out Boom' (F9 G86 #720, G3 #45; F10 G83 #646, G2 #47): frame -> handle.
## F9: handle 546 (anim 0, 6 imágenes, vel 50, repeat 1, dir 0/16).
## F10: handle 1336 (anim 0, 9 imágenes, vel 30, repeat 1, dir 0/16).
## Mezcla aditiva (el original ilumina sobre Sonic; el final casi negro se
## desvanece). #50 (F10 #52): se destruye al salir del peel-out y de las
## animaciones 2 y 29. #51 (F10 #53): copia el ángulo de dibujo de Sonic.
const BOOM_HANDLES := {9: 546, 10: 1336}
const ANIM_BOOM := 0

## 'starl 4' (F9 G86 #722-#724; F10 G83 #648-#650): estela de destellos del
## chaos dash. Handle 903 en ambos actos (anim 0, 6 imágenes, vel 49, repeat 2).
## #723: X = X('Player') + (Random(32) - 16), Y = Y('Player') + (Random(32) - 16).
## #724: se destruye al terminar la animación 0.
const HANDLE_BOOST_STAR := 903
const ANIM_BOOST_STAR := 0

## Estela cian del boost (A44, referencia: Sonic XG Time Attack).
## Copia del sprite actual de Sonic tintada en cian y semitransparente que lo
## sigue unos ticks por detrás, detrás de Sonic (Z_BACK), en suelo, aire y bola,
## mientras dura la racha del boost (chaos_dash_fired).
const TAG_BOOST_TRAIL := &"boost_trail"
# ESTIMADO: retraso en ticks de la estela respecto a Sonic (docs/DECISIONES.md, A44).
const BOOST_TRAIL_DELAY_TICKS := 3
# ESTIMADO: tinte cian y opacidad de la estela (docs/DECISIONES.md, A44).
const BOOST_TRAIL_COLOR := Color(0.2, 0.95, 1.0)
const BOOST_TRAIL_ALPHA := 0.65

## Semilla propia para el reparto visual (#723, #1202) sin tocar level.next_random().
# ESTIMADO: semilla fija determinista solo para el dibujo.
const VISUAL_RNG_SEED := 0x584736

## Clave de la caché de direcciones: handle y anim no deben solaparse.
const DIRECTION_KEY_HANDLE_STRIDE := 1000000
const DIRECTION_KEY_ANIM_STRIDE := 1000

# --- 2. Polvo: frenado (derrape), spindash y peel-out ------------------------
## 'Effects_Dust01' (handle 462, anim 4, 10 imágenes, vel 18, repeat 1 -> 56 ticks).
## - Frenado (M == 4): F9 G191 #1776-#1777 (F10 G186 #1691-#1692), at (0, 13),
##   pulso ((Master_Level.Z / 20) mod 2) == 0 con Special -7 (Z suma 1000/60 ms
##   por tick en #1834, división entera: 16 * t), vel 4, dir 448 (izq) / 224 (der).
## - Peel-out (M == 199, CS.G > 40): F9 G3 #47-#48 (F10 G2 #49-#50), at (0, 16),
##   dir 63488 (der -> sopla atrás-izq) / 62 (izq -> sopla atrás-der).
## - El original no tiene polvo al aterrizar.
const HANDLE_DUST := 462
const ANIM_DUST := 4
const SKID_DUST_OFFSET := Vector2i(0, 13)
const SKID_DIR_RIGHT := 8       # centro de direction(448) = bits 6, 7, 8 (#1776)
const SKID_DIR_LEFT := 6        # centro de direction(224) = bits 5, 6, 7 (#1777)
# ESTIMADO: velocidad Fusion Bouncing Ball (code=6 [4] en #1776/#1777) ≈ 0.5 px/tick.
const SKID_DUST_VEL_RIGHT := Vector2(0.0, -0.5)
const SKID_DUST_VEL_LEFT := Vector2(0.25, -0.5)
const PEELOUT_DUST_DIR_RIGHT := 14  # dentro de direction(63488) = bits 11..15
const PEELOUT_DUST_DIR_LEFT := 2    # dentro de direction(62) = bits 1..5
# ESTIMADO: velocidad de desplazamiento del polvo del peel-out (no fijada en #47/#48).
const PEELOUT_DUST_VEL_RIGHT := Vector2(-0.5, -0.25)
const PEELOUT_DUST_VEL_LEFT := Vector2(0.5, -0.25)
## Pulso de #1776/#1777: Master_Level.Z suma 1000/60 ms por tick (#1834). La
## división es entera, como en Fusion: 1000 / 60 = 16 ms por tick.
const SKID_PULSE_MS_NUM := 1000
const SKID_PULSE_MS_DEN := 60
const SKID_PULSE_MS_PER_TICK := SKID_PULSE_MS_NUM / SKID_PULSE_MS_DEN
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
## 50, bucle). Para Sonic (#993): (X + 2, Y - 4), delante (code=57). #2302
## (F10 #2239): semitransparente, alpha (128 - 75) / 128.
## #2299 (F10 #2236): con invencibilidad no se dibuja ninguno de los cuatro.
const HANDLE_SHIELD_NORMAL := 242
const SHIELD_NORMAL_OFFSET := Vector2i(2, -4)
## #2302 (F10 #2239): code=39 [75] con Alpha de 128 -> alpha = (128 - 75) / 128.
const SHIELD_ALPHA_MAX := BLEND_ALPHA_MAX
const SHIELD_NORMAL_ALPHA_VALUE := float(SHIELD_NORMAL_BLEND_VALUE)
const SHIELD_NORMAL_ALPHA := (SHIELD_ALPHA_MAX - SHIELD_NORMAL_ALPHA_VALUE) / SHIELD_ALPHA_MAX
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

# --- 5. Agua: salpicadura y burbujas (A48a) ----------------------------------
## Salpicadura al entrar o salir del agua (F9 G120 #1043, #1045; F10 G117 #969, #971):
## 'Effects_WaterSplash' (handle 213, anim 4, 8 imágenes, vel 50, repeat 1 -> 16 ticks,
## mezcla normal) en (X del jugador, altura del agua).
const HANDLE_WATER_SPLASH := 213
const ANIM_WATER_SPLASH := 4

## Burbujas bajo el agua (F9 G195 #1798-#1801, #1815-#1820; F10 G190 #1713-#1716, #1730-#1735):
## - 'Bubble Small' (handle 1146, anim 0, 1 imagen, mezcla OR -> ADD en Godot):
##   creada por el jugador bajo el agua sin escudo de agua en (0, -10) cada 1600 ms
##   (96 ticks, #1800) y cada 1000 ms (60 ticks, #1801).
## - 'Bubble Small 2' (handle 1154, anim 0 -> 1, mezcla OR -> ADD): burbuja respirable
##   de 'Active 48' (#1798), sin instancias colocadas en el layout de Acto 1/2.
const HANDLE_BUBBLE_SMALL := 1146
const HANDLE_BUBBLE_LARGE := 1154
const ANIM_BUBBLE := 0
const BUBBLE_OFFSET := Vector2i(0, -10)
const BUBBLE_INTERVAL_A_TICKS := 96
const BUBBLE_INTERVAL_B_TICKS := 60
## #1816: velocidad Bouncing Ball Random(5) + 4 (1/8 px/tick hacia arriba).
const BUBBLE_SPEED_BASE := 4
const BUBBLE_SPEED_SPREAD := 5
const FUSION_SPEED_TO_PX := 0.125
## #1816 / #1817: AltVal C = 1 + Random(3) (grados/tick), D = 2 + Random(3) (amplitud px).
const BUBBLE_PHASE_STEP_BASE := 1
const BUBBLE_PHASE_STEP_SPREAD := 3
const BUBBLE_AMP_BASE := 2
const BUBBLE_AMP_SPREAD := 3
## #1818: se destruye si Y < Y('General_Water_Horizon') + 5.
const BUBBLE_SURFACE_MARGIN := 5
## Tope de seguridad (< 600 ticks) para liberar burbujas en agua muy profunda.
const BUBBLE_MAX_LIFE := 540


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
	## Oscilación horizontal de burbujas (#1816-#1817): centro X, fase, paso y amplitud.
	var base_x := 0.0
	var phase := 0
	var phase_step := 0
	var amp := 0.0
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
## Jugadores con efecto_requested conectado: instance_id -> Player.
var _connected := {}
## Última animación deducida por jugador (para detectar frenado continuo).
var _prev_anim := {}
## Estado previo del pulso de frenado (#1776/#1777, Special -7) por jugador.
var _skid_pulse := {}
## Ticks consecutivos en invencibilidad por jugador (#1201, every 50 ms = 3 ticks).
var _invincible_ticks := {}
## Ticks consecutivos bajo el agua sin escudo de agua por jugador (#1800/#1801).
var _underwater_ticks := {}
## Historial reciente de pose/posición por jugador para la estela cian del boost (A44).
var _boost_history := {}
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


## Estela cian activa de un jugador, o null si no tiene (para pruebas).
func boost_trail_of(p: Player) -> Fx:
	var pid := p.get_instance_id()
	for fx: Fx in _attached:
		if fx.owner_id == pid and fx.tag == TAG_BOOST_TRAIL:
			return fx
	return null


# --- Señales de los jugadores ------------------------------------------------

func _connect_players() -> void:
	_prune_players()
	for p: Player in _level.players:
		if not is_instance_valid(p):
			continue
		var pid := p.get_instance_id()
		_connected[pid] = p
		var cb := _on_player_effect.bind(p)
		if not p.effect_requested.is_connected(cb):
			p.effect_requested.connect(cb)
		var wcb := _on_water_splash.bind(p)
		if not p.water_splash.is_connected(wcb):
			p.water_splash.connect(wcb)


## Olvida a los jugadores que ya no están en level.players: desconecta su señal
## (si la instancia sigue viva) y borra su estado por jugador.
func _prune_players() -> void:
	var alive := {}
	for p: Player in _level.players:
		if is_instance_valid(p):
			alive[p.get_instance_id()] = true
	var gone: Array = []
	for pid: int in _connected:
		if not alive.has(pid):
			gone.append(pid)
	for pid: int in gone:
		var p: Player = _connected[pid]
		if is_instance_valid(p):
			var cb := _on_player_effect.bind(p)
			if p.effect_requested.is_connected(cb):
				p.effect_requested.disconnect(cb)
			var wcb := _on_water_splash.bind(p)
			if p.water_splash.is_connected(wcb):
				p.water_splash.disconnect(wcb)
		_connected.erase(pid)
		_prev_anim.erase(pid)
		_skid_pulse.erase(pid)
		_invincible_ticks.erase(pid)
		_underwater_ticks.erase(pid)
		_boost_history.erase(pid)


## Reparto aleatorio de #723 y #1202: Random(SPREAD) + OFFSET en cada eje.
func _star_jitter() -> Vector2i:
	var low := PhysicsC.CHAOS_DASH_STAR_OFFSET
	var high := low + PhysicsC.CHAOS_DASH_STAR_SPREAD - 1
	return Vector2i(_rng.randi_range(low, high), _rng.randi_range(low, high))


func _player_z_offset(p: Player) -> int:
	return PlayerAnimator.CORKSCREW_BEHIND_Z if PlayerAnimator.is_behind_corkscrew(p) else 0


func _on_player_effect(effect_name: String, offset: Vector2i, facing_left: bool, p: Player) -> void:
	if not is_instance_valid(p):
		return
	var base := Vector2i(p.pixel_x(), p.pixel_y()) + offset
	var dir := DIR_LEFT if facing_left else DIR_RIGHT
	var z := Z_FRONT + _player_z_offset(p)
	if effect_name == PhysicsC.PEELOUT_BOOM_EFFECT:
		var handle: int = BOOM_HANDLES.get(_level.frame_index, BOOM_HANDLES[9])
		_spawn(KIND_ONCE, handle, ANIM_BOOM, dir, base, Vector2.ZERO, z, p)
	elif effect_name == PhysicsC.CHAOS_DASH_STAR_EFFECT:
		_spawn(KIND_ONCE, HANDLE_BOOST_STAR, ANIM_BOOST_STAR, DIR_RIGHT, base + _star_jitter(),
			Vector2.ZERO, z, p)
	elif effect_name == PhysicsC.PEELOUT_DUST_EFFECT:
		var dust_dir := PEELOUT_DUST_DIR_LEFT if facing_left else PEELOUT_DUST_DIR_RIGHT
		var dust_vel := PEELOUT_DUST_VEL_LEFT if facing_left else PEELOUT_DUST_VEL_RIGHT
		_spawn(KIND_ONCE, HANDLE_DUST, ANIM_DUST, dust_dir, base, dust_vel,
			Z_BACK + _player_z_offset(p), p)


## Salpicadura al entrar o salir del agua (F9 #1043, #1045; F10 #969, #971).
func _on_water_splash(_entering: bool, p: Player) -> void:
	if not is_instance_valid(p) or _level == null or _level.water_level == null:
		return
	var at := Vector2i(p.pixel_x(), _level.water_level.level_y)
	_spawn(KIND_ONCE, HANDLE_WATER_SPLASH, ANIM_WATER_SPLASH, DIR_RIGHT, at,
		Vector2.ZERO, Z_FRONT + _player_z_offset(p), p)


# --- Lectura por tick del estado de cada jugador -----------------------------

func _watch_players() -> void:
	for p: Player in _level.players:
		if not is_instance_valid(p):
			continue
		var pid := p.get_instance_id()
		# Capturado por el Anillo Gigante (#1937/#1938) o fuera de pantalla: sin
		# escudos ni estrellas nuevas, y sin conservar los pulsos pendientes.
		if not p.visible or _level.is_captured(p):
			_skid_pulse[pid] = false
			_invincible_ticks[pid] = 0
			_underwater_ticks[pid] = 0
			_boost_history.erase(pid)
			continue
		var prev_a: int = _prev_anim.get(pid, -1)
		var cur_a := PlayerAnimator.anim_for(p, prev_a)
		_prev_anim[pid] = cur_a
		var z_off := _player_z_offset(p)
		_record_boost_snapshot(p, pid, cur_a)
		_watch_boost_trail(p, pid)
		_watch_skid(p, pid, cur_a, z_off)
		_watch_spindash(p, z_off)
		_watch_shield(p, cur_a, z_off)
		_watch_invincibility(p, pid, z_off)
		_watch_underwater_bubbles(p, pid, z_off)


## Polvo de frenado (F9 G191 #1776-#1777).
func _watch_skid(p: Player, pid: int, cur_anim: int, z_off := 0) -> void:
	if cur_anim != PlayerAnimator.ANIM_SKID:
		_skid_pulse[pid] = false
		return
	var pulse := ((p.act_time * SKID_PULSE_MS_PER_TICK) / SKID_PULSE_DIV) % 2 == 0
	var prev_pulse: bool = _skid_pulse.get(pid, false)
	_skid_pulse[pid] = pulse
	if pulse and not prev_pulse:
		var at := Vector2i(p.pixel_x(), p.pixel_y()) + SKID_DUST_OFFSET
		var d := SKID_DIR_LEFT if p.facing_left else SKID_DIR_RIGHT
		var vel := SKID_DUST_VEL_LEFT if p.facing_left else SKID_DUST_VEL_RIGHT
		_spawn(KIND_ONCE, HANDLE_DUST, ANIM_DUST, d, at, vel, Z_BACK + z_off, p)


## Polvo del spindash (F9 G192 #1780-#1781, #1784-#1785).
## La Y se alinea con los pies de Sonic (height_radius + FLOOR_GAP - foot_line).
func _watch_spindash(p: Player, z_off := 0) -> void:
	if not p.spindash or p.dead or p.hurt or p.drowning:
		return
	var offset_x := SPINDASH_DUST_OFFSET_LEFT.x if p.facing_left else SPINDASH_DUST_OFFSET_RIGHT.x
	var dir := DIR_RIGHT if p.facing_left else DIR_LEFT
	var d := _direction(HANDLE_SPINDASH_DUST, ANIM_SPINDASH_DUST, dir)
	if d == null:
		return
	var y := p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP - PlayerAnimator.foot_line(d)
	_attach(p, &"spindash", HANDLE_SPINDASH_DUST, ANIM_SPINDASH_DUST, dir,
		Vector2i(p.pixel_x() + offset_x, y), Z_FRONT + z_off)


## Escudos alrededor de Sonic (F9 G116-G119 #991-#1034).
func _watch_shield(p: Player, cur_anim: int, z_off := 0) -> void:
	if p.dead or p.shield == PlayerHealth.SHIELD_NONE:
		return
	# #2299 (F10 #2236): con invencibilidad no se dibuja ninguno de los cuatro.
	if p.invincible:
		return
	var base := Vector2i(p.pixel_x(), p.pixel_y())
	var rolling_anim := cur_anim == PlayerAnimator.ANIM_ROLL
	match p.shield:
		PlayerHealth.SHIELD_NORMAL:
			_attach(p, &"shield", HANDLE_SHIELD_NORMAL, ANIM_SHIELD, DIR_RIGHT,
				base + SHIELD_NORMAL_OFFSET, Z_FRONT + z_off)
		PlayerHealth.SHIELD_FIRE:
			var off := SHIELD_FLAME_ROLL_OFFSET if rolling_anim else SHIELD_FLAME_OFFSET
			_attach(p, &"shield_back", HANDLE_SHIELD_FLAME_BACK, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_BACK + z_off)
			_attach(p, &"shield", HANDLE_SHIELD_FLAME_FRONT, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT + z_off)
		PlayerHealth.SHIELD_LIGHTNING:
			var off := SHIELD_MAGNETIC_ROLL_OFFSET if rolling_anim else SHIELD_MAGNETIC_OFFSET
			_attach(p, &"shield", HANDLE_SHIELD_MAGNETIC, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT + z_off)
		PlayerHealth.SHIELD_AQUA:
			var off := SHIELD_AQUATIC_ROLL_OFFSET if rolling_anim else SHIELD_AQUATIC_OFFSET
			_attach(p, &"shield", HANDLE_SHIELD_AQUATIC, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT + z_off)


## Estrellas de invencibilidad (F9 G149 #1201-#1203).
func _watch_invincibility(p: Player, pid: int, z_off := 0) -> void:
	if not p.invincible or p.dead:
		_invincible_ticks[pid] = 0
		return
	var t: int = _invincible_ticks.get(pid, 0) + 1
	_invincible_ticks[pid] = t
	if t % INVINCIBLE_STAR_INTERVAL_TICKS == 1:
		var at := Vector2i(p.pixel_x(), p.pixel_y()) + _star_jitter()
		_spawn(KIND_ONCE, HANDLE_INVINCIBLE_STAR, ANIM_INVINCIBLE_STAR, DIR_RIGHT, at, Vector2.ZERO, Z_FRONT + z_off, p)


## Burbujas del jugador bajo el agua (F9 G195 #1800, #1801; F10 G190 #1715, #1716).
func _watch_underwater_bubbles(p: Player, pid: int, z_off := 0) -> void:
	if not p.underwater or p.dead or p.drowning or p.shield == PlayerHealth.SHIELD_AQUA \
			or _level.water_level == null:
		_underwater_ticks[pid] = 0
		return
	var t: int = _underwater_ticks.get(pid, 0) + 1
	_underwater_ticks[pid] = t
	if t % BUBBLE_INTERVAL_A_TICKS == 0:
		_spawn_bubble(p, z_off)
	if t % BUBBLE_INTERVAL_B_TICKS == 0:
		_spawn_bubble(p, z_off)


func _spawn_bubble(p: Player, z_off: int) -> void:
	var at := Vector2i(p.pixel_x(), p.pixel_y()) + BUBBLE_OFFSET
	var speed := float(_rng.randi_range(0, BUBBLE_SPEED_SPREAD - 1) + BUBBLE_SPEED_BASE) * FUSION_SPEED_TO_PX
	var fx := _spawn(KIND_BUBBLE, HANDLE_BUBBLE_SMALL, ANIM_BUBBLE, DIR_RIGHT, at,
		Vector2(0.0, -speed), Z_FRONT + z_off, p)
	if fx != null:
		fx.base_x = fx.x
		fx.phase = 0
		fx.phase_step = _rng.randi_range(0, BUBBLE_PHASE_STEP_SPREAD - 1) + BUBBLE_PHASE_STEP_BASE
		fx.amp = float(_rng.randi_range(0, BUBBLE_AMP_SPREAD - 1) + BUBBLE_AMP_BASE)


## Guarda el cuadro y la posición actuales del jugador para la estela del boost (A44).
func _record_boost_snapshot(p: Player, pid: int, cur_anim: int) -> void:
	var snap := _capture_player_snapshot(p, cur_anim)
	if snap.is_empty():
		return
	var hist: Array = _boost_history.get(pid, [])
	hist.append(snap)
	var max_len := BOOST_TRAIL_DELAY_TICKS + 1
	if hist.size() > max_len:
		hist.pop_front()
	_boost_history[pid] = hist


## Lee la imagen, desfase, rotación y posición actual del sprite de Sonic sin modificarlo.
func _capture_player_snapshot(p: Player, cur_anim: int) -> Dictionary:
	var base := Vector2(p.pixel_x(), p.pixel_y())
	var animator := p.get_node_or_null("Animator") as PlayerAnimator
	if animator != null and animator.sprite != null and animator.sprite.texture != null and animator.anim == cur_anim:
		return {
			"pos": base + animator.sprite.position,
			"texture": animator.sprite.texture,
			"offset": animator.sprite.offset,
			"rotation": animator.sprite.rotation,
			"handle": animator.object_handle,
			"anim": animator.anim,
			"direction": animator.drawn_direction(),
		}
	var handle := animator.object_handle if animator != null else PlayerAnimator.SONIC_OBJECT_HANDLE
	var dir := PlayerAnimator.direction_for(p, cur_anim)
	var d := _direction(handle, cur_anim, dir)
	if d == null or d.frame_count() == 0:
		return {}
	var classic := animator.classic_rotation if animator != null else PlayerAnimator.CLASSIC_ROTATION_DEFAULT
	var rot_units := PlayerAnimator.rotation_angle_for(p, cur_anim, classic)
	var radians := rot_units * TAU / PlayerAnimator.ANGLE_FULL
	var foot := PlayerAnimator.foot_offset_for(p, cur_anim, d)
	var drop := 0.0
	if not classic and p.grounded and rot_units != 0:
		drop = PlayerAnimator.slope_drop_for(p, rot_units)
	var hs := d.hotspots[0]
	return {
		"pos": base + Vector2(0, foot + drop).rotated(radians).round(),
		"texture": d.textures[0],
		"offset": Vector2(-hs.x, -hs.y),
		"rotation": radians,
		"handle": handle,
		"anim": cur_anim,
		"direction": d.direction,
	}


## Estela cian detrás de Sonic mientras dura el boost (A44).
func _watch_boost_trail(p: Player, pid: int) -> void:
	if not p.chaos_dash_fired or p.dead or p.hurt or p.drowning:
		return
	var hist: Array = _boost_history.get(pid, [])
	if hist.is_empty():
		return
	var idx := maxi(0, hist.size() - 1 - BOOST_TRAIL_DELAY_TICKS)
	var snap: Dictionary = hist[idx]
	var fx: Fx = null
	for a: Fx in _attached:
		if a.owner_id == pid and a.tag == TAG_BOOST_TRAIL:
			fx = a
			break
	if fx == null:
		fx = Fx.new()
		fx.owner_id = pid
		fx.tag = TAG_BOOST_TRAIL
		fx.sprite = Sprite2D.new()
		fx.sprite.centered = false
		fx.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fx.sprite.z_index = Z_BACK + _player_z_offset(p)
		add_child(fx.sprite)
		_attached.append(fx)
	fx.handle = snap["handle"]
	fx.anim = snap["anim"]
	fx.direction = snap["direction"]
	fx.seen = _pass
	fx.age += 1
	fx.sprite.z_index = Z_BACK
	fx.sprite.texture = snap["texture"]
	fx.sprite.offset = snap["offset"]
	fx.sprite.rotation = snap["rotation"]
	fx.sprite.position = snap["pos"]
	fx.sprite.modulate = Color(BOOST_TRAIL_COLOR.r, BOOST_TRAIL_COLOR.g, BOOST_TRAIL_COLOR.b, BOOST_TRAIL_ALPHA)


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
	elif fx.kind == KIND_BUBBLE:
		if fx.age > 1:
			fx.y += fx.vy
			fx.phase = (fx.phase + fx.phase_step) % 360
			fx.x = fx.base_x + sin(deg_to_rad(float(fx.phase))) * fx.amp
		if _level.water_level == null or fx.y < float(_level.water_level.level_y + BUBBLE_SURFACE_MARGIN) \
				or fx.age > BUBBLE_MAX_LIFE:
			return false
		_show_frame(fx, steps)
		fx.sprite.position = Vector2(roundf(fx.x), roundf(fx.y))
		return true
	# #50 (F10 #52): 'Peel Out Boom' se destruye al salir del peel-out y de las
	# animaciones 2 y 29 (M != 199 y animación distinta de 2/29 en el original).
	if _is_boom(fx) and not _boom_stays(fx):
		return false
	if fx.age > 1:
		fx.x += fx.vx
		fx.y += fx.vy
	_show_frame(fx, steps)
	fx.sprite.position = Vector2(roundf(fx.x), roundf(fx.y))
	# #51 (F10 #53): el boom copia el ángulo de dibujo de Sonic en pendientes.
	if _is_boom(fx):
		fx.sprite.rotation = _boom_rotation(fx)
	return true


## true si el handle es 'Peel Out Boom' (F9 546, F10 1336).
static func _is_boom(fx: Fx) -> bool:
	return BOOM_HANDLES.values().has(fx.handle)


## #50: con M == 199 (carga de peel-out) o animación 2/29 el boom sigue vivo.
func _boom_stays(fx: Fx) -> bool:
	var p: Player = _connected.get(fx.owner_id)
	if not is_instance_valid(p):
		return true
	if p.peelout:
		return true
	var anim: int = _prev_anim.get(fx.owner_id, -1)
	return anim == PlayerAnimator.ANIM_RUN or anim == PlayerAnimator.ANIM_RUN_FAST


## Ángulo de dibujo de Sonic (unidades 0..255 de PlayerAnimator), en radianes.
func _boom_rotation(fx: Fx) -> float:
	var p: Player = _connected.get(fx.owner_id)
	if not is_instance_valid(p):
		return 0.0
	var animator := p.get_node_or_null("Animator") as PlayerAnimator
	var classic := PlayerAnimator.CLASSIC_ROTATION_DEFAULT
	if animator != null:
		classic = animator.classic_rotation
	var angle := PlayerAnimator.rotation_angle_for(p, _prev_anim.get(fx.owner_id, -1), classic)
	return angle * TAU / PlayerAnimator.ANGLE_FULL


# --- Sprites -----------------------------------------------------------------

## Imágenes avanzadas en ticks ticks (acumulador de PlayerAnimator, como
## LevelEffects).
static func _steps(d: PlayerAnimationData.Direction, ticks: int) -> int:
	return clampi(d.speed, 0, PlayerAnimator.SPEED_MAX) * ticks / PlayerAnimator.FRAME_STEP


func _direction(handle: int, anim: int, direction: int) -> PlayerAnimationData.Direction:
	var key := handle * DIRECTION_KEY_HANDLE_STRIDE + anim * DIRECTION_KEY_ANIM_STRIDE + direction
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
	apply_blend(fx.sprite, handle)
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
