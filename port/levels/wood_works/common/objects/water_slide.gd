extends ZoneObject
## Corrientes de agua: `Rushing water` (a la derecha), `Rushing water 2` (a la
## izquierda) y sus salidas (A1 #1610-#1618; A2 #1787-#1795).
##
## Decisión de Zuy (2026-12-27), que sustituye a wood-works-objetos.md §7: se
## comportan como el aceite de Oil Ocean (OilSlides de s2.asm) y la arena de
## Sandopolis (sub_730C de sonic3k.asm). Solo actúan en el suelo, llevan gsp a
## 8 px/tick, no dejan rodar y no lanzan al acabarse.
##
## Cada pieza es un objeto, pero las reglas miran todas a la vez: las aplica el
## primero del grupo.

const TRIGGER_TYPES: Array[String] = []

enum Piece { RIGHT, LEFT, EXIT_RIGHT, EXIT_LEFT }

const PIECES := {
	"Rushing water": Piece.RIGHT,
	"Rushing water 2": Piece.LEFT,
	"WaterSlideRightEnd": Piece.EXIT_RIGHT,
	"WaterslideLeftEnd": Piece.EXIT_LEFT,
}


## Entrada de quien va en la corriente: sin abajo no rueda, no se agacha ni
## carga el Spin Dash. Envuelve la fuente del jugador solo mientras se desliza.
class SlideInput:
	extends InputSource
	var inner: InputSource

	func _init(p_inner: InputSource) -> void:
		inner = p_inner

	func poll() -> InputState:
		var state := inner.poll().duplicate_state()
		state.down = false
		return state


## Lo que comparten las piezas de un acto.
class Slides:
	## [Piece, Rect2i] de cada corriente.
	var zones: Array = []
	## Jugadores que se deslizan: id de instancia -> Player.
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
		# Las salidas no hacen nada: se reclaman para que no se dibujen.
		if not o._is_exit():
			var box := C.SLIDE_RIGHT_BOX if o.piece == Piece.RIGHT else C.SLIDE_LEFT_BOX
			shared.zones.append([o.piece, Rect2i(Vector2i(o.x, o.y) + box.position, box.size)])
		inert.erase(e)
		out.append(o)
	if not out.is_empty():
		out[0]._leader = true
	return out


## true mientras la corriente arrastre a ese jugador (para su pose).
func is_sliding(p: Player) -> bool:
	return slides.riders.has(p.get_instance_id())


## x nunca cambia tras claim().
func gone_is_static() -> bool:
	return true


## Invisible o no, la corriente se aplica aunque la cámara esté lejos; el dibujo
## solo se actualiza cerca de la vista.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	if _is_exit():
		return Vector2i(spawn_x, spawn_x)
	var box := C.SLIDE_RIGHT_BOX if piece == Piece.RIGHT else C.SLIDE_LEFT_BOX
	return Vector2i(x + box.position.x, x + box.end.x)


func reset_spawn() -> void:
	super.reset_spawn()
	for p: Variant in slides.riders.values():
		if is_instance_valid(p):
			_release(p)
	slides.riders.clear()


func step(level: Node) -> void:
	if not _leader:
		return
	for p: Player in level.players:
		_step_player(p)


func _step_player(p: Player) -> void:
	var right := false
	var left := false
	if p.grounded and not (p.dead or p.hurt or p.drowning):
		var body := LevelTriggers.player_box(p)
		for zone: Array in slides.zones:
			if body.intersects(zone[1]):
				right = right or zone[0] == Piece.RIGHT
				left = left or zone[0] == Piece.LEFT
	if not (right or left):
		if is_sliding(p):
			_release(p)
			slides.riders.erase(p.get_instance_id())
		return
	_capture(p)
	var side := 1 if right else -1
	# Donde se cruzan las dos corrientes sigue hacia donde ya iba.
	if right and left:
		side = signi(p.gsp) if p.gsp != 0 else (-1 if p.facing_left else 1)
	_push(p, side)


func _capture(p: Player) -> void:
	slides.riders[p.get_instance_id()] = p
	p.sliding = true
	if p.input_source != null and not p.input_source is SlideInput:
		p.input_source = SlideInput.new(p.input_source)
	if p.rolling:
		p.stand_up()
	if p.spindash:
		p.sound_stopped.emit(SampleNames.SPINDASH)
	p.spindash = false
	p.spindash_counter = 0
	p.ducking = false
	p.skidding = false
	p.pushing = false
	p.character.cancel_charge()
	p.move_lock = maxi(p.move_lock, C.SLIDE_MOVE_LOCK)


func _release(p: Player) -> void:
	p.sliding = false
	if p.input_source is SlideInput:
		p.input_source = (p.input_source as SlideInput).inner


## En contra de la corriente se para en seco; a favor y más rápido, no frena.
func _push(p: Player, side: int) -> void:
	var v := p.gsp * side
	if v < 0:
		v = 0
	elif v < C.SLIDE_PUSH_SPEED:
		v = mini(v + C.SLIDE_ACCEL, C.SLIDE_PUSH_SPEED)
	p.gsp = v * side
	p.facing_left = side < 0
	PlayerGround.traction(p)


func _is_exit() -> bool:
	return piece == Piece.EXIT_RIGHT or piece == Piece.EXIT_LEFT


## Las salidas son marcadores que nunca se ven (A1 #2083; A2 #2264).
func layout_ids() -> Array:
	return [] if _is_exit() else [id]


func visible_parts() -> Array:
	if _is_exit() or not near_view:
		return []
	return super.visible_parts()
