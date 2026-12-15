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

# --- Restos y explosiones de Fang --------------------------------------------
## FangBoss.debris[].object (el N de 'Active N', #167 y #185) -> handle.
const FANG_DEBRIS_HANDLES := {76: 983, 77: 1007, 78: 1000, 79: 996, 80: 1042}
## FangBoss.effect_requested (#139, #140 / #144, #185): nombre -> [handle, anim].
const FANG_EFFECTS := {"Effects_Explosion01": [424, 4], "crabexplode1": [1074, 0]}
# --- Minijefe de Eggman (A39) ------------------------------------------------
## EggmanBoss.effect_requested (#2022, #2023 / #2027): nombre -> [handle, anim].
const EGGMAN_EFFECTS := {"Effects_Explosion01": [424, 4], "Boss Explosion": [645, 0]}
## 'Active 81' (estela, #153) y 'Active 82' (llama, #158): solo tienen la
## animación 4.
const HANDLE_BOSS_TRAIL := 1040
const HANDLE_BOSS_FLAME := 1048
const ANIM_BOSS_PARTICLE := 4
## 'Fire Ball' (bola, #1991-#1996) y 'Active 65' (chispa, #2014-#2016): su única
## animación es la 0 (#153 las oculta el primer tick; #2014 destruye la bola).
const HANDLE_FIRE_BALL := 890
const HANDLE_FIRE_SPARK := 895
const ANIM_FIRE_BALL := 0
const ANIM_FIRE_SPARK := 0
## #1991-#1996: Create('Fire Ball') + code=61 [2] (capa 1, Middle) + code=58
## (Send to Back): la bola va detrás de los objetos de su capa (Eggmobile y
## cañones) y delante de su decorado. Las llamas y chispas no tienen eventos de
## orden; se les da el mismo z para que el fuego no parezca salir de Eggman.
## A igual z manda el orden del árbol, y este nodo Effects es el primer hijo de
## LevelObjectsView: sus sprites van antes que los de los objetos de la capa.
## La estela ('Active 81', #153-#155) no tiene eventos de orden y no entra aquí.
const FIRE_Z_HANDLES := [HANDLE_FIRE_BALL, HANDLE_FIRE_SPARK, HANDLE_BOSS_FLAME]
const EGGMAN_FIRE_Z := -2
## HIPÓTESIS: el .mfa guarda un efecto de tinta por objeto (mfa_reader.py lee
## ink_effect), pero animations.json y docs/INVENTARIO.md no lo exportan.
## ESTIMADO: mezcla aditiva en la bola y la llama, como el 'Peel Out Boom' del
## boost (player_effects.gd, _shared_boom_material). La chispa se queda sin
## material y la estela tampoco lo cambia.
const FIRE_ADDITIVE_HANDLES := [HANDLE_FIRE_BALL, HANDLE_BOSS_FLAME]
## 'Boss Destroy' (#2024): destello en la esquina de la vista, sobre todo lo del
## nivel. ESTIMADO: la capa.
const HANDLE_BOSS_FLASH := 900
const BOSS_FLASH_Z := 50
# --- Rueda de Rotate Block (G208 #1907-#1910) --------------------------------
## #1910: solo con |X del ancla - X del jugador| < 240.
const WHEEL_RANGE := 240
## [handle, radio] de Active 7, Active 6 y Active 4 (#1909); #1908 crea 4 de
## cada uno (PhysicsC.ROTATE_ARMS); el giro es de RotateWheel.
const WHEEL_SPOKES := [[273, 32], [264, 48], [253, PhysicsC.ROTATE_HANG_RADIUS]]
## 'Rotate Block': #2207 (background == 0) animación 0; #2208 animación 1.
const HANDLE_ROTATE_BLOCK := 1022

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
	## Ticks vividos (1 en el primero).
	var age := 0
	## Reflejados sin edad en el motor (bolas y chispas): ticks que la vista los
	## ha visto. Solo dibujo.
	var ticks := 0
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
## Sprites que copian un elemento vivo del motor (destellos y restos).
var _mirrors: Array = []
var _pass := 0
## instance_id del anillo gigante -> si estaba puesto la última vez.
var _ring_active := {}
## Efectos con edad propia, en orden de creación.
var _timed: Array = []
## Clave de _direction() -> Direction (o null).
var _cache := {}
## Material compartido del fuego de Eggman (mezcla aditiva, ESTIMADO).
var _fire_material: CanvasItemMaterial = null
## instance_id del monitor -> si ya estaba roto la última vez.
var _broken := {}


func setup(level: Level, hotspot_of: Callable, handle_of: Callable) -> void:
	_level = level
	_hotspot_of = hotspot_of
	_handle_of = handle_of
	_connect_signals()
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
	_mirror_eggman_fire()
	_mirror_wheels(near_rect, culling)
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
	var fang := _level.fang
	if fang != null and not fang.effect_requested.is_connected(_on_fang_effect):
		fang.effect_requested.connect(_on_fang_effect)
	var eggman := _level.eggman
	if eggman != null and not eggman.effect_requested.is_connected(_on_eggman_effect):
		eggman.effect_requested.connect(_on_eggman_effect)


func _on_eggman_effect(effect_name: String, pos: Vector2i) -> void:
	if EGGMAN_EFFECTS.has(effect_name):
		_spawn(KIND_ONCE, EGGMAN_EFFECTS[effect_name][0], EGGMAN_EFFECTS[effect_name][1], pos)


## Bolas, chispas, estela y llamas del jefe: el motor lleva su posición y edad.
## Las bolas y las chispas se reflejan con la edad de la vista (el motor no la
## guarda); la estela y las llamas, con la suya. (#1991: el fuego va a la capa
## Middle, al fondo de ella; ver EGGMAN_FIRE_Z.)
func _mirror_eggman_fire() -> void:
	var eggman := _level.eggman
	if eggman == null:
		return
	for b: Dictionary in eggman.balls:
		var ball := _mirror(b, HANDLE_FIRE_BALL, DIR_RIGHT, int(b["x"]), int(b["y"]),
			ANIM_FIRE_BALL)
		if ball != null:
			_show_frame(ball, _steps(ball.data, ball.ticks))
			_place_fire(ball.sprite, HANDLE_FIRE_BALL)
	for s: Dictionary in eggman.sparks:
		var spark := _mirror(s, HANDLE_FIRE_SPARK, DIR_RIGHT, int(s["x"]), int(s["y"]),
			ANIM_FIRE_SPARK)
		if spark != null:
			_show_frame(spark, _steps(spark.data, spark.ticks))
			_place_fire(spark.sprite, HANDLE_FIRE_SPARK)
	for list: Array in [[eggman.trail, HANDLE_BOSS_TRAIL], [eggman.flames, HANDLE_BOSS_FLAME]]:
		for d: Dictionary in list[0]:
			var fx := _mirror(d, list[1], DIR_RIGHT, int(d["x"]), int(d["y"]), ANIM_BOSS_PARTICLE)
			if fx != null:
				_show_frame(fx, _steps(fx.data, int(d["age"])))
				_place_fire(fx.sprite, list[1])
	if eggman.flash_on:
		var cam := _level.camera
		var flash := _mirror("eggman_flash", HANDLE_BOSS_FLASH, DIR_RIGHT, cam.cam_x, cam.view_y())
		if flash != null:
			flash.sprite.z_index = BOSS_FLASH_Z


## Capa del fuego y, en la bola y la llama, la mezcla aditiva (ESTIMADO: ver
## FIRE_ADDITIVE_HANDLES).
func _place_fire(sprite: Sprite2D, handle: int) -> void:
	if not FIRE_Z_HANDLES.has(handle):
		return
	sprite.z_index = EGGMAN_FIRE_Z
	if FIRE_ADDITIVE_HANDLES.has(handle):
		sprite.material = _shared_fire_material()


## Material común de la bola y la llama ('Peel Out Boom' sigue el mismo patrón
## en player_effects.gd).
func _shared_fire_material() -> CanvasItemMaterial:
	if _fire_material == null:
		_fire_material = CanvasItemMaterial.new()
		_fire_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _fire_material


## pos es la posición de Fusion (hotspot) del Create.
func _on_fang_effect(effect_name: String, pos: Vector2i) -> void:
	if FANG_EFFECTS.has(effect_name):
		_spawn(KIND_ONCE, FANG_EFFECTS[effect_name][0], FANG_EFFECTS[effect_name][1], pos)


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


## Personaje de p, como KnuxRock.is_knuckles: Player aún no declara
## character_id; se lee la propiedad si existiera y si no la metadata. Sin dato,
## Sonic.
static func _character_of(p: Player) -> int:
	if p == null:
		return PhysicsC.CHARACTER_SONIC
	var id: Variant = p.get("character_id") if "character_id" in p \
		else p.get_meta("character_id", PhysicsC.CHARACTER_SONIC)
	return clampi(int(id), 0, ICON_1UP_ANIMS.size() - 1)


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


## Trozos de roca y restos de Fang, con su giro (Fusion gira al revés que
## Godot).
func _mirror_debris() -> void:
	for kr: KnuxRock in _level.knux_rocks:
		for ch: KnuxRock.Chunk in kr.chunks:
			var rock := _mirror(ch, HANDLE_ROCK_CHUNK, DIR_RIGHT, ch.x, ch.y)
			if rock != null:
				rock.sprite.rotation = -deg_to_rad(ch.angle_c)
	var fang := _level.fang
	if fang == null:
		return
	for d: Dictionary in fang.debris:
		var handle: int = FANG_DEBRIS_HANDLES.get(d["object"], -1)
		if handle < 0:
			continue
		var fx := _mirror(d, handle, DIR_LEFT if int(d["vx"]) < 0 else DIR_RIGHT, int(d["x"]), int(d["y"]))
		if fx != null:
			fx.sprite.rotation = -deg_to_rad(int(d["angle"]))


## Bloque y brazos que giran en cada ancla con un jugador cerca. El giro y las
## posiciones son los de la rueda física (RotateWheel, A30). En el original hay una sola rueda, que salta de ancla en
## ancla; aquí cada ancla tiene la suya (DECISIONES.md, A28). Sin culling de
## creación habría 13 sprites por cada ancla del mapa.
func _mirror_wheels(near_rect: Rect2i, culling: bool) -> void:
	var margin: int = WHEEL_SPOKES[-1][1]
	var block_anim := 0 if _level.triggers.background_state == 0 else 1
	for w: RotateWheel in _level.wheels:
		var center := w.center
		if not _player_near_x(center.x, WHEEL_RANGE) or (culling and not near_rect.grow(2 * margin).has_point(center)):
			continue
		var id := w.id
		for spoke: Array in WHEEL_SPOKES:
			for i in PhysicsC.ROTATE_ARMS:
				var at := w.arm_point(i, spoke[1])
				_mirror("wheel%d_%d_%d" % [id, spoke[0], i], spoke[0], DIR_RIGHT, at.x, at.y)
		_mirror("block%d_%d" % [id, block_anim], HANDLE_ROTATE_BLOCK, DIR_RIGHT, center.x, center.y, block_anim)


func _player_near_x(px: int, reach: int) -> bool:
	for p: Player in _level.players:
		if absi(px - p.pixel_x()) < reach:
			return true
	return false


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
	else:
		fx.ticks += 1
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

func _spawn(kind: StringName, handle: int, anim: int, at: Vector2i, life := 0) -> void:
	var fx := _new_fx(handle, anim, 0)
	if fx == null:
		return
	fx.kind = kind
	fx.life = life
	fx.x = at.x
	fx.y = at.y
	# Hasta su primer tick() no se ve.
	fx.sprite.visible = false
	_timed.append(fx)


func _step_timed() -> void:
	var keep: Array = []
	for fx: Fx in _timed:
		fx.age += 1
		if _update(fx):
			keep.append(fx)
		else:
			_release(fx)
	_timed = keep


## Pone imagen, posición y transparencia según la edad. false = terminado.
func _update(fx: Fx) -> bool:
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
		var data := PlayerAnimationData.for_object(handle)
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
	add_child(fx.sprite)
	_show_frame(fx, 0)
	return fx


## Imagen número steps (se repite si la animación es en bucle; si no, se queda
## en la última).
func _show_frame(fx: Fx, steps: int) -> void:
	var n := fx.data.frame_count()
	var f := steps % n if fx.data.repeat == 0 else mini(steps, n - 1)
	fx.sprite.texture = fx.data.textures[f]
	fx.sprite.offset = Vector2(-fx.data.hotspots[f])


## Visible solo si su imagen (con margen para el giro) toca la vista ampliada.
func _cull(fx: Fx, near_rect: Rect2i, culling: bool) -> void:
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
