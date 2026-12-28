extends ZoneObject
## Toboganes: `Rushing water` (empuja a la derecha), `Rushing water 2` (a la
## izquierda) y sus salidas, que lanzan al jugador (A1 #1610-#1618; A2
## #1787-#1795). Guía: wood-works-objetos.md §7.
##
## Cada pieza es un objeto, pero las reglas miran todas a la vez: las aplica el
## primero del grupo, en el orden de los eventos (corrientes, salidas y fin).
## Defecto corregido: A1 #1617 no exige vy >= 0 en la salida derecha.

const TRIGGER_TYPES: Array[String] = []

enum Piece { RIGHT, LEFT, EXIT_RIGHT, EXIT_LEFT }

const PIECES := {
	"Rushing water": Piece.RIGHT,
	"Rushing water 2": Piece.LEFT,
	"WaterSlideRightEnd": Piece.EXIT_RIGHT,
	"WaterslideLeftEnd": Piece.EXIT_LEFT,
}


## Lo que comparten las piezas de un acto.
class Slides:
	## [Piece, Rect2i] de cada pieza.
	var zones: Array = []
	## Flag «en tobogán» (EvenMoreValues! 2.A), por jugador.
	var riders := {}


var piece: Piece = Piece.RIGHT
var slides: Slides
var _leader := false


static func claim(inert: Array, _params: Dictionary) -> Array:
	var shared := Slides.new()
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var found := str(e["object"])
		if not PIECES.has(found):
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = found
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.piece = PIECES[found]
		o.slides = shared
		var box := C.SLIDE_EXIT_BOX
		if o.piece == Piece.RIGHT:
			box = C.SLIDE_RIGHT_BOX
		elif o.piece == Piece.LEFT:
			box = C.SLIDE_LEFT_BOX
		shared.zones.append([o.piece, Rect2i(Vector2i(o.x, o.y) + box.position, box.size)])
		inert.erase(e)
		out.append(o)
	if not out.is_empty():
		out[0]._leader = true
	return out


## Suelta al jugador del suelo o del objeto que pisa, para lanzarlo. La usan
## también los chorros (updraft.gd).
static func leave_ground(p: Player) -> void:
	if p.on_object and p.standing_on != null:
		(p.standing_on as LevelObject).set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.grounded = false
	p.jumping = false
	p.spring_launched = false
	p.cancel_shield_move()


## Invisible o no, la corriente se aplica aunque la cámara esté lejos.
func mark_obj_gone(_camera_x: int, _view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	pass


func reset_spawn() -> void:
	super.reset_spawn()
	slides.riders.clear()


func step(level: Node) -> void:
	if not _leader:
		return
	for p: Player in level.players:
		if p.dead or p.hurt or p.drowning:
			slides.riders.erase(p.get_instance_id())
			continue
		_step_player(p)


func _step_player(p: Player) -> void:
	var body := LevelTriggers.player_box(p)
	var touched := {}
	for zone: Array in slides.zones:
		if body.intersects(zone[1]):
			touched[zone[0]] = true
	var in_water := touched.has(Piece.RIGHT) or touched.has(Piece.LEFT)
	var key := p.get_instance_id()
	# En el suelo el original no tiene velocidad vertical: cuenta como vy = 0.
	var falling := p.grounded or p.ysp >= 0
	if in_water and falling:
		slides.riders[key] = true
		_push(p, touched.has(Piece.RIGHT), touched.has(Piece.LEFT))
	if falling and slides.riders.has(key):
		if touched.has(Piece.EXIT_LEFT) and _speed(p) < 0:
			_launch(p, -1)
		elif touched.has(Piece.EXIT_RIGHT) and _speed(p) > 0:
			_launch(p, 1)
	if p.grounded and not in_water:
		slides.riders.erase(key)


func _push(p: Player, right: bool, left: bool) -> void:
	var v := _speed(p)
	if left:
		v = maxi(v, -C.SLIDE_MAX_SPEED)
	if right:
		v = mini(v, C.SLIDE_MAX_SPEED)
	if left:
		p.facing_left = true
		if v > -C.SLIDE_PUSH_SPEED:
			v -= C.SLIDE_ACCEL
	if right:
		p.facing_left = false
		if v < C.SLIDE_PUSH_SPEED:
			v += C.SLIDE_ACCEL
	p.xsp = v
	if p.grounded:
		p.gsp = v


## vx del original: en el suelo manda gsp.
func _speed(p: Player) -> int:
	return p.gsp if p.grounded else p.xsp


func _launch(p: Player, side: int) -> void:
	leave_ground(p)
	p.xsp = side * C.SLIDE_EXIT_SPEED
	p.gsp = p.xsp
	p.ysp = C.SLIDE_EXIT_YSP


func _is_exit() -> bool:
	return piece == Piece.EXIT_RIGHT or piece == Piece.EXIT_LEFT


## Las salidas son marcadores que nunca se ven (A1 #2083; A2 #2264).
func layout_ids() -> Array:
	return [] if _is_exit() else [id]


func visible_parts() -> Array:
	return [] if _is_exit() else super.visible_parts()
