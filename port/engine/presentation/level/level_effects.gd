extends Node2D
## Efectos de objetos del nivel (A28): lo que los eventos del original crean
## encima de los objetos que dibuja LevelObjectsView.
##
## SOLO DIBUJO: se entera por las señales y el estado que ya exponen los objetos
## y nunca escribe en ellos. La crea LevelObjectsView como hija suya y la avanza
## desde su tick(), una vez por tick del nivel.
##
## Cada efecto lleva su propia edad en ticks (1 en el primer tick en que se ve,
## como un objeto de Fusion creado antes de su grupo), así que termina aunque
## esté fuera de la vista. El culling solo decide si se muestra. Un efecto
## terminado se libera en el acto: no quedan nodos huérfanos.
##
## Lo que el motor ya simula (destellos, restos) no tiene edad propia: se refleja
## mientras siga en su lista.
##
## Los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd). Citas del frame 9; las del 10, en DECISIONES.md (A28).

## Solo para leer la vida de los destellos del letrero y los números de
## personaje.
const PhysicsC = preload("res://engine/physics_constants.gd")

## Termina al acabar su animación.
const KIND_ONCE := &"once"
## badnikkillpoints (G229 #2252-#2263).
const KIND_POINTS := &"points"
## MonitorIcon_* (G141-G156).
const KIND_ICON := &"icon"
## Pedazo visible de badnik/explosión: 'Explosion 2' (G220 #2143, #2145, #2146, #2149).
const KIND_DEBRIS := &"debris"
## Emisor oculto de estela de explosión: 'starl 3' (G220 #2143, #2144, #2146-#2148).
const KIND_DEBRIS_EMITTER := &"debris_emitter"

## Trozo de plataforma rota: salta, cae y gira.
const KIND_CHUNK := &"chunk"

# --- Monitor roto ------------------------------------------------------------
## 'Effects_Explosion02' en (16, 16) del monitor: #1107, #1108 y siguientes.
const HANDLE_MONITOR_EXPLOSION := 456
const MONITOR_EXPLOSION_AT := Vector2i(16, 16)
## content del monitor -> MonitorIcon_* que crean sus eventos (at 0,0).
const ICON_HANDLES := {
	"10rings": 419, "1up": 452, "invincibility": 433, "speed_sneakers": 440,
	"shield": 387, "flame_shield": 290, "lightning_shield": 410, "aqua_shield": 422,
	"eggman": 435, "spring_yellow": 1004, "spring_red": 1071, "super_form": 442,
	"feather": 1064,
}
## #1168 suma 1 a A cada tick y #1170, #1174, #1178... suben 1 px con A < 32.
const ICON_RISE_TICKS := 31
## Tick en el que se destruye: A == 64 (#1179, #1183...); los de resorte, A == 40
## (#1171, #1175).
const ICON_LIFE := 64
const ICON_LIFE_SPRING := 40
const ICON_SPRING_CONTENTS := ["spring_yellow", "spring_red"]
## Animación de MonitorIcon_1up por personaje (Player_MovementValues A: Sonic,
## Tails, Knuckles) con Player_Others A == 0: #2319, #2320 y #2321. Las 5, 5 y 6
## de #2316-#2318 son las de la forma súper (A == 1, #913), sin portar.
const ICON_1UP_ANIMS := [0, 0, 1]

# --- Badnik destruido --------------------------------------------------------
## 'Effects_Explosion01': Create en #1658 / #1660 / #1661 / #1663 (Mantis),
## #1682-#1688 (Butterfly), #1287 / #1288 (Buzzbomber), #2193 (mecha del
## Asteron; F10 #2120)... Su única animación es la 4 (desaparición): Fusion
## destruye el objeto al acabarla.
const HANDLE_EXPLOSION := 424
const ANIM_EXPLOSION := 4
## Pedazos de explosión (F9 G220 #2143-#2149; F10 G216 #2070-#2076):
## Al aparecer 'Effects_Explosion01' (cuadro 0..1, #2143) se crean 3 'Explosion 2'
## (922, animaciones 0..2) y 3 'starl 3' (1047, ocultos con code=26 en #2146).
## Cada 'starl 3' crea 'Explosion' (913, anim 4, mezcla ADD) cada 100 ms (6 ticks)
## si está dentro de +-200 X y +-140 Y del jugador (#2147).
const HANDLE_DEBRIS := 922
const HANDLE_DEBRIS_EMITTER := 1047
const ANIM_DEBRIS_EMITTER := 0
const HANDLE_TRAIL_EXPLOSION := 913
const ANIM_TRAIL_EXPLOSION := 4
const DEBRIS_COUNT := 3
const DEBRIS_ANIMS := 3
## #2145: Bouncing Ball vel = Random(15) + 5; AltVal A = -(Random(20) + 25).
const DEBRIS_SPEED_BASE := 5
const DEBRIS_SPEED_SPREAD := 15
const DEBRIS_VY_BASE := 25
const DEBRIS_VY_SPREAD := 20
## #2144: Bouncing Ball vel = Random(20) + 2; AltVal A = -(Random(20) + Random(20) + 5).
const EMITTER_SPEED_BASE := 2
const EMITTER_SPEED_SPREAD := 20
const EMITTER_VY_BASE := 5
const EMITTER_VY_SPREAD := 20
## Velocidad Bouncing Ball de Fusion (code=6): 1/8 px por tick.
const FUSION_SPEED_TO_PX := 0.125
## #2146: cada tick A += 1 y Y += int(A / 4).
const DEBRIS_VY_DIV := 4
## #2147: every 100 ms (6 ticks a 60 Hz) dentro de +-200 X, +-140 Y del jugador.
const DEBRIS_TRAIL_INTERVAL_TICKS := 6
const DEBRIS_TRAIL_RANGE_X := 200
const DEBRIS_TRAIL_RANGE_Y := 140
## #2148 / #2149: se destruye al pasar Storyboard.expr_5 + 15 (fondo de vista + 15).
const DEBRIS_BOTTOM_MARGIN := 15
const DEBRIS_FALLBACK_VIEW_H := 240
## Tope de seguridad para que nunca queden restos sin liberar si la cámara no baja.
const DEBRIS_MAX_LIFE := 300
## Semilla propia solo para el dibujo de pedazos (nunca toca level.next_random()).
const VISUAL_RNG_SEED := 0x584748
## 'badnikkillpoints': solo lo crean la Mantis (#1658, #1660-#1663; F10 #1573,
## #1575-#1578), la Butterfly (#1682, #1684-#1688; F10 #1597, #1599-#1603) y el
## Shooter bot (#1715, #1717-#1719; F10 #1630, #1632-#1634).
const HANDLE_POINTS := 1069
## Zuy (2026-12-07): true = todo badnik destruido con puntos los muestra, por
## coherencia (corrección de un defecto del original, regla 11b). false = como el original.
const POINTS_ON_EVERY_BADNIK := true
## Animación (= AltVal B, #2253 / #2254) -> puntos que suma (#2255-#2260).
const POINTS_BY_ANIM := [100, 200, 500, 1000, 10000]
## #2252: sube 1 px por tick mientras A < 32.
const POINTS_RISE_TICKS := 32
## #2261 / #2263: pasado D > 16 (desde el tick 49), la semitransparencia C sube
## 8 por tick; #2262 lo destruye al llegar a 128 (tick 64).
const POINTS_FADE_FROM := 49
const POINTS_FADE_STEP := 8
const POINTS_FADE_MAX := 128


# --- Anillo gigante ----------------------------------------------------------
## Al destruirse 'Active 28' (#1936, #1937, #1943) Fusion pone su animación de
## desaparición (la 4) y lo quita al acabarla.
const ANIM_RING_VANISH := 4
## 'sparklegold' (G9 #161-#163; F10 G6 #95-#97): frame del nivel -> handle. El
## estado (posición y edad) es GiantRing.sparkles.
const SPARKLEGOLD_HANDLES := {9: 1084, 10: 1332}

# --- Letrero del fin de acto -------------------------------------------------
## 'Active 42' (#2055-#2057): estado en Signpost.sparkles (posición y life).
const HANDLE_SIGN_SPARKLE := 1116


# --- Restos de las Knux Rocks ------------------------------------------------
## 'Knux Rocks 2' (#2161-#2166): estado en KnuxRock.chunks; #2165 le pone el
## ángulo C (en grados, sentido antihorario de Fusion).
const HANDLE_ROCK_CHUNK := 872

# --- Plataforma de piedra y pasto rota ---------------------------------------
## Trozos que crea #2153 (F10 #2080): frame del nivel -> [piedra, pasto]
## ('bossexplod3' y 'bossexplod1'; 'Platform Fragment 1' y '2').
const CHUNK_HANDLES := {9: [1046, 1066], 10: [1161, 1340]}
## [0 piedra / 1 pasto, desplazamiento desde el hotspot de la plataforma].
const CHUNKS := [[0, Vector2i(1, 18)], [0, Vector2i(-13, 3)], [0, Vector2i(17, 5)],
	[1, Vector2i(-14, -15)], [1, Vector2i(16, -17)]]
## #174 (F10 #110): a un lado u otro con velocidad 2 + Random(7).
const CHUNK_SPEED_BASE := 2
const CHUNK_SPEED_SPREAD := 7
## #175-#177: B = -2 - Random(4) px por tick, y B += 0,2 cada tick.
const CHUNK_RISE_BASE := 2
const CHUNK_RISE_SPREAD := 4
const CHUNK_GRAVITY := 0.2
## #168 / #180: ángulo inicial Random(360) y +3 grados por tick.
const CHUNK_SPIN_DEG := 3
## #178: se destruye al pasar el fondo de la vista + 50.
const CHUNK_BOTTOM_MARGIN := 50
## Acto 1 #214-#217, Acto 2 #253-#255 (cualificador 52): trozos de hielo.
## B = -3 - Random(8) px por tick, B += 0,2 cada tick, velocidad 2 + Random(7),
## sin giro; se destruye al pasar el fondo de la vista + 50.
const ICE_CHUNK_RISE_BASE := 3
const ICE_CHUNK_RISE_SPREAD := 8

# --- Efectos que piden los jefes y las escenas -------------------------------
## effect_requested: nombre del objeto de Fusion -> [handle, anim] o
## [handle, anim, with_debris] o [handle, anim, with_debris, KIND_CHUNK].
const EVENT_EFFECTS := {"Effects_Explosion01": [424, 4],
	"Effects_Explosion01_no_debris": [424, 4, false], "Boss Explosion": [645, 0],
	"crabexplode1": [1074, 0], "crabexplode 2": [1643, 0],
	"freezeblockbreak1": [1513, 0, false, KIND_CHUNK], "freezeblockbreak2": [1455, 0, false, KIND_CHUNK],
	"freezeblockbreak3": [1484, 0, false, KIND_CHUNK], "freezeblockbreak4": [1522, 0, false, KIND_CHUNK]}
## 'Boss Destroy' (#2024 / #141): actos que tienen el destello blanco sobre la
## vista. Entra y sale desvanecéndose; véase BossFlash.
const BOSS_FLASH_HANDLES := {9: 900, 10: 1176, 11: 1176, 12: 1574, 13: 1176, 14: 1176}
## Capa del destello del jefe y del destello de escudo.
const BOSS_FLASH_Z := 50
## Amplitud en px de la sacudida (AltVal M, #2150-#2158 y #83).
# ESTIMADO: el valor de M se toma como duración en ticks, como en los jefes.
const SHAKE_PX := 3
# --- Rueda de Rotate Block (G208 #1907-#1910) --------------------------------
## [handle, radio] de Active 7, Active 6 y Active 4 (#1909); #1908 crea 4 de
## cada uno (PhysicsC.ROTATE_ARMS); el giro es de RotateWheel.
const WHEEL_SPOKES := [[273, 32], [264, 48], [253, PhysicsC.ROTATE_HANG_RADIUS]]
## 'Rotate Block': #2207 (background == 0) animación 0; #2208 animación 1.
const HANDLE_ROTATE_BLOCK := 1022
## Capa Middle (z -2) para las piezas de la rueda: F9 #1908 y #1909 dan code=58
## (enviar al fondo de su capa) a 'Active 4', 'Active 6', 'Active 7' y 'Rotate
## Block'. El Rotate Block está en la capa 1 (Middle, z -2) y Sonic en z 0: así
## la rueda queda delante del decorado Middle y detrás de Sonic, sus escudos y
## sus efectos.
const WHEEL_Z := -2

## Fusion: dirección 0 = derecha, 16 = izquierda.
const DIR_RIGHT := 0
const DIR_LEFT := 16


## Un efecto o un elemento reflejado, con su sprite.
class Fx:
	extends RefCounted
	var sprite: Sprite2D = null
	var kind: StringName = KIND_ONCE
	var handle := -1
	var data: PlayerAnimationData.Direction = null
	## Posición del hotspot al crearse.
	var x := 0
	var y := 0
	## Posición y movimiento para pedazos de explosión (G220 #2144-#2146).
	var xf := 0.0
	var yf := 0.0
	var vx := 0.0
	var vy_a := 0
	## Velocidad vertical (px por tick), ángulo (grados) y si gira el trozo.
	var vy := 0.0
	var angle := 0
	var spin := true
	## Ticks vividos (1 en el primero).
	var age := 0
	## Edad a la que se destruye (iconos).
	var life := 0
	## Reflejados: elemento del motor al que siguen y última pasada que lo vio.
	var item: Variant = null
	var seen := 0


var _level: Level = null
## Callable(LevelObject) -> Vector2i: hotspot de un objeto del motor.
var _hotspot_of := Callable()
## Callable(int id) -> int: object_handle del layout (-1 si no está).
var _handle_of := Callable()
## Callable(int image_id, Texture2D fallback) -> Texture2D: textura final.
var _texture_of := Callable()
## Callable(int handle) -> PlayerAnimationData: caché compartida con LevelObjectsView.
var _data_of := Callable()
## Sprites que copian un elemento vivo del motor (destellos y restos).
var _mirrors: Array = []
var _pass := 0
## instance_id del anillo gigante -> si estaba puesto la última vez.
var _ring_active := {}
## Efectos con edad propia, en orden de creación.
var _timed: Array = []
## Clave de _direction() -> Direction (o null).
var _cache := {}
## instance_id del monitor -> si ya estaba roto la última vez.
var _broken := {}
## Generador propio solo para dibujo (nunca toca level.next_random()).
var _rng := RandomNumberGenerator.new()
## Destello del jefe (solo dibujo): BossFlash lleva su edad y su alfa.
var _flash := BossFlash.new()
## Rectángulo blanco del destello del jefe (solo existe mientras dura).
var _flash_rect: ColorRect = null
## Destello de escudo ('Shield Flash', F10 #949-#953): reutiliza BossFlash.
var _shield_flash := BossFlash.new()
## Rectángulo blanco del destello de escudo (solo existe mientras dura).
var _shield_rect: ColorRect = null
## Jugadores conectados a effect_requested: instance_id -> Player.
var _connected_players := {}
## Ticks que le quedan a la sacudida de las escenas de zona (solo dibujo).
var _shake_ticks := 0
## Precarga repartida de efectos (A508) detrás de la tarjeta de acto.
var _preload_handles: Array[int] = []
var _preload_frame_paths: Array[String] = []
var _preload_frame_index := 0
var _preload_handle_index := 0
var _preload_textures: Array[Texture2D] = []


func setup(level: Level, hotspot_of: Callable, handle_of: Callable,
		texture_of := Callable(), data_of := Callable()) -> void:
	_level = level
	_hotspot_of = hotspot_of
	_handle_of = handle_of
	_texture_of = texture_of
	_data_of = data_of
	_rng.seed = VISUAL_RNG_SEED
	_connected_players.clear()
	_connect_signals()
	# Un destello del jefe o de escudo del nivel anterior no sobrevive al reinicio.
	_flash.reset()
	_free_flash_rect(_flash_rect)
	_flash_rect = null
	_shield_flash.reset()
	_free_flash_rect(_shield_rect)
	_shield_rect = null
	_shake_ticks = 0
	if level.camera != null:
		level.camera.offset = Vector2.ZERO
	# Lo que ya estaba roto o quitado al montar la vista no tiene efecto.
	for m: Monitor in level.monitors:
		_broken[m.get_instance_id()] = m.broken
	for r: GiantRing in level.giant_rings:
		_ring_active[r.get_instance_id()] = r.active


## Un tick de dibujo, después del tick del nivel. near_rect y culling son los de
## la vista de objetos.
func tick(near_rect: Rect2i, culling: bool) -> void:
	if _level == null or not is_instance_valid(_level):
		return
	_pass += 1
	_connect_signals()
	_watch_monitors()
	_watch_giant_rings()
	_step_timed()
	_mirror_sparkles()
	_mirror_debris()
	_mirror_bosses()
	_mirror_wheels(near_rect)
	_step_boss_flash()
	_step_shield_flash()
	_step_shake()
	_drop_mirrors()
	for fx: Fx in _timed + _mirrors:
		_cull(fx, near_rect, culling)


## Cuántos efectos hay vivos.
func count() -> int:
	return _timed.size() + _mirrors.size()


## Todos los efectos vivos (para pruebas).
func get_alive() -> Array:
	return _timed + _mirrors


## Efectos vivos del object_handle (para pruebas), en orden de creación.
func of_handle(handle: int) -> Array:
	return get_alive().filter(func(fx: Fx) -> bool: return fx.handle == handle)


# --- Origen de los efectos ---------------------------------------------------

## Señales ya existentes de los objetos. Se repasa cada tick por si el nivel
## cambia de objetos.
func _connect_signals() -> void:
	for b: Badnik in _level.badniks:
		if not b.destroyed.is_connected(_on_badnik_destroyed):
			b.destroyed.connect(_on_badnik_destroyed)
		if b is Asteron and not (b as Asteron).exploded.is_connected(_on_asteron_exploded):
			(b as Asteron).exploded.connect(_on_asteron_exploded)
	for o: LevelObject in _level.platforms:
		if o is CrumblingBlock and not (o as CrumblingBlock).shattered.is_connected(_on_block_shattered):
			(o as CrumblingBlock).shattered.connect(_on_block_shattered)
	for boss: BossActor in _level.bosses:
		if not boss.effect_requested.is_connected(_on_event_effect):
			boss.effect_requested.connect(_on_event_effect)
	for o: ZoneObject in _level.zone_objects:
		if not o.effect_requested.is_connected(_on_event_effect):
			o.effect_requested.connect(_on_event_effect)
	var scenes := _level.zone_scenes
	if scenes != null and not scenes.is_connected("effect_requested", _on_event_effect):
		scenes.connect("effect_requested", _on_event_effect)
		scenes.connect("shake_requested", _on_shake_requested)
	_connect_players()


func _connect_players() -> void:
	var alive := {}
	for p: Player in _level.players:
		if is_instance_valid(p):
			alive[p.get_instance_id()] = true
	var gone: Array = []
	for pid: int in _connected_players:
		if not alive.has(pid):
			gone.append(pid)
	for pid: int in gone:
		var p: Player = _connected_players[pid]
		if is_instance_valid(p) and p.effect_requested.is_connected(_on_player_effect):
			p.effect_requested.disconnect(_on_player_effect)
		_connected_players.erase(pid)
	for p: Player in _level.players:
		if not is_instance_valid(p):
			continue
		var pid := p.get_instance_id()
		_connected_players[pid] = p
		if not p.effect_requested.is_connected(_on_player_effect):
			p.effect_requested.connect(_on_player_effect)


func _on_player_effect(effect_name: String, _offset: Vector2i, _facing_left: bool) -> void:
	if effect_name == PlayerShieldMoves.LIGHTNING_EFFECT \
			or effect_name == PlayerShieldMoves.EXTINGUISH_EFFECT:
		_shield_flash.trigger_shield()


func _on_shake_requested(ticks: int) -> void:
	_shake_ticks = ticks


## Sacudida: solo desplaza lo dibujado (Camera2D.offset), no la cámara lógica.
## Las escenas piden una duración; los jefes llevan su desplazamiento.
func _step_shake() -> void:
	var offset := Vector2.ZERO
	if _shake_ticks > 0:
		_shake_ticks -= 1
		offset = Vector2(_rng.randi_range(-SHAKE_PX, SHAKE_PX), _rng.randi_range(-SHAKE_PX, SHAKE_PX))
	for boss: BossActor in _level.bosses:
		offset += Vector2(boss.shake_offset())
	if _level.camera != null:
		_level.camera.offset = offset


## pos es la posición de Fusion (hotspot) del Create. Sirve a los jefes y a las
## escenas de zona.
func _on_event_effect(effect_name: String, pos: Vector2i) -> void:
	if EVENT_EFFECTS.has(effect_name):
		var entry: Array = EVENT_EFFECTS[effect_name]
		if entry.size() > 3 and entry[3] == KIND_CHUNK:
			_spawn_chunk(entry[0], pos, ICE_CHUNK_RISE_BASE, ICE_CHUNK_RISE_SPREAD, false)
			return
		var with_debris: bool = entry[2] if entry.size() > 2 else true
		_spawn(KIND_ONCE, entry[0], entry[1], pos, 0, with_debris)


## Elementos propios de los jefes (BossActor.effect_mirrors); el motor lleva su
## posición y edad. El destello del jefe va en _step_boss_flash().
func _mirror_bosses() -> void:
	for boss: BossActor in _level.bosses:
		for m: Dictionary in boss.effect_mirrors():
			var fx := _mirror(m["item"], m["handle"], m["direction"], m["x"], m["y"], m.get("anim", 0))
			if fx == null:
				continue
			if m.has("age"):
				_show_frame(fx, _steps(fx.data, m["age"]))
			if m.has("z"):
				fx.sprite.z_index = m["z"]
			if m.has("alpha"):
				fx.sprite.modulate.a = m["alpha"]
			# Fusion gira al revés que Godot.
			if m.has("angle"):
				fx.sprite.rotation = -deg_to_rad(m["angle"])


## Destello del jefe ('Boss Destroy'): BossFlash lleva el alfa
## (entra en 15 ticks, se mantiene en 1 mientras flash_on y sale en 60 ticks tras
## apagarse) y aquí solo se dibuja como ColorRect del tamaño de la vista o se
## suelta. Si ya no queda jefe en el nivel, el acto no tiene 'Boss Destroy' o el
## nivel se reinicia, se libera sin esperar.
func _step_boss_flash() -> void:
	var handle := _flash_handle()
	var on: bool = _level.bosses.any(func(b: BossActor) -> bool: return b.flash_on)
	var active := not _level.bosses.is_empty() and handle >= 0 and _flash.step(on)
	if not active:
		_flash.reset()
	_flash_rect = _update_flash_rect(_flash_rect, "BossFlash", active, _flash.alpha())


## Handle de 'Boss Destroy' en el acto actual; -1 si el acto no lo tiene.
func _flash_handle() -> int:
	return int(BOSS_FLASH_HANDLES.get(_level.frame_index, -1))


## Destello de pantalla 'Shield Flash' (F10 #949-#953): blanco (248, 252, 248)
## sobre toda la vista, sin importar su ancho (hasta 576 en modo adaptativo),
## por encima del nivel (BOSS_FLASH_Z) y por debajo del HUD y los controles.
func _step_shield_flash() -> void:
	_shield_rect = _update_flash_rect(
		_shield_rect, "ShieldFlash", _shield_flash.step_shield(), _shield_flash.alpha()
	)


func _update_flash_rect(rect: ColorRect, node_name: String, active: bool, alpha: float) -> ColorRect:
	if not active or _level == null or _level.camera == null:
		_free_flash_rect(rect)
		return null
	if rect == null or not is_instance_valid(rect):
		rect = ColorRect.new()
		rect.name = node_name
		rect.z_index = BOSS_FLASH_Z
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
	var cam := _level.camera
	rect.position = Vector2(cam.cam_x, cam.view_y())
	rect.size = Vector2(cam.screen_size())
	rect.color = Color(
		BossFlash.SHIELD_COLOR.r,
		BossFlash.SHIELD_COLOR.g,
		BossFlash.SHIELD_COLOR.b,
		alpha
	)
	return rect


func _free_flash_rect(rect: ColorRect) -> void:
	if rect != null and is_instance_valid(rect):
		if rect.get_parent() == self:
			remove_child(rect)
		rect.free()


## Rectángulo actual del destello del jefe (para pruebas).
func boss_flash_rect() -> ColorRect:
	return _flash_rect


## Rectángulo actual del destello de escudo (para pruebas).
func shield_flash_rect() -> ColorRect:
	return _shield_rect


## Explosión y, según el badnik, puntos en su hotspot (Create ... at 0,0). El
## valor es el que ya cuenta el motor (cadena de level.gd).
func _on_badnik_destroyed(badnik: Badnik, points: int, _by: Player) -> void:
	var at: Vector2i = _hotspot_of.call(badnik)
	_spawn(KIND_ONCE, HANDLE_EXPLOSION, ANIM_EXPLOSION, at)
	if not (POINTS_ON_EVERY_BADNIK or badnik is Frog or badnik is Butterfly or badnik is ShooterBot):
		return
	var anim := POINTS_BY_ANIM.find(points)
	if anim >= 0:
		_spawn(KIND_POINTS, HANDLE_POINTS, anim, at)


## #2193 / F10 #2120: la mecha crea solo la explosión, sin puntos.
func _on_asteron_exploded(asteron: Asteron) -> void:
	_spawn(KIND_ONCE, HANDLE_EXPLOSION, ANIM_EXPLOSION, _hotspot_of.call(asteron))


## Monitores que pasan de enteros a rotos (no tienen señal: se mira broken).
func _watch_monitors() -> void:
	for m: Monitor in _level.monitors:
		var key := m.get_instance_id()
		if m.broken and not _broken.get(key, true):
			_spawn_monitor(m)
		_broken[key] = m.broken


func _spawn_monitor(m: Monitor) -> void:
	var at: Vector2i = _hotspot_of.call(m)
	_spawn(KIND_ONCE, HANDLE_MONITOR_EXPLOSION, ANIM_EXPLOSION, at + MONITOR_EXPLOSION_AT)
	if ICON_HANDLES.has(m.content):
		var life := ICON_LIFE_SPRING if m.content in ICON_SPRING_CONTENTS else ICON_LIFE
		var anim: int = ICON_1UP_ANIMS[_character_of(m.breaker)] if m.content == "1up" else 0
		_spawn(KIND_ICON, ICON_HANDLES[m.content], anim, at, life)


## Plataforma de piedra y pasto rota contra el terreno: saltan sus trozos.
func _on_block_shattered(block: CrumblingBlock) -> void:
	var at: Vector2i = _hotspot_of.call(block)
	var handles: Array = CHUNK_HANDLES.get(_level.frame_index, CHUNK_HANDLES[9])
	for chunk: Array in CHUNKS:
		_spawn_chunk(handles[chunk[0]], at + chunk[1])


## Trozo que salta y cae con gravedad CHUNK_GRAVITY hasta salir por abajo + 50.
func _spawn_chunk(handle: int, at: Vector2i, rise_base := CHUNK_RISE_BASE,
		rise_spread := CHUNK_RISE_SPREAD, spin := true) -> void:
	var fx := _new_fx(handle, 0, DIR_RIGHT)
	if fx == null:
		return
	var side := -1.0 if _rng.randi_range(0, 1) == 0 else 1.0
	fx.kind = KIND_CHUNK
	fx.xf = float(at.x)
	fx.yf = float(at.y)
	fx.vx = side * float(CHUNK_SPEED_BASE + _rng.randi_range(0, CHUNK_SPEED_SPREAD - 1)) * FUSION_SPEED_TO_PX
	fx.vy = -float(rise_base + _rng.randi_range(0, rise_spread - 1))
	fx.spin = spin
	fx.angle = _rng.randi_range(0, 359) if spin else 0
	fx.sprite.visible = false
	_timed.append(fx)


## Personaje de p (su ficha). Sin jugador, Sonic.
static func _character_of(p: Player) -> int:
	if p == null:
		return PhysicsC.CHARACTER_SONIC
	return clampi(p.character_id, 0, ICON_1UP_ANIMS.size() - 1)


## Anillos gigantes que dejan de estar puestos: animación de desaparición.
func _watch_giant_rings() -> void:
	for r: GiantRing in _level.giant_rings:
		var key := r.get_instance_id()
		if not r.active and _ring_active.get(key, false):
			var handle: int = _handle_of.call(r.id)
			if handle >= 0:
				_spawn(KIND_ONCE, handle, ANIM_RING_VANISH, Vector2i(r.x, r.y))
		_ring_active[key] = r.active


# --- Elementos reflejados ----------------------------------------------------

## Destellos del anillo gigante y del letrero: el motor ya los crea, mueve y
## borra; aquí solo se pintan.
func _mirror_sparkles() -> void:
	var gold: int = SPARKLEGOLD_HANDLES.get(_level.frame_index, SPARKLEGOLD_HANDLES[9])
	for r: GiantRing in _level.giant_rings:
		for s: Dictionary in r.sparkles:
			_mirror_once(s, gold, int(s["x"]), int(s["y"]), int(s["age"]))
	var end := _level.act_end
	if end == null or end.signpost == null:
		return
	for s: Dictionary in end.signpost.sparkles:
		_mirror_once(s, HANDLE_SIGN_SPARKLE, int(s["x"]), int(s["y"]),
			PhysicsC.SIGNPOST_SPARKLE_LIFE - int(s["life"]))


## Trozos de roca, con su giro (Fusion gira al revés que Godot).
func _mirror_debris() -> void:
	for kr: KnuxRock in _level.knux_rocks:
		for ch: KnuxRock.Chunk in kr.chunks:
			var rock := _mirror(ch, HANDLE_ROCK_CHUNK, DIR_RIGHT, ch.x, ch.y)
			if rock != null:
				rock.sprite.rotation = -deg_to_rad(ch.angle_c)


## Bloque y brazos que giran en cada ancla que ve la cámara. El giro y las
## posiciones son los de la rueda física (RotateWheel, A30). En el original hay una sola rueda, que salta de ancla en
## ancla; aquí cada ancla tiene la suya (DECISIONES.md, A28). Sin culling de
## creación habría 13 sprites por cada ancla del mapa. El original pide además al
## jugador a menos de 240 px (#1910): en pantallas anchas aparecía ya a la vista.
func _mirror_wheels(near_rect: Rect2i) -> void:
	var margin: int = WHEEL_SPOKES[-1][1]
	var block_anim := _level.wheel_block_anim()
	for w: RotateWheel in _level.wheels:
		var center := w.center
		if not near_rect.grow(2 * margin).has_point(center):
			continue
		var id := w.id
		for spoke: Array in WHEEL_SPOKES:
			for i in PhysicsC.ROTATE_ARMS:
				var at := w.arm_point(i, spoke[1])
				var piece := _mirror("wheel%d_%d_%d" % [id, spoke[0], i], spoke[0], DIR_RIGHT, at.x, at.y)
				if piece != null:
					piece.sprite.z_index = WHEEL_Z
		var block := _mirror("block%d_%d" % [id, block_anim], HANDLE_ROTATE_BLOCK, DIR_RIGHT, center.x, center.y, block_anim)
		if block != null:
			block.sprite.z_index = WHEEL_Z


func _player_near_rect(px: int, py: int, rx: int, ry: int) -> bool:
	for p: Player in _level.players:
		if is_instance_valid(p) and absi(px - p.pixel_x()) < rx and absi(py - p.pixel_y()) < ry:
			return true
	return false


func _view_bottom() -> int:
	if _level != null and _level.camera != null:
		var h := _level.camera.screen_size().y
		if h <= 0:
			h = DEBRIS_FALLBACK_VIEW_H
		return _level.camera.view_y() + h
	return DEBRIS_FALLBACK_VIEW_H


## Destello con animación de una pasada, a la edad que dice el motor.
func _mirror_once(item: Variant, handle: int, px: int, py: int, age: int) -> void:
	var fx := _mirror(item, handle, 0, px, py)
	if fx != null:
		_show_frame(fx, _steps(fx.data, age))


## Sprite que sigue a item (se crea la primera vez que se ve).
func _mirror(item: Variant, handle: int, direction: int, px: int, py: int, anim := 0) -> Fx:
	var fx: Fx = null
	for m: Fx in _mirrors:
		if m.handle == handle and is_same(m.item, item):
			fx = m
			break
	if fx == null:
		fx = _new_fx(handle, anim, direction)
		if fx == null:
			return null
		fx.item = item
		_mirrors.append(fx)
	fx.seen = _pass
	fx.sprite.position = Vector2(px, py)
	return fx


## Libera los reflejados cuyo elemento ya no está en el motor.
func _drop_mirrors() -> void:
	var keep: Array = []
	for fx: Fx in _mirrors:
		if fx.seen == _pass:
			keep.append(fx)
		else:
			_release(fx)
	_mirrors = keep


# --- Efectos con edad propia -------------------------------------------------

func _spawn(kind: StringName, handle: int, anim: int, at: Vector2i, life := 0, with_debris := true) -> void:
	var fx := _new_fx(handle, anim, 0)
	if fx == null:
		return
	fx.kind = kind
	fx.life = life
	fx.x = at.x
	fx.y = at.y
	fx.xf = float(at.x)
	fx.yf = float(at.y)
	# Hasta su primer tick() no se ve.
	fx.sprite.visible = false
	_timed.append(fx)
	if with_debris and handle == HANDLE_EXPLOSION:
		_spawn_explosion_debris(at)


## F9 G220 #2143-#2145 (F10 G216 #2070-#2072): 3 'Explosion 2' y 3 'starl 3'.
func _spawn_explosion_debris(at: Vector2i) -> void:
	for _i in DEBRIS_COUNT:
		var anim := _rng.randi_range(0, DEBRIS_ANIMS - 1)
		var dir_sign := -1.0 if _rng.randi_range(0, 1) == 0 else 1.0
		var speed := float(_rng.randi_range(0, DEBRIS_SPEED_SPREAD - 1) + DEBRIS_SPEED_BASE) * FUSION_SPEED_TO_PX
		var vy_a := -(_rng.randi_range(0, DEBRIS_VY_SPREAD - 1) + DEBRIS_VY_BASE)
		var fx := _new_fx(HANDLE_DEBRIS, anim, DIR_LEFT if dir_sign < 0.0 else DIR_RIGHT)
		if fx != null:
			fx.kind = KIND_DEBRIS
			fx.x = at.x
			fx.y = at.y
			fx.xf = float(at.x)
			fx.yf = float(at.y)
			fx.vx = dir_sign * speed
			fx.vy_a = vy_a
			fx.sprite.visible = false
			_timed.append(fx)
	for _i in DEBRIS_COUNT:
		var dir_sign := -1.0 if _rng.randi_range(0, 1) == 0 else 1.0
		var speed := float(_rng.randi_range(0, EMITTER_SPEED_SPREAD - 1) + EMITTER_SPEED_BASE) * FUSION_SPEED_TO_PX
		var vy_a := -(_rng.randi_range(0, EMITTER_VY_SPREAD - 1) + _rng.randi_range(0, EMITTER_VY_SPREAD - 1) + EMITTER_VY_BASE)
		var em := _new_fx(HANDLE_DEBRIS_EMITTER, ANIM_DEBRIS_EMITTER, DIR_RIGHT)
		if em != null:
			em.kind = KIND_DEBRIS_EMITTER
			em.x = at.x
			em.y = at.y
			em.xf = float(at.x)
			em.yf = float(at.y)
			em.vx = dir_sign * speed
			em.vy_a = vy_a
			em.sprite.visible = false
			_timed.append(em)


func _step_timed() -> void:
	var keep: Array = []
	var spawned_trails: Array[Vector2i] = []
	for fx: Fx in _timed:
		fx.age += 1
		if _update(fx, spawned_trails):
			keep.append(fx)
		else:
			_release(fx)
	_timed = keep
	for at: Vector2i in spawned_trails:
		_spawn(KIND_ONCE, HANDLE_TRAIL_EXPLOSION, ANIM_TRAIL_EXPLOSION, at)


## Pone imagen, posición y transparencia según la edad. false = terminado.
func _update(fx: Fx, spawned_trails: Array[Vector2i]) -> bool:
	var pos := Vector2i(fx.x, fx.y)
	match fx.kind:
		KIND_ONCE:
			if _steps(fx.data, fx.age - 1) >= fx.data.frame_count() * maxi(fx.data.repeat, 1):
				return false
		KIND_POINTS:
			pos.y -= mini(fx.age, POINTS_RISE_TICKS)
			if fx.age >= POINTS_FADE_FROM:
				var c := POINTS_FADE_STEP * (fx.age - POINTS_FADE_FROM + 1)
				if c >= POINTS_FADE_MAX:
					return false
				fx.sprite.modulate.a = float(POINTS_FADE_MAX - c) / POINTS_FADE_MAX
		KIND_ICON:
			if fx.age >= fx.life:
				return false
			pos.y -= mini(fx.age, ICON_RISE_TICKS)
		KIND_DEBRIS:
			if fx.age > 1:
				fx.xf += fx.vx
				fx.vy_a += 1
				fx.yf += float(fx.vy_a / DEBRIS_VY_DIV)
			if fx.yf > float(_view_bottom() + DEBRIS_BOTTOM_MARGIN) or fx.age > DEBRIS_MAX_LIFE:
				return false
			pos = Vector2i(int(roundf(fx.xf)), int(roundf(fx.yf)))
		KIND_CHUNK:
			if fx.age > 1:
				fx.xf += fx.vx
				fx.yf += fx.vy
				fx.vy += CHUNK_GRAVITY
				if fx.spin:
					fx.angle += CHUNK_SPIN_DEG
			if fx.yf > float(_view_bottom() + CHUNK_BOTTOM_MARGIN) or fx.age > DEBRIS_MAX_LIFE:
				return false
			pos = Vector2i(roundi(fx.xf), roundi(fx.yf))
			# Fusion gira al revés que Godot.
			fx.sprite.rotation = -deg_to_rad(fx.angle) if fx.spin else 0.0
		KIND_DEBRIS_EMITTER:
			if fx.age > 1:
				fx.xf += fx.vx
				fx.vy_a += 1
				fx.yf += float(fx.vy_a / DEBRIS_VY_DIV)
			if fx.yf > float(_view_bottom() + DEBRIS_BOTTOM_MARGIN) or fx.age > DEBRIS_MAX_LIFE:
				return false
			pos = Vector2i(int(roundf(fx.xf)), int(roundf(fx.yf)))
			if fx.age % DEBRIS_TRAIL_INTERVAL_TICKS == 0 \
					and _player_near_rect(pos.x, pos.y, DEBRIS_TRAIL_RANGE_X, DEBRIS_TRAIL_RANGE_Y):
				spawned_trails.append(pos)
			fx.sprite.position = Vector2(pos)
			fx.sprite.visible = false
			return true
	_show_frame(fx, _steps(fx.data, fx.age - 1))
	fx.sprite.position = Vector2(pos)
	return true


# --- Sprites -----------------------------------------------------------------

## Imágenes avanzadas en ticks ticks (acumulador de PlayerAnimator, como
## LevelObjectsView).
static func _steps(d: PlayerAnimationData.Direction, ticks: int) -> int:
	return clampi(d.speed, 0, PlayerAnimator.SPEED_MAX) * ticks / PlayerAnimator.FRAME_STEP


func _direction(handle: int, anim: int, direction: int) -> PlayerAnimationData.Direction:
	var key := handle * 1000000 + anim * 1000 + direction
	if not _cache.has(key):
		var data: PlayerAnimationData = _data_of.call(handle) if _data_of.is_valid() else null
		if data == null:
			data = PlayerAnimationData.for_zone_object(handle, _level.zone.assets_dir)
		var d: PlayerAnimationData.Direction = null
		if data != null and data.has_animation(anim):
			d = data.get_direction(anim, direction)
			if d == null:
				d = data.get_direction(anim, data.directions(anim)[0])
		else:
			push_error("LevelEffects: sin animación %d del objeto %d" % [anim, handle])
		_cache[key] = d
	return _cache[key]


## Fx nuevo con su sprite ya en el árbol; null si no hay datos.
func _new_fx(handle: int, anim: int, direction: int) -> Fx:
	var d := _direction(handle, anim, direction)
	if d == null:
		return null
	var fx := Fx.new()
	fx.handle = handle
	fx.data = d
	fx.sprite = Sprite2D.new()
	fx.sprite.centered = false
	fx.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	BlendTable.apply_blend(fx.sprite, handle)
	add_child(fx.sprite)
	_show_frame(fx, 0)
	return fx


## Imagen número steps (se repite si la animación es en bucle; si no, se queda
## en la última).
func _show_frame(fx: Fx, steps: int) -> void:
	var n := fx.data.frame_count()
	var f := steps % n if fx.data.repeat == 0 else mini(steps, n - 1)
	var fallback: Texture2D = fx.data.textures[f]
	fx.sprite.texture = _texture_of.call(fx.data.images[f], fallback) if _texture_of.is_valid() else fallback
	fx.sprite.offset = Vector2(-fx.data.hotspots[f])


## Visible solo si su imagen (con margen para el giro) toca la vista ampliada.
func _cull(fx: Fx, near_rect: Rect2i, culling: bool) -> void:
	if fx.kind == KIND_DEBRIS_EMITTER:
		fx.sprite.visible = false
		return
	if not culling:
		fx.sprite.visible = true
		return
	var size := fx.sprite.texture.get_size()
	var reach := int(maxf(size.x, size.y))
	if fx.sprite.rotation != 0.0:
		reach *= 2
	fx.sprite.visible = near_rect.grow(reach).has_point(Vector2i(fx.sprite.position))


func _release(fx: Fx) -> void:
	remove_child(fx.sprite)
	fx.sprite.free()


# --- Precarga de efectos (A508) ----------------------------------------------

## Handles de efectos que el acto puede pedir (comunes o de su zona).
static func preload_handles_for(level: Level, handle_of := Callable()) -> Array[int]:
	var result: Array[int] = []
	if level == null or level.zone == null:
		return result
	var zone_dir: String = level.zone.assets_dir
	var candidates: Array[int] = []
	var seen := {}
	var add := func(h: int) -> void:
		if h >= 0 and not seen.has(h):
			seen[h] = true; candidates.append(h)
	for entry: Array in EVENT_EFFECTS.values(): add.call(int(entry[0]))
	for h: int in [HANDLE_EXPLOSION, HANDLE_DEBRIS, HANDLE_DEBRIS_EMITTER,
			HANDLE_TRAIL_EXPLOSION, HANDLE_MONITOR_EXPLOSION, HANDLE_POINTS,
			PhysicsC.METAL_BLAST_HANDLE, PhysicsC.METAL_DEBRIS_HANDLE]: add.call(h)
	if not level.giant_rings.is_empty():
		add.call(int(SPARKLEGOLD_HANDLES.get(level.frame_index, -1)))
		var by_id := {}
		if not handle_of.is_valid() and level.has_layout:
			var ld: Variant = LevelDataCache.get_json(level.layout_path)
			if typeof(ld) == TYPE_DICTIONARY:
				for e: Dictionary in (ld as Dictionary).get("objects", []): by_id[int(e["id"])] = int(e["object_handle"])
		for r: GiantRing in level.giant_rings:
			add.call(int(handle_of.call(r.id)) if handle_of.is_valid() else int(by_id.get(r.id, -1)))
	if level.act_end != null: add.call(HANDLE_SIGN_SPARKLE)
	if not level.knux_rocks.is_empty(): add.call(HANDLE_ROCK_CHUNK)
	if level.platforms.any(func(o: LevelObject) -> bool: return o is CrumblingBlock):
		for ch_h: Variant in CHUNK_HANDLES.get(level.frame_index, []): add.call(int(ch_h))
	if not level.wheels.is_empty():
		for spoke: Array in WHEEL_SPOKES: add.call(int(spoke[0]))
		add.call(HANDLE_ROTATE_BLOCK)
	for boss: BossActor in level.bosses:
		if boss.has_method("extra_handles"):
			for h: int in boss.call("extra_handles"): add.call(h)
	for o: ZoneObject in level.zone_objects:
		for h: int in o.extra_handles(): add.call(h)
	if level.zone_scenes != null:
		for h: int in level.zone_scenes.call("extra_handles"): add.call(h)
	var shared_index := _index_json_objects(PlayerAnimationData._read_json(PlayerAnimationData.ANIMATIONS_PATH))
	var zone_index := {} if zone_dir == PlayerAnimationData.SHARED_DIR else _index_json_objects(PlayerAnimationData._read_json(zone_dir.path_join("animations.json")))
	for h: int in candidates:
		if shared_index.has(h) or zone_index.has(h): result.append(h)
	return result


static func _index_json_objects(json: Variant) -> Dictionary:
	var index := {}
	if typeof(json) != TYPE_DICTIONARY:
		return index
	for o: Dictionary in (json as Dictionary).get("objects", []):
		index[int(o.get("object_handle", -1))] = o
	return index


## Prepara la lista de texturas y handles de efectos a precargar para el acto.
## Devuelve false si no hay nada que precargar.
func begin_preload() -> bool:
	_preload_handles.clear(); _preload_frame_paths.clear(); _preload_textures.clear()
	_preload_frame_index = 0; _preload_handle_index = 0
	if _level == null or not is_instance_valid(_level) or _level.zone == null: return false
	var zone_dir: String = _level.zone.assets_dir
	_preload_handles = preload_handles_for(_level, _handle_of)
	if _preload_handles.is_empty(): return false
	var shared_index := _index_json_objects(PlayerAnimationData._read_json(PlayerAnimationData.ANIMATIONS_PATH))
	var zone_index := {} if zone_dir == PlayerAnimationData.SHARED_DIR else _index_json_objects(PlayerAnimationData._read_json(zone_dir.path_join("animations.json")))
	var pending: Array[int] = []
	var seen_paths := {}
	for h: int in _preload_handles:
		# Si LevelObjectsView ya cargó el objeto, reutiliza su caché sin duplicarlo.
		if _data_of.is_valid() and _data_of.call(h) != null: continue
		pending.append(h)
		var obj: Dictionary = shared_index.get(h, {})
		var img_dir := PlayerAnimationData.IMAGES_DIR
		if obj.is_empty(): obj = zone_index.get(h, {}); img_dir = zone_dir.path_join("images")
		for a: Dictionary in obj.get("animations", []):
			for d: Dictionary in a.get("directions", []):
				for f in d.get("frames", []):
					var path := img_dir.path_join("%d.png" % int(f))
					if not seen_paths.has(path): seen_paths[path] = true; _preload_frame_paths.append(path)
	_preload_handles = pending
	return not _preload_handles.is_empty()


## Avanza la precarga hasta agotar budget_usec. Primero carga cada textura
## individualmente (para que ningún paso cargue una animación entera de golpe)
## y después arma los PlayerAnimationData y los deja en caché.
func step_preload(budget_usec: int = 4000) -> bool:
	var t0 := Time.get_ticks_usec()
	while _preload_frame_index < _preload_frame_paths.size():
		var path := _preload_frame_paths[_preload_frame_index]
		_preload_frame_index += 1
		var tex: Texture2D = load(path)
		if tex != null:
			_preload_textures.append(tex)
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	while _preload_handle_index < _preload_handles.size():
		var h := _preload_handles[_preload_handle_index]
		_preload_handle_index += 1
		if _level != null and _level.zone != null:
			PlayerAnimationData.for_zone_object(h, _level.zone.assets_dir)
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	_preload_textures.clear()
	_preload_frame_paths.clear()
	_preload_handles.clear()
	return true


## Termina la precarga pendiente de una vez.
func finish_preload() -> void:
	while not step_preload(0):
		pass
