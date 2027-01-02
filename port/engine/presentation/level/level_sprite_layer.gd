class_name LevelSpriteLayer
extends Node2D
## Sprites animados de LevelObjectsView: uno por clave, con su orden, tinta,
## animación y culling. Qué se dibuja y dónde lo decide la subclase.

## Imágenes del .mfa sustituidas por arte propio (número de imagen -> PNG).
## A71: la caja Super (712) y su icono (107) muestran la esmeralda dorada del HUD.
const IMAGE_OVERRIDES := {
	712: "res://assets/ui/hud/caja_super.png",
	107: "res://assets/ui/hud/efecto_super.png",
}

## z de los objetos sin capa de LevelDecor (la del jugador).
# ESTIMADO: capa de los objetos creados en juego (DECISIONES.md, A21).
const DEFAULT_Z := 0
## Active 53 (F9 #2118 / F10 #2036: code=57, Bring to Front): mitad delantera
## del sacacorchos horizontal. Se dibuja en z = -1 (MiddleFront) aunque el
## layout (Acto 2 id 275) la ponga en capa 1, y después de PlayerEffects para
## tapar al jugador y sus escudos cuando su z_index pasa a -1 (A45).
const HANDLE_CORKSCREW_FRONT := 958
const CORKSCREW_FRONT_Z := -1
## A202: Tails ('Active 5') se dibuja justo encima del Tornado ('Active object 15') del
## final de Final Fall 2, en la misma capa; el layout los trae al revés.
const HANDLE_ENDING_TAILS := 1342
const HANDLE_ENDING_TORNADO := 1341
## Quién espera en el Tornado, por personaje del nivel (F10 #9-#11): Tails
## (animación 0) y, si se juega con Tails, Sonic de pie (animación 11).
const ENDING_COMPANION_ANIMS := [0, 11, 0]
## z de la capa del layout: valor por defecto de _draw_entry.
const Z_FROM_LAYER := 1 << 30
## Detrás del decorado de la capa Middle (ZoneRules.behind_scenery).
const BEHIND_SCENERY_Z := -3
## Fusion: dirección 0 = derecha, 16 = izquierda.
const DIR_RIGHT := 0
const DIR_LEFT := 16
## Animación base de cualquier objeto.
const ANIM_BASE := 0


## Estado de dibujo de un sprite.
class Entry:
	extends RefCounted
	var sprite: Sprite2D = null
	var handle := -1
	## Id del layout (-1 = creado en tiempo de ejecución): orden de dibujo.
	var order := -1
	var data: PlayerAnimationData = null
	## Alcance de sus imágenes desde el hotspot, en px.
	var reach := 0
	var anim := -1
	var direction := -1
	var frame := 0
	var accumulator := 0
	var loops := 0
	var finished := false
	## true = se debe dibujar (aunque el culling lo oculte).
	var shown := false
	## Pasada en la que se avanzó la animación por última vez.
	var advanced_at := 0
	## Última pasada de tick() que lo vio.
	var seen := 0
	## Caché de propiedades del Sprite2D y de la dirección de animación.
	var vis := false
	var z := 0
	var pos_x := 0
	var pos_y := 0
	var pos_set := false
	var req_anim := -1
	var req_dir := -1
	var dir_data: PlayerAnimationData.Direction = null
	var drawn_frame := -1
	var drawn_dir: PlayerAnimationData.Direction = null
	var centered_tex: Texture2D = null
	var persistent := false
	## true = va al final de la vista (front: true), conservado tras _sort_children().
	var front := false
	## true = ya se buscó su hueco en el decorado (_tuck_behind_cover).
	var cover_checked := false


## Número de imagen -> textura sustituta ya cargada (caché compartida).
static var _override_textures := {}


## Textura final de una imagen: la sustituta de IMAGE_OVERRIDES si existe, o
## fallback si se usa la original del .mfa.
static func texture_for_image(image_id: int, fallback: Texture2D) -> Texture2D:
	if not IMAGE_OVERRIDES.has(image_id):
		return fallback
	if not _override_textures.has(image_id):
		var path: String = IMAGE_OVERRIDES[image_id]
		var tex: Texture2D = load(path)
		if tex == null:
			push_error("LevelObjectsView: no se pudo cargar %s" % path)
			return fallback
		_override_textures[image_id] = tex
	return _override_textures[image_id]


## false = sin culling por cámara (pruebas y mediciones).
var culling := true
## Cuántos sprites hay creados (visibles o no), sin contar los efectos.
var sprite_count := 0
## Decorado ya montado en cuyas capas se meten las piezas con "behind_cover"
## (null = se dibujan como las demás).
var decor: LevelDecor = null

## id del layout -> entrada de "objects".
var _layout := {}
## índice de capa del layout -> z_index.
var _layer_z := {}
var _images := {}
## Carpeta de la que salen las animaciones de los objetos del nivel.
var _assets_dir := PlayerAnimationData.SHARED_DIR
## object_handle -> PlayerAnimationData (null si no está en animations.json).
var _data := {}
## clave -> Entry.
var _entries := {}
var _pass := 0
## object_handle -> alcance de sus imágenes.
var _reach := {}
## Rectángulo de la vista ampliado con el margen de culling.
var _near_rect := Rect2i()
## Claves de entradas transitorias (lost_rings, proyectiles, destellos, etc.).
var _transient: Array = []


func _ensure_entry(key: Variant, order: int, handle: int, z: int, persistent: bool) -> Entry:
	var e: Entry = _entries.get(key)
	if e == null:
		e = Entry.new()
		e.order = order
		e.persistent = persistent
		e.sprite = Sprite2D.new()
		e.sprite.centered = false
		e.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		e.sprite.visible = false
		e.vis = false
		e.z = z
		e.sprite.z_index = z
		add_child(e.sprite)
		_entries[key] = e
		sprite_count += 1
		if not persistent:
			_transient.append(key)
	elif persistent and not e.persistent:
		e.persistent = true
		_transient.erase(key)
	if handle != e.handle:
		_set_entry_handle(e, handle, z)
	return e


func _set_entry_handle(e: Entry, handle: int, z: int) -> void:
	e.handle = handle
	if z != e.z:
		e.z = z
		e.sprite.z_index = z
	BlendTable.apply_blend(e.sprite, handle)
	e.data = _data_for(handle)
	e.reach = _reach.get(handle, 0)
	e.anim = -1
	e.req_anim = -1
	e.req_dir = -1
	e.dir_data = null
	e.drawn_frame = -1
	e.drawn_dir = null
	e.centered_tex = null


func _show_entry(e: Entry, px: int, py: int, anim: int, direction: int, z: int,
		speed_override := -1) -> void:
	if z != e.z:
		e.z = z
		e.sprite.z_index = z
	if not e.vis:
		e.vis = true
		e.sprite.visible = true
	_animate(e, anim, direction, speed_override)
	if not e.pos_set or px != e.pos_x or py != e.pos_y:
		e.pos_x = px
		e.pos_y = py
		e.pos_set = true
		e.sprite.position = Vector2(px, py)


## Objeto creado en juego, con la imagen centrada en (px, py) (el centro de su
## caja de contacto).
# ESTIMADO: centrado de proyectiles, anillos perdidos y destellos
# (DECISIONES.md, A21).
func _put_centered(key: Variant, handle: int, px: int, py: int, show: bool) -> void:
	_center(_draw_entry(key, -1, handle, -1, px, py, show, ANIM_BASE, DIR_RIGHT))


func _center(e: Entry) -> void:
	if e.vis and e.sprite.texture != null and e.centered_tex != e.sprite.texture:
		e.centered_tex = e.sprite.texture
		e.sprite.offset = -(e.sprite.texture.get_size() / 2.0).floor()


## Objeto del layout id con su hotspot en (px, py).
func _put_at_hotspot(key: Variant, id: int, px: int, py: int, show: bool,
		anim := 0, direction := 0, persistent := false, speed_override := -1) -> void:
	var le: Variant = _layout.get(id)
	if le == null:
		return
	_draw_entry(key, id, int(le["object_handle"]), int(le["layer"]), px, py, show, anim, direction,
		Z_FROM_LAYER, persistent, speed_override)


## Hotspot de un objeto del motor (que guarda el centro de su imagen del layout).
func _hotspot_of(o: LevelObject) -> Vector2i:
	var le: Variant = _layout.get(o.id)
	if le == null:
		return Vector2i(o.x, o.y)
	return Vector2i(o.x, o.y) - _center_offset(int(le["image"]))


## object_handle del objeto id del layout (-1 si no está).
func _handle_of(id: int) -> int:
	var le: Variant = _layout.get(id)
	return -1 if le == null else int(le["object_handle"])


## Hotspot -> centro, como ObjectLoader: c = p - h + (tamaño + 1) / 2.
func _center_offset(image: int) -> Vector2i:
	var img: Variant = _images.get(str(image))
	if img == null:
		return Vector2i.ZERO
	return Vector2i((int(img["width"]) + 1) / 2 - int(img["hotspot"][0]),
		(int(img["height"]) + 1) / 2 - int(img["hotspot"][1]))


## z_index de un sprite: la mitad delantera del sacacorchos manda; después el
## override (rana escondida) y, si no hay, el de la capa del layout.
func _z_of(layer: int, handle: int, z_override: int) -> int:
	if handle == HANDLE_CORKSCREW_FRONT:
		return CORKSCREW_FRONT_Z
	if z_override != Z_FROM_LAYER:
		return z_override
	return int(_layer_z.get(layer, DEFAULT_Z))


## Crea o actualiza el sprite de key y avanza su animación.
func _draw_entry(key: Variant, order: int, handle: int, layer: int, px: int, py: int, show: bool,
		anim: int, direction: int, z_override := Z_FROM_LAYER, persistent := false,
		speed_override := -1) -> Entry:
	var z := _z_of(layer, handle, z_override)
	var e := _ensure_entry(key, order, handle, z, persistent)
	e.seen = _pass
	e.shown = show and e.data != null
	if not e.shown:
		# Al volver a mostrarse empieza de nuevo, como un objeto recargado.
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		if z != e.z:
			e.z = z
			e.sprite.z_index = z
		e.anim = -1
		return e
	if culling and not _near(px, py, e.reach):
		# Fuera de la vista no se avanza, pero se anota cuándo empezó cada
		# animación para que al volver tenga la misma fase que sin culling.
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		if z != e.z:
			e.z = z
			e.sprite.z_index = z
		if anim != e.anim:
			_start(e, anim)
		return e
	_show_entry(e, px, py, anim, direction, z, speed_override)
	return e


## Primera imagen de la animación anim.
func _start(e: Entry, anim: int) -> void:
	e.anim = anim
	e.frame = 0
	e.accumulator = 0
	e.loops = 0
	e.finished = false
	e.advanced_at = _pass


## Elige animación y dirección, avanza la imagen y pone textura y hotspot.
func _animate(e: Entry, anim: int, direction: int, speed_override := -1) -> void:
	var d := e.dir_data
	if d == null or anim != e.req_anim or direction != e.req_dir:
		var index := anim if e.data.has_animation(anim) else int(e.data.animation_indices()[0])
		d = e.data.get_direction(index, direction)
		if d == null:
			d = e.data.get_direction(index, e.data.directions(index)[0])
		e.req_anim = anim
		e.req_dir = direction
		e.dir_data = d
	if anim != e.anim:
		# Como PlayerAnimator: en el tick del cambio no se avanza.
		_start(e, anim)
	elif not e.finished:
		# Los ticks que pasó fuera de la vista se recuperan de una vez, para
		# que, por ejemplo, los anillos sigan en fase entre sí.
		var dt := _pass - e.advanced_at
		if dt > 0:
			_advance(e, d, dt, speed_override)
	e.advanced_at = _pass
	e.direction = d.direction
	var f := mini(e.frame, d.frame_count() - 1)
	if f != e.drawn_frame or d != e.drawn_dir:
		e.drawn_frame = f
		e.drawn_dir = d
		e.centered_tex = null
		e.sprite.texture = texture_for_image(d.images[f], d.textures[f])
		e.sprite.offset = Vector2(-d.hotspots[f])


## Acumulador de imágenes de PlayerAnimator (ESTIMADO allí: B7, sección 2),
## para ticks ticks de una vez. speed_override >= 0 sustituye d.speed (0 pausa).
func _advance(e: Entry, d: PlayerAnimationData.Direction, ticks: int,
		speed_override := -1) -> void:
	var count := d.frame_count()
	var spd := d.speed if speed_override < 0 else speed_override
	if count <= 1 or spd <= 0:
		return
	e.accumulator += clampi(spd, 0, PlayerAnimator.SPEED_MAX) * ticks
	var steps := e.accumulator / PlayerAnimator.FRAME_STEP
	e.accumulator %= PlayerAnimator.FRAME_STEP
	if steps == 0:
		return
	var back := clampi(d.repeat_frame, 0, count - 1)
	var target := e.frame + steps
	if target < count:
		e.frame = target
		return
	# Pasó la última imagen: cuántas veces y en cuál quedó.
	var over := target - count
	var cycle := count - back
	if d.repeat > 0:
		e.loops += 1 + over / cycle
		if e.loops >= d.repeat:
			e.finished = true
			e.accumulator = 0
			e.frame = count - 1
			return
	e.frame = back + over % cycle


func _data_for(handle: int) -> PlayerAnimationData:
	if not _data.has(handle):
		_data[handle] = PlayerAnimationData.for_object(handle, _animations_path(),
				ZoneRules.manifest_of(_assets_dir))
		_reach[handle] = _reach_of(_data[handle])
	return _data[handle]


func _animations_path() -> String:
	return _assets_dir.path_join("animations.json")


static func _reach_of(data: PlayerAnimationData) -> int:
	var reach := 0
	if data == null:
		return reach
	for anim: int in data.animation_indices():
		for direction: int in data.directions(anim):
			var d := data.get_direction(anim, direction)
			for i in d.frame_count():
				var h := d.hotspots[i]
				var size := Vector2i(texture_for_image(d.images[i], d.textures[i]).get_size())
				reach = maxi(reach, maxi(maxi(absi(h.x), absi(size.x - h.x)), maxi(absi(h.y), absi(size.y - h.y))))
	return reach


## (px, py) a menos de reach px del rectángulo de la vista ampliado.
func _near(px: int, py: int, reach: int) -> bool:
	return px >= _near_rect.position.x - reach and px < _near_rect.end.x + reach \
		and py >= _near_rect.position.y - reach and py < _near_rect.end.y + reach


## Oculta una entrada sin destruir su sprite ni alterar el orden del árbol.
func _hide_entry(e: Entry) -> void:
	e.shown = false
	e.anim = -1
	if e.vis:
		e.sprite.visible = false
		e.vis = false


## Mete el sprite en la capa del decorado, detrás de la pieza maciza que tapa
## root (prefiriendo una que no tape clear). Se busca una sola vez por entrada.
## El z pasa a ser absoluto: es el de la capa, y dentro de él manda el orden del árbol.
func _tuck_behind_cover(e: Entry, layer: int, root: Rect2i, clear: Rect2i = Rect2i()) -> void:
	if e.cover_checked or decor == null:
		return
	e.cover_checked = true
	var slot := decor.slot_before_cover(layer, root, clear)
	if slot == null:
		return
	_move_to_slot(e, slot)


## Mete un pincho fijo detrás del decorado de su suelo, usando la tira de su
## base (encogida 2 px en los bordes laterales para no enganchar paredes
## contiguas) y evitando piezas que tapen la punta.
func _tuck_spike_behind_cover(e: Entry, layer: int, direction: String, le: Dictionary, img: Dictionary) -> void:
	if e.cover_checked or decor == null:
		return
	var w := int(img["width"])
	var h := int(img["height"])
	var left := int(le["x"]) - int(img["hotspot"][0])
	var top := int(le["y"]) - int(img["hotspot"][1])
	var base: Rect2i
	var tip: Rect2i
	match direction:
		"up":
			base = Rect2i(left + 2, top + h - 2, maxi(1, w - 4), 4)
			tip = Rect2i(left + 2, top, maxi(1, w - 4), 3)
		"down":
			base = Rect2i(left + 2, top - 2, maxi(1, w - 4), 4)
			tip = Rect2i(left + 2, top + h - 3, maxi(1, w - 4), 3)
		"left":
			base = Rect2i(left + w - 2, top + 2, 4, maxi(1, h - 4))
			tip = Rect2i(left, top + 2, 3, maxi(1, h - 4))
		_:
			base = Rect2i(left - 2, top + 2, 4, maxi(1, h - 4))
			tip = Rect2i(left + w - 3, top + 2, 3, maxi(1, h - 4))
	_tuck_behind_cover(e, layer, base, tip)


## Mete el sprite en la capa del decorado en el sitio que le da su orden de
## instancia del .mfa (el "draw_order" del decorado): delante de las piezas
## anteriores y detrás de las posteriores. Se busca una sola vez por entrada. Si
## ninguna pieza es posterior, se queda en la vista, que ya va delante.
func _tuck_at_order(e: Entry, layer: int, order: int) -> void:
	if e.cover_checked or decor == null:
		return
	e.cover_checked = true
	var node: Node2D = decor.layer_nodes.get(layer)
	if node == null:
		return
	for piece: Node in node.get_children():
		if not (piece is Sprite2D and int(piece.get_meta("draw_order", -1)) > order):
			continue
		# El mismo hueco que usa LevelDecor.slot_before_cover.
		if not piece.has_meta("slot"):
			var gap := Node2D.new()
			node.add_child(gap)
			node.move_child(gap, piece.get_index())
			piece.set_meta("slot", gap)
		var slot: Node2D = piece.get_meta("slot")
		# Dentro del hueco también manda el orden de instancia.
		var at := 0
		for other: Node in slot.get_children():
			if int(other.get_meta("draw_order", -1)) > order:
				break
			at += 1
		e.sprite.set_meta("draw_order", order)
		_move_to_slot(e, slot)
		slot.move_child(e.sprite, at)
		return


func _move_to_slot(e: Entry, slot: Node2D) -> void:
	remove_child(e.sprite)
	e.sprite.z_as_relative = false
	slot.add_child(e.sprite)


## Libera una entrada y su Sprite2D.
func _free_entry(key: Variant, e: Entry) -> void:
	e.sprite.get_parent().remove_child(e.sprite)
	e.sprite.free()
	_entries.erase(key)
	sprite_count -= 1


## Borra los sprites transitorios de lo que ya no está en el nivel.
func _drop_unseen() -> void:
	var i := _transient.size() - 1
	while i >= 0:
		var key: Variant = _transient[i]
		var e: Entry = _entries.get(key)
		if e == null:
			_transient.remove_at(i)
		elif e.seen != _pass:
			_free_entry(key, e)
			_transient.remove_at(i)
		i -= 1


## Dentro de una capa, Fusion dibuja en orden de instancia (id del layout).
func _sort_children() -> void:
	# Las metidas en el decorado ya tienen su sitio.
	var list := _entries.values().filter(func(e: Entry) -> bool: return e.sprite.get_parent() == self)
	list.sort_custom(func(a: Entry, b: Entry) -> bool: return a.order < b.order)
	for i in list.size():
		move_child((list[i] as Entry).sprite, i)
	for tails: Entry in list:
		if tails.handle != HANDLE_ENDING_TAILS:
			continue
		for tornado: Entry in list:
			# Solo baja en la lista: al moverlo a ese índice queda detrás del Tornado en el árbol.
			if tornado.handle == HANDLE_ENDING_TORNADO \
					and tails.sprite.get_index() < tornado.sprite.get_index():
				move_child(tails.sprite, tornado.sprite.get_index())
	# Las piezas marcadas con front: true van delante de su capa incluso tras ordenar.
	for e: Entry in list:
		if e.front:
			move_child(e.sprite, -1)
	# Active 53 va tras PlayerEffects para tapar escudos cuando el jugador está detrás.
	for e: Entry in list:
		if e.handle == HANDLE_CORKSCREW_FRONT:
			move_child(e.sprite, -1)
