class_name PlayerEffects
extends Node2D
## Efectos visuales del jugador (A36): sprites originales alrededor de Sonic.
## SOLO DIBUJO: lee el estado y las señales de cada Player sin escribir en ellos
## ni en el azar del nivel. La crea LevelObjectsView y la avanza desde su tick().
## Cada efecto temporal lleva su edad en ticks y se libera al terminar; el culling
## solo decide si se ve. Citas del frame 9; las del 10, en docs/DECISIONES.md.

const PhysicsC = preload("res://engine/physics_constants.gd")

## Termina al acabar su animación (frame_count * max(repeat, 1) pasos).
const KIND_ONCE := &"once"
## Burbuja bajo el agua: sube con vaivén sinusoidal hasta la superficie (#1816-#1818).
const KIND_BUBBLE := &"bubble"
## Chispa del escudo eléctrico (#945-#948): avanza en línea recta y se desvanece.
const KIND_LIGHTNING_STAR := &"lightning_star"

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
## 'Peel Out Boom' (F9 #720/#45: 546, anim 0, 6 imág. vel 50; F10 #646/#47: 1336,
## anim 0, 9 imág. vel 30; dir 0/16, repeat 1). 'Super Sonic 2' (PP1 G5 #90: 1060,
## anim 4, 7 imág. vel 50, repeat 1, dir 0/16). Mezcla aditiva; #50/#51 (PP1 #96)
## destruyen al salir y copian el ángulo. PP1 #95 no niega la condición (defecto):
## se usa _boom_stays para ambos.
const BOOM_HANDLES := {9: 546, 10: 1336}
const ANIM_BOOM := 0
const HANDLE_SUPER_BOOM := 1060
const ANIM_SUPER_BOOM := 4

## 'starl 4' (F9 G86 #722-#724; F10 G83 #648-#650): estela de destellos del
## chaos dash. Handle 903 en ambos actos (anim 0, 6 imágenes, vel 49, repeat 2).
## #723: X = X('Player') + (Random(32) - 16), Y = Y('Player') + (Random(32) - 16).
## #724: se destruye al terminar la animación 0.
const HANDLE_BOOST_STAR := 903
const ANIM_BOOST_STAR := 0

## Estela cian del boost (A44, A73; referencia: Sonic XG Time Attack).
## Tres copias del sprite actual de Sonic tintadas en cian y semitransparentes
## que lo siguen a distintos retrasos, detrás de Sonic (Z_BACK), en suelo, aire
## y bola, mientras dura la racha del boost (p.is_boosting()).
const TAG_BOOST_TRAIL := &"boost_trail"
# ESTIMADO: retraso en ticks y opacidad de cada clon de la estela, del más
# cercano al más lejano (docs/DECISIONES.md, A73).
const BOOST_TRAIL_CLONES: Array[Dictionary] = [
	{"delay": 2, "alpha": 0.65},
	{"delay": 4, "alpha": 0.42},
	{"delay": 6, "alpha": 0.20},
]
# ESTIMADO: tinte cian de la estela (docs/DECISIONES.md, A44).
const BOOST_TRAIL_COLOR := Color(0.2, 0.95, 1.0)

## Estrellas de Super Sonic (A468): las de The Doomsday (SuperStars), que aquí
## se quedan donde nacen en el nivel. La escena de la que salen sus imágenes la
## dice el proyecto: el motor no nombra zonas.
const SUPER_STARS_SCENE_SETTING := "sonicxg/super_stars/scene"
## Nacen solo corriendo a esta velocidad o más (subpx/tick; Sonic 2, Obj7E).
const SUPER_STARS_MIN_SPEED := 0x800
const SUPER_STARS_OFFSET := Vector2i(0, -6)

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
##   por tick en #1834, división entera: 16 * t), vel 4 (0.5 px/tick), dir al azar
##   entre direction(448) = {6, 7, 8} (der) o direction(224) = {5, 6, 7} (izq).
## - Peel-out (M == 199, CS.G > 40): F9 G3 #47-#48 (F10 G2 #49-#50), at (0, 16),
##   vel inicial 9 (1.125 px/tick, Bouncing Ball en el .mfa), dir al azar entre
##   direction(63488) = {11..15} (der) o direction(62) = {1..5} (izq).
## - Ambos nacen delante de Sonic (Z_FRONT + z_off) y con su Y trasladada desde
##   los pies de Fusion (14 px) a los del port (height_radius + FLOOR_GAP = 20).
## - El original no tiene polvo al aterrizar.
const HANDLE_DUST := 462
const ANIM_DUST := 4
## En el original (.mfa) los pies de Sonic están 14 px bajo su centro; en el port
## están en height_radius + PlayerAnimator.FLOOR_GAP (20 px de pie).
const FUSION_FOOT_OFFSET_Y := 14
## Fusion divide el círculo en 32 direcciones (11.25° por paso, 0 = derecha, antihorario).
const FUSION_DIR_COUNT := 32
const SKID_DUST_OFFSET := Vector2i(0, 13)
const SKID_DUST_DIRS_RIGHT: Array[int] = [6, 7, 8]
const SKID_DUST_DIRS_LEFT: Array[int] = [5, 6, 7]
const SKID_DUST_SPEED := 4
const PEELOUT_DUST_DIRS_RIGHT: Array[int] = [11, 12, 13, 14, 15]
const PEELOUT_DUST_DIRS_LEFT: Array[int] = [1, 2, 3, 4, 5]
const PEELOUT_DUST_SPEED := 9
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
## 50, bucle). El original usaba (X + 2, Y - 4), que era un defecto (sus 7
## imágenes ya tienen el centro en hotspot + (0, -2)); se centra en (0, 0) de
## pie y (0, 2) en bola, como el eléctrico. Delante (code=57). #2302
## (F10 #2239): semitransparente, alpha (128 - 75) / 128.
## #2299 (F10 #2236): con invencibilidad no se dibuja ninguno de los cuatro.
const HANDLE_SHIELD_NORMAL := 242
const SHIELD_NORMAL_OFFSET := Vector2i(0, 0)
const SHIELD_NORMAL_ROLL_OFFSET := Vector2i(0, 2)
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
## vel 40, bucle), delante (code=57). Los valores del original (#1030: (0, 0)
## de pie; #1031: (0, 5) en bola) eran un defecto: sus imágenes tienen el centro
## en hotspot + (0, -6), dejando fuera los pies de Sonic. Se centra en (0, 4)
## de pie y (0, 6) en bola, igual que el eléctrico y el azul. Oculto con
## invencibilidad (#1033).
const HANDLE_SHIELD_AQUATIC := 1012
const SHIELD_AQUATIC_OFFSET := Vector2i(0, 4)
const SHIELD_AQUATIC_ROLL_OFFSET := Vector2i(0, 6)
const ANIM_SHIELD := 0
## Impulso del escudo de fuego (F10 #931-#936): anim 1 en 'Shield_Flame_Front'
## (dir 0/16), 'Shield_Flame_Back' oculto hasta aterrizar o pasados 10 ticks
## con ysp <= 0.
const ANIM_SHIELD_FIRE_DASH := 1
const FIRE_DASH_MIN_TICKS := 10
## Caída del escudo de agua (F10 #961-#963): anim 1 en 'Shield_Aquatic'.
const ANIM_SHIELD_AQUA_DIVE := 1
## Chispas del doble salto del escudo eléctrico (F10 #945-#948):
## [object_handle, dirección de Fusion].
const LIGHTNING_STARS: Array = [
	[542, 28], # Lightning Star 1
	[362, 0],  # Lightning Star 2
	[301, 16], # Lightning Star 3
	[179, 20], # Lightning Star 4
]
const ANIM_LIGHTNING_STAR := 0
const LIGHTNING_STAR_SPEED := 2.5
const LIGHTNING_STAR_FADE_STEP := 3
const LIGHTNING_STAR_FADE_MAX := 128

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


## Handles que PlayerEffects puede dibujar en un acto, para EffectsPreload (A558).
static func preload_handles(frame_index: int) -> Array[int]:
	var handles: Array[int] = [int(BOOM_HANDLES.get(frame_index, BOOM_HANDLES[9])), HANDLE_SUPER_BOOM, HANDLE_BOOST_STAR, HANDLE_DUST, HANDLE_SPINDASH_DUST, HANDLE_SHIELD_NORMAL, HANDLE_SHIELD_FLAME_BACK, HANDLE_SHIELD_FLAME_FRONT, HANDLE_SHIELD_MAGNETIC, HANDLE_SHIELD_AQUATIC, HANDLE_INVINCIBLE_STAR, HANDLE_WATER_SPLASH, HANDLE_BUBBLE_SMALL, HANDLE_BUBBLE_LARGE]
	for spec: Array in LIGHTNING_STARS: handles.append(int(spec[0]))
	return handles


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
	## Para efectos acoplados al jugador (spindash, escudos, estela): etiqueta, índice y pasada.
	var tag: StringName = &""
	var slot := 0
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
## Ticks transcurridos del impulso de fuego por jugador (F10 #931-#936).
var _fire_dash_ticks := {}
## Dirección de dibujo (0 der, 16 izq) del impulso de fuego por jugador.
var _fire_dash_dir := {}
## Historial reciente de pose/posición por jugador para la estela cian del boost (A44).
var _boost_history := {}
## SuperStars de cada Super Sonic y ticks que lleva su estrella.
var _super_stars := {}
var _super_star_ticks := {}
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


## Clones activos de la estela cian de un jugador, del más cercano al más lejano (para pruebas).
func boost_trail_of(p: Player) -> Array:
	var pid := p.get_instance_id()
	var clones: Array = []
	for fx: Fx in _attached:
		if fx.owner_id == pid and fx.tag == TAG_BOOST_TRAIL:
			clones.append(fx)
	clones.sort_custom(func(a: Fx, b: Fx) -> bool: return a.slot < b.slot)
	return clones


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
		_fire_dash_ticks.erase(pid)
		_fire_dash_dir.erase(pid)
		_boost_history.erase(pid)
		_super_star_ticks.erase(pid)
		if _super_stars.has(pid):
			(_super_stars[pid] as SuperStars).free()
			_super_stars.erase(pid)


## Estrella de Super Sonic del jugador, o null si nunca la necesitó.
func super_stars_of(p: Player) -> SuperStars:
	return _super_stars.get(p.get_instance_id())


## Reparto aleatorio de #723 y #1202: Random(SPREAD) + OFFSET en cada eje.
func _star_jitter() -> Vector2i:
	var low := PhysicsC.CHAOS_DASH_STAR_OFFSET
	var high := low + PhysicsC.CHAOS_DASH_STAR_SPREAD - 1
	return Vector2i(_rng.randi_range(low, high), _rng.randi_range(low, high))


## Elige una dirección de Fusion (0..31) al azar de `dirs` con `_rng` y devuelve
## la dirección elegida y su vector de velocidad en px/tick (0 = derecha,
## 11.25° por paso en sentido antihorario, Y de pantalla hacia abajo).
func _pick_fusion_motion(dirs: Array[int], fusion_speed: int) -> Dictionary:
	var dir: int = dirs[_rng.randi_range(0, dirs.size() - 1)]
	var rad := float(dir) * (TAU / float(FUSION_DIR_COUNT))
	var speed := float(fusion_speed) * FUSION_SPEED_TO_PX
	return {
		"dir": dir,
		"vel": Vector2(cos(rad) * speed, -sin(rad) * speed),
	}


# ESTIMADO: Effects_Dust01 (462) solo tiene direcciones pares (0, 2, ..., 30);
# para una dirección impar se usa la par más cercana (en empate, la menor).
static func _dust_sprite_dir(dir: int) -> int:
	return dir - (dir % 2)


## Traslada un offset del original (referido al centro de Sonic en Fusion, con
## pies a FUSION_FOOT_OFFSET_Y = 14 px) a la posición de los pies en el port.
static func _foot_relative_pos(p: Player, fusion_offset: Vector2i) -> Vector2i:
	var y := p.pixel_y() + p.height_radius + PlayerAnimator.FLOOR_GAP \
		+ (fusion_offset.y - FUSION_FOOT_OFFSET_Y)
	return Vector2i(p.pixel_x() + fusion_offset.x, y)


func _player_z_offset(p: Player) -> int:
	return PlayerAnimator.CORKSCREW_BEHIND_Z if PlayerAnimator.is_behind_corkscrew(p) else 0


func _on_player_effect(effect_name: String, offset: Vector2i, facing_left: bool, p: Player) -> void:
	if not is_instance_valid(p):
		return
	var base := Vector2i(p.pixel_x(), p.pixel_y()) + offset
	var dir := DIR_LEFT if facing_left else DIR_RIGHT
	var z := Z_FRONT + _player_z_offset(p)
	if effect_name == PhysicsC.PEELOUT_BOOM_EFFECT:
		var spec := boom_spec_for(p, _level.frame_index)
		_spawn(KIND_ONCE, int(spec["handle"]), int(spec["anim"]), dir, base, Vector2.ZERO, z, p)
	elif effect_name == PhysicsC.CHAOS_DASH_STAR_EFFECT:
		_spawn(KIND_ONCE, HANDLE_BOOST_STAR, ANIM_BOOST_STAR, DIR_RIGHT, base + _star_jitter(),
			Vector2.ZERO, z, p)
	elif effect_name == PhysicsC.PEELOUT_DUST_EFFECT:
		var dirs := PEELOUT_DUST_DIRS_LEFT if facing_left else PEELOUT_DUST_DIRS_RIGHT
		var motion := _pick_fusion_motion(dirs, PEELOUT_DUST_SPEED)
		_spawn(KIND_ONCE, HANDLE_DUST, ANIM_DUST, _dust_sprite_dir(motion["dir"]),
			_foot_relative_pos(p, offset), motion["vel"], z, p)
	elif effect_name == PlayerShieldMoves.FIRE_EFFECT:
		if _powerups_hidden(p):
			return
		var pid := p.get_instance_id()
		_fire_dash_ticks[pid] = 0
		_fire_dash_dir[pid] = dir
	elif effect_name == PlayerShieldMoves.LIGHTNING_EFFECT:
		if _powerups_hidden(p):
			return
		_spawn_lightning_stars(p, z)


## 4 chispas del doble salto del escudo eléctrico (F10 #945-#948).
func _spawn_lightning_stars(p: Player, z: int) -> void:
	var at := Vector2i(p.pixel_x(), p.pixel_y())
	for spec: Array in LIGHTNING_STARS:
		var handle: int = spec[0]
		var fdir: int = spec[1]
		var rad := float(fdir) * (TAU / float(FUSION_DIR_COUNT))
		var vel := Vector2(cos(rad) * LIGHTNING_STAR_SPEED, -sin(rad) * LIGHTNING_STAR_SPEED)
		_spawn(KIND_LIGHTNING_STAR, handle, ANIM_LIGHTNING_STAR, DIR_RIGHT, at, vel, z, p)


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
			_watch_super_stars(p, pid, false)
			continue
		var prev_a: int = _prev_anim.get(pid, -1)
		var cur_a := PlayerAnimator.anim_for(p, prev_a)
		_prev_anim[pid] = cur_a
		var z_off := _player_z_offset(p)
		# En Super is_boosting() es true, pero no lleva la estela cian: lleva
		# sus estrellas.
		if p.super_form.active:
			_boost_history.erase(pid)
		else:
			_record_boost_snapshot(p, pid, cur_a)
			_watch_boost_trail(p, pid, z_off)
		_watch_super_stars(p, pid, true, z_off)
		_watch_skid(p, pid, cur_a, z_off)
		_watch_spindash(p, z_off)
		_watch_shield(p, cur_a, z_off)
		_watch_invincibility(p, pid, z_off)
		_watch_underwater_bubbles(p, pid, z_off)


## Estrella de Super Sonic (opción SUPER STARS): un ciclo empezado corriendo
## termina aunque frene.
func _watch_super_stars(p: Player, pid: int, shown: bool, z_off := 0) -> void:
	var on := shown and p.character_id == PhysicsC.CHARACTER_SONIC and not p.dead \
			and SuperSkin.is_drawn(p) and UserSettings.is_super_stars_enabled()
	var ticks: int = _super_star_ticks.get(pid, 0)
	var age := ticks % SuperStars.CYCLE_TICKS
	var speed := absi(p.gsp) if p.grounded else absi(p.xsp)
	on = on and (age != 0 or speed >= SUPER_STARS_MIN_SPEED)
	var stars: SuperStars = _super_stars.get(pid)
	if stars == null:
		if not on:
			return
		stars = SuperStars.new()
		add_child(stars)
		if not stars.setup(str(ProjectSettings.get_setting(SUPER_STARS_SCENE_SETTING, ""))):
			push_error("PlayerEffects: sin imágenes para las estrellas de Super")
		_super_stars[pid] = stars
	_super_star_ticks[pid] = ticks + 1 if on else 0
	stars.z_index = z_off
	# SuperStars la aleja hacia la izquierda (The Doomsday avanza así); en un
	# nivel se deshace para que quede donde nació, corra hacia donde corra.
	stars.position = Vector2(SuperStars.DRIFT_PX_PER_TICK * age, 0.0)
	stars.tick(Vector2(Vector2i(p.pixel_x(), p.pixel_y()) + SUPER_STARS_OFFSET), on)


## Polvo de frenado (F9 G191 #1776-#1777).
func _watch_skid(p: Player, pid: int, cur_anim: int, z_off := 0) -> void:
	if cur_anim != PlayerAnimator.ANIM_SKID:
		_skid_pulse[pid] = false
		return
	var pulse := ((p.act_time * SKID_PULSE_MS_PER_TICK) / SKID_PULSE_DIV) % 2 == 0
	var prev_pulse: bool = _skid_pulse.get(pid, false)
	_skid_pulse[pid] = pulse
	if pulse and not prev_pulse:
		var dirs := SKID_DUST_DIRS_LEFT if p.facing_left else SKID_DUST_DIRS_RIGHT
		var motion := _pick_fusion_motion(dirs, SKID_DUST_SPEED)
		_spawn(KIND_ONCE, HANDLE_DUST, ANIM_DUST, _dust_sprite_dir(motion["dir"]),
			_foot_relative_pos(p, SKID_DUST_OFFSET), motion["vel"], Z_FRONT + z_off, p)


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


## Escudos/habilidades ocultos en Super (A525) o con invencibilidad (#2299).
static func _powerups_hidden(p: Player) -> bool:
	return p.super_form.active or p.invincible

## Escudos alrededor de Sonic (F9 G116-G119 #991-#1034; habilidades F10 #931-#963).
func _watch_shield(p: Player, cur_anim: int, z_off := 0) -> void:
	var pid := p.get_instance_id()
	if p.dead or p.shield != PlayerHealth.SHIELD_FIRE or p.grounded or _powerups_hidden(p):
		_fire_dash_ticks.erase(pid)
		_fire_dash_dir.erase(pid)
	elif _fire_dash_ticks.has(pid):
		var t: int = _fire_dash_ticks[pid] + 1
		_fire_dash_ticks[pid] = t
		if t > FIRE_DASH_MIN_TICKS and p.ysp <= 0:
			_fire_dash_ticks.erase(pid)
			_fire_dash_dir.erase(pid)
	if p.dead or p.shield == PlayerHealth.SHIELD_NONE or _powerups_hidden(p):
		return
	var base := Vector2i(p.pixel_x(), p.pixel_y())
	var rolling_anim := cur_anim == PlayerAnimator.ANIM_ROLL
	match p.shield:
		PlayerHealth.SHIELD_NORMAL:
			var off := SHIELD_NORMAL_ROLL_OFFSET if rolling_anim else SHIELD_NORMAL_OFFSET
			_attach(p, &"shield", HANDLE_SHIELD_NORMAL, ANIM_SHIELD, DIR_RIGHT,
				base + off, Z_FRONT + z_off)
		PlayerHealth.SHIELD_FIRE:
			var off := SHIELD_FLAME_ROLL_OFFSET if rolling_anim else SHIELD_FLAME_OFFSET
			if _fire_dash_ticks.has(pid):
				var dash_dir: int = _fire_dash_dir.get(pid, DIR_RIGHT)
				_attach(p, &"shield", HANDLE_SHIELD_FLAME_FRONT, ANIM_SHIELD_FIRE_DASH, dash_dir,
					base + off, Z_FRONT + z_off)
			else:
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
			var aqua_anim := ANIM_SHIELD_AQUA_DIVE if p.shield_move == PlayerShieldMoves.Move.BUBBLE else ANIM_SHIELD
			_attach(p, &"shield", HANDLE_SHIELD_AQUATIC, aqua_anim, DIR_RIGHT,
				base + off, Z_FRONT + z_off)


## Estrellas de invencibilidad (F9 G149 #1201-#1203) y brillo de la forma
## Super (evento #2324, A525). Una sola cadencia si coinciden ambas.
func _watch_invincibility(p: Player, pid: int, z_off := 0) -> void:
	if not (p.invincible or SuperSkin.is_drawn(p)) or p.dead:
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


static func _boost_trail_max_delay() -> int:
	var m := 0
	for spec: Dictionary in BOOST_TRAIL_CLONES:
		m = maxi(m, int(spec["delay"]))
	return m


## Guarda el cuadro y la posición actuales del jugador para la estela del boost (A44, A73).
func _record_boost_snapshot(p: Player, pid: int, cur_anim: int) -> void:
	var snap := _capture_player_snapshot(p, cur_anim)
	if snap.is_empty():
		return
	var hist: Array = _boost_history.get(pid, [])
	hist.append(snap)
	var max_len := _boost_trail_max_delay() + 1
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
	var handle := animator.object_handle if animator != null else PlayerArt.handle_for(p.character_id)
	var dir := PlayerAnimator.direction_for(p, cur_anim)
	var d := _direction(handle, PlayerArt.skin_for(p.character_id).body_anim(cur_anim), dir)
	if d == null or d.frame_count() == 0:
		return {}
	var classic := animator.classic_rotation if animator != null else PlayerAnimator.CLASSIC_ROTATION_DEFAULT
	var rot_units: int
	if classic and animator != null:
		# En clásico el ángulo depende del sector anterior: usa el ya calculado.
		rot_units = animator.rotation_angle
	else:
		rot_units = PlayerAnimator.rotation_angle_for(p, cur_anim, classic)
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


## Estela cian detrás de Sonic mientras dura el boost (A44, A73).
## Recorre los clones del más lejano al más cercano para que el más cercano
## quede encima en el árbol de nodos (mismo z_index = Z_BACK + z_off).
func _watch_boost_trail(p: Player, pid: int, z_off := 0) -> void:
	if not p.is_boosting():
		return
	var hist: Array = _boost_history.get(pid, [])
	if hist.is_empty():
		return
	var z := Z_BACK + z_off
	for slot in range(BOOST_TRAIL_CLONES.size() - 1, -1, -1):
		var spec: Dictionary = BOOST_TRAIL_CLONES[slot]
		var idx := hist.size() - 1 - int(spec["delay"])
		if idx < 0:
			continue
		var snap: Dictionary = hist[idx]
		var fx: Fx = null
		for a: Fx in _attached:
			if a.owner_id == pid and a.tag == TAG_BOOST_TRAIL and a.slot == slot:
				fx = a
				break
		if fx == null:
			fx = Fx.new()
			fx.owner_id = pid
			fx.tag = TAG_BOOST_TRAIL
			fx.slot = slot
			fx.sprite = Sprite2D.new()
			fx.sprite.centered = false
			fx.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(fx.sprite)
			_attached.append(fx)
		fx.handle = snap["handle"]
		fx.anim = snap["anim"]
		fx.direction = snap["direction"]
		fx.seen = _pass
		fx.age += 1
		fx.sprite.z_index = z
		move_child(fx.sprite, get_child_count() - 1)
		fx.sprite.texture = snap["texture"]
		fx.sprite.offset = snap["offset"]
		fx.sprite.rotation = snap["rotation"]
		fx.sprite.position = snap["pos"]
		fx.sprite.modulate = Color(BOOST_TRAIL_COLOR.r, BOOST_TRAIL_COLOR.g, BOOST_TRAIL_COLOR.b, float(spec["alpha"]))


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
	elif fx.kind == KIND_LIGHTNING_STAR:
		if fx.age > 1:
			fx.x += fx.vx
			fx.y += fx.vy
		var transp := (fx.age - 1) * LIGHTNING_STAR_FADE_STEP
		if transp > LIGHTNING_STAR_FADE_MAX:
			return false
		_show_frame(fx, steps)
		fx.sprite.position = Vector2(roundf(fx.x), roundf(fx.y))
		fx.sprite.modulate.a = clampf(
			float(LIGHTNING_STAR_FADE_MAX - transp) / float(LIGHTNING_STAR_FADE_MAX), 0.0, 1.0)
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


## Handle y animación de la silueta del Peel Out / boost según jugador y acto.
static func boom_spec_for(p: Player, frame_index: int) -> Dictionary:
	if p != null and p.character_id == PhysicsC.CHARACTER_SONIC and SuperSkin.is_drawn(p):
		return {"handle": HANDLE_SUPER_BOOM, "anim": ANIM_SUPER_BOOM}
	return {"handle": int(BOOM_HANDLES.get(frame_index, BOOM_HANDLES[9])), "anim": ANIM_BOOM}


## true si el handle es 'Peel Out Boom' (546, 1336) o 'Super Sonic 2' (1060).
static func _is_boom(fx: Fx) -> bool:
	return fx.handle == HANDLE_SUPER_BOOM or BOOM_HANDLES.values().has(fx.handle)


## #50: con M == 199 (carga de peel-out) o animación 2/29 el boom sigue vivo.
func _boom_stays(fx: Fx) -> bool:
	var p: Player = _connected.get(fx.owner_id)
	if not is_instance_valid(p):
		return true
	if p.character.pose() == CharacterMoves.Pose.PEELOUT_CHARGE:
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
	var angle: int
	if classic and animator != null:
		# En clásico el ángulo depende del sector anterior: usa el ya calculado.
		angle = animator.rotation_angle
	else:
		angle = PlayerAnimator.rotation_angle_for(p, _prev_anim.get(fx.owner_id, -1), classic)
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
	BlendTable.apply_blend(fx.sprite, handle)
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
