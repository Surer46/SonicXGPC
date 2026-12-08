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


var _level: Level = null
## Efectos con edad propia, en orden de creación.
var _timed: Array = []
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
	_connect_players()
	_step_timed()
	for fx: Fx in _timed:
		_cull(fx, near_rect, culling)


## Cuántos efectos temporales hay vivos.
func count() -> int:
	return _timed.size()


## Todos los efectos vivos (para pruebas).
func get_alive() -> Array:
	return _timed.duplicate()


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
