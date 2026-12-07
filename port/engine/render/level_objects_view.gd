class_name LevelObjectsView
extends Node2D
## Objetos del nivel dibujados con sus sprites originales (A21).
##
## SOLO DIBUJO: lee el estado de los objetos y del nivel y nunca escribe en
## ellos. Con o sin vista, la física, el orden de los ticks y los replays son
## idénticos. setup(level) arma los sprites; tick() se llama después de cada
## tick del nivel (level.ticked, como el parallax).
##
## Un Sprite2D por objeto (no un _draw por lotes): Godot solo vuelve a enviar
## lo que cambia, cada objeto lleva su propio z_index de capa y las pruebas
## pueden mirar cada sprite. Un _draw único tendría que redibujar todo cada vez
## que cambia un cuadro (los anillos cambian cada 7 ticks).
##
## Datos: animations.json y el manifiesto, con PlayerAnimationData (caché por
## object_handle, compartida). El object_handle y la capa de cada objeto salen
## del layout del nivel (level.layout_path), por id: los objetos del motor no
## necesitan guardarlos.
##
## Regla de visibilidad (docs/DECISIONES.md, A21). El layout y animations.json
## no traen la bandera "visible al inicio" del .mfa, así que sale del kind y de
## los eventos:
## - HIDDEN_KINDS no se dibujan nunca (disparadores, cambiadores de capa,
##   marcadores de inicio y agua); los anillos gigantes son kind "trigger" pero
##   se dibujan desde level.giant_rings.
## - De lo inerte (sin objeto en el motor) no se dibujan los enemigos y
##   peligros (jefes y cinemáticas sin portar), las plataformas que son
##   sensores (HIDDEN_BEHAVIORS) ni HIDDEN_OBJECTS.
## - Nada que no esté active y loaded.
##
## Posición: (x, y) del layout es el hotspot (como los Active de
## level_decor.gd). Los objetos del motor guardan el centro de la imagen del
## layout (convención de ObjectLoader); aquí se deshace esa cuenta.
##
## Los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd), como en player_animator.gd.

const MANIFEST := "res://assets/final_fall/images/manifest.json"
const IMAGES_DIR := "res://assets/final_fall/images/"

## kind del layout que nunca se dibuja.
const HIDDEN_KINDS := ["trigger", "layer_switcher", "start_marker", "water"]
## kind de lo inerte que no se dibuja (jefes y cinemáticas sin portar).
const HIDDEN_INERT_KINDS := ["enemy", "hazard"]
## params.behavior de plataformas que en el original son sensores sin dibujo
## (imágenes de máscara lisa: 1702, 2371, 4434, 4432 y el rombo 1381, que F9
## #1909 / F10 #1824 hacen invisible).
const HIDDEN_BEHAVIORS := ["speed_ramp", "speed_ramp_long", "speed_ramp_mirror",
	"corkscrew_collision", "rotate_hang"]
## Objetos ocultos al cargar: F10 #2137 los hace reaparecer.
const HIDDEN_OBJECTS := ["eggman chase big"]

## z de los objetos sin capa de LevelDecor (la del jugador).
const DEFAULT_Z := 0


## Estado de dibujo de un sprite.
class Entry:
	extends RefCounted
	var sprite: Sprite2D = null
	## Id del layout (-1 = creado en tiempo de ejecución): orden de dibujo.
	var order := -1
	var data: PlayerAnimationData = null
	var anim := -1
	var direction := -1
	var frame := 0
	var accumulator := 0
	var loops := 0
	var finished := false
	## Última pasada de tick() que lo vio.
	var seen := 0


## Cuántos sprites hay creados (visibles o no).
var sprite_count := 0

var _level: Level = null
## id del layout -> entrada de "objects".
var _layout := {}
## índice de capa del layout -> z_index.
var _layer_z := {}
var _images := {}
## object_handle -> PlayerAnimationData (null si no está en animations.json).
var _data := {}
## clave -> Entry.
var _entries := {}
var _pass := 0


## Arma los sprites del nivel cargado y deja la vista en su estado inicial.
## Devuelve false (con push_error) si el nivel no tiene un layout cargado.
func setup(level: Level) -> bool:
	clear()
	if level == null or not level.loaded or not level.has_layout:
		push_error("LevelObjectsView.setup: el nivel no está cargado con layout")
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(level.layout_path))
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if typeof(data) != TYPE_DICTIONARY or typeof(manifest) != TYPE_DICTIONARY:
		push_error("LevelObjectsView.setup: no se pudo leer %s o %s" % [level.layout_path, MANIFEST])
		return false
	_level = level
	_images = manifest["images"]
	for l: Dictionary in data.get("layers", []):
		var spec: Variant = LevelDecor.LAYER_SPEC.get(str(l.get("name", "")))
		if spec != null:
			_layer_z[int(l["index"])] = int(spec["z"])
	for e: Dictionary in data.get("objects", []):
		_layout[int(e["id"])] = e
	tick()
	_sort_children()
	return true


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_entries.clear()
	_layout.clear()
	_layer_z.clear()
	_data.clear()
	_level = null
	sprite_count = 0


## Un tick de dibujo: lee el nivel y actualiza los sprites.
func tick() -> void:
	if _level == null or not is_instance_valid(_level):
		return
	_pass += 1
	for list: Array in [_level.rings, _level.springs, _level.spikes, _level.monitors, _level.spiked_rams,
			_level.knux_rocks, _level.badniks, _level.lamp_posts, _level.platforms]:
		for o: LevelObject in list:
			_put_object(o, o.active and o.loaded)
	for bp: BossPlatform in _level.boss_platforms:
		# F9 #5: reaparecen al activarse el grupo 214 (empieza el jefe).
		_put_object(bp, _level.act_end != null and _level.act_end._boss_requested)
	for r: GiantRing in _level.giant_rings:
		_put_at_hotspot(r.get_instance_id(), r.id, r.x, r.y, r.active)
	for e: Dictionary in _level.inert_objects:
		var id := int(e["id"])
		if _inert_visible(id):
			_put_at_hotspot("inert%d" % id, id, int(e["x"]), int(e["y"]), true)
	_drop_unseen()


## Sprite de la clave (para pruebas): instance_id del objeto, "inertN", ...
func sprite_of(key: Variant) -> Sprite2D:
	var e: Entry = _entries.get(key)
	return e.sprite if e != null else null


func visible_count() -> int:
	var n := 0
	for e: Entry in _entries.values():
		if e.sprite.visible:
			n += 1
	return n


func _inert_visible(id: int) -> bool:
	var e: Variant = _layout.get(id)
	if e == null:
		return false
	var kind := str(e["kind"])
	if kind in HIDDEN_KINDS or kind in HIDDEN_INERT_KINDS or str(e["object"]) in HIDDEN_OBJECTS:
		return false
	return not str((e["params"] as Dictionary).get("behavior", "")) in HIDDEN_BEHAVIORS


## Objeto del motor con (x, y) = centro de la imagen del layout.
func _put_object(o: LevelObject, show: bool) -> void:
	var le: Variant = _layout.get(o.id)
	if le == null:
		return
	var off := _center_offset(int(le["image"]))
	_put_at_hotspot(o.get_instance_id(), o.id, o.x - off.x, o.y - off.y, show)


## Objeto del layout id con su hotspot en (px, py).
func _put_at_hotspot(key: Variant, id: int, px: int, py: int, show: bool, anim := 0, direction := 0) -> void:
	var le: Variant = _layout.get(id)
	if le == null:
		return
	_draw_entry(key, id, int(le["object_handle"]), int(le["layer"]), px, py, show, anim, direction)


## Hotspot -> centro, como ObjectLoader: c = p - h + (tamaño + 1) / 2.
func _center_offset(image: int) -> Vector2i:
	var img: Variant = _images.get(str(image))
	if img == null:
		return Vector2i.ZERO
	return Vector2i((int(img["width"]) + 1) / 2 - int(img["hotspot"][0]),
		(int(img["height"]) + 1) / 2 - int(img["hotspot"][1]))


## Crea o actualiza el sprite de key y avanza su animación.
func _draw_entry(key: Variant, order: int, handle: int, layer: int, px: int, py: int, show: bool,
		anim: int, direction: int) -> Entry:
	var e: Entry = _entries.get(key)
	if e == null:
		e = Entry.new()
		e.order = order
		e.data = _data_for(handle)
		e.sprite = Sprite2D.new()
		e.sprite.centered = false
		e.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		e.sprite.z_index = int(_layer_z.get(layer, DEFAULT_Z))
		add_child(e.sprite)
		_entries[key] = e
		sprite_count += 1
	e.seen = _pass
	e.sprite.visible = show and e.data != null
	if not e.sprite.visible:
		# Al volver a mostrarse empieza de nuevo, como un objeto recargado.
		e.anim = -1
		return e
	_animate(e, anim, direction)
	e.sprite.position = Vector2(px, py)
	return e


## Elige animación y dirección, avanza la imagen y pone textura y hotspot.
func _animate(e: Entry, anim: int, direction: int) -> void:
	if not e.data.has_animation(anim):
		anim = e.data.animation_indices()[0]
	var d := e.data.get_direction(anim, direction)
	if d == null:
		d = e.data.get_direction(anim, e.data.directions(anim)[0])
	if anim != e.anim:
		# Como PlayerAnimator: en el tick del cambio no se avanza.
		e.anim = anim
		e.frame = 0
		e.accumulator = 0
		e.loops = 0
		e.finished = false
	elif not e.finished:
		_advance(e, d)
	e.direction = d.direction
	var f := mini(e.frame, d.frame_count() - 1)
	e.sprite.texture = d.textures[f]
	e.sprite.offset = Vector2(-d.hotspots[f])


## Acumulador de imágenes de PlayerAnimator (ESTIMADO allí: B7, sección 2).
func _advance(e: Entry, d: PlayerAnimationData.Direction) -> void:
	var count := d.frame_count()
	e.accumulator += clampi(d.speed, 0, PlayerAnimator.SPEED_MAX)
	while e.accumulator >= PlayerAnimator.FRAME_STEP:
		e.accumulator -= PlayerAnimator.FRAME_STEP
		if e.frame + 1 < count:
			e.frame += 1
			continue
		if d.repeat > 0:
			e.loops += 1
			if e.loops >= d.repeat:
				e.finished = true
				e.accumulator = 0
				return
		e.frame = clampi(d.repeat_frame, 0, count - 1)


func _data_for(handle: int) -> PlayerAnimationData:
	if not _data.has(handle):
		_data[handle] = PlayerAnimationData.for_object(handle)
	return _data[handle]


## Borra los sprites de lo que ya no está en el nivel.
func _drop_unseen() -> void:
	var gone: Array = []
	for key: Variant in _entries:
		if (_entries[key] as Entry).seen != _pass:
			gone.append(key)
	for key: Variant in gone:
		var e: Entry = _entries[key]
		remove_child(e.sprite)
		e.sprite.free()
		_entries.erase(key)
		sprite_count -= 1


## Dentro de una capa, Fusion dibuja en orden de instancia (id del layout).
func _sort_children() -> void:
	var list := _entries.values()
	list.sort_custom(func(a: Entry, b: Entry) -> bool: return a.order < b.order)
	for i in list.size():
		move_child((list[i] as Entry).sprite, i)
