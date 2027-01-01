class_name CosmicQuick
extends RefCounted
## Cruce ligero a CosmicPlayer para las cuatro funciones que solo leen unos
## pocos enteros: traction, wall_room, can_be_hurt y can_breathe. Sin empaquetar
## el estado entero del jugador (CosmicOrders). Las llamadas se hacen sobre
## CosmicPlayer por nombre (ClassDB) para que el juego cargue igual sin la
## librería.

const INT32_MIN := -0x80000000
const INT32_MAX := 0x7FFFFFFF
## No cruzó: quien llama sigue con el GDScript. Ningún resultado vale esto.
const NONE := CosmicOrders.NONE

static var _available := ClassDB.class_exists(CosmicTick.PLAYER_CLASS)
static var _native: Object = ClassDB.instantiate(CosmicTick.PLAYER_CLASS) if _available else null
## Llamadas que han seguido por el GDScript (las pruebas exigen cero con librería).
static var script_calls := 0


## Como CosmicTick.prepare, sin exigir ni inicializar native_tick del jugador.
static func _ready_terrain(p: Player) -> Object:
	if p.collision_map == null or not _available:
		return null
	var script: Variant = p.character.get_script()
	if script != SonicMoves and script != TailsMoves and script != KnucklesMoves:
		return null
	return p.collision_map.native_terrain()


## PlayerGround.traction en C++. false, sin tocar nada: sigue el GDScript.
static func traction(p: Player) -> bool:
	if _ready_terrain(p) == null or p.gsp <= INT32_MIN or p.gsp > INT32_MAX:
		script_calls += 1
		return false
	var v: Vector2i = _native.traccion(p.gsp, p.ground_angle)
	p.xsp = v.x
	p.ysp = v.y
	return true


## PlayerTerrain.wall_room en C++. Devuelve NONE sin tocar nada si no cruza.
static func wall_room(p: Player, dir: int) -> int:
	var terrain := _ready_terrain(p)
	if terrain == null:
		script_calls += 1
		return NONE
	return _native.sitio_pared(terrain, p.x_sub, p.y_sub, p.collision_layer_index, p.ground_angle, dir)


## PlayerHealth.can_be_hurt en C++. Devuelve 1, 0 o NONE si no cruza.
static func can_be_hurt(p: Player) -> int:
	if _ready_terrain(p) == null:
		script_calls += 1
		return NONE
	var flags := 0
	if p.hurt:
		flags |= 1
	if p.dead:
		flags |= 2
	if p.invincible:
		flags |= 4
	if p.super_form.active:
		flags |= 8
	var level := p.get_parent() as Level
	if level != null and level.presenting:
		flags |= 16
	return 1 if _native.puede_herir(flags, p.invulnerable_time) else 0


## PlayerWater.can_breathe en C++. Devuelve 1, 0 o NONE si no cruza.
static func can_breathe(p: Player) -> int:
	if _ready_terrain(p) == null:
		script_calls += 1
		return NONE
	var flags := 0
	if p.dead:
		flags |= 1
	if p.drowning:
		flags |= 2
	if p.hurt:
		flags |= 4
	if p.frozen:
		flags |= 8
	return 1 if _native.puede_respirar(flags, p.shield) else 0
