class_name ObjectLoader
extends RefCounted
## Cargador de objetos del layout de un acto (bloque A6).
##
## Lee el layout de un acto (schema_version 1, lo genera el Ejecutor B) y el
## manifiesto de imágenes de su carpeta de datos (ZoneRules.assets_dir_of) para
## anclar cada objeto por su hotspot.
##
## - Instancia: ring, layer_switcher y spring de color red o yellow con
##   dirección conocida (Spring.supports).
## - A7: spikes con params.direction conocida (Spikes.supports) y monitor con
##   params.content conocido (Monitor.supports).
## - A8: un spring con params.pushable = true es un PushSpring (va en
##   springs); sus límites salen de los trigger pushspring_limit_left /
##   pushspring_limit_right, que siguen en la lista inerte.
## - A9: los enemigos con params.enemy_type en IMPLEMENTED_BADNIKS van en
##   badniks (make_badnik) y los checkpoint (Lamp Post) en lamp_posts.
## - A11: las plataformas con params.behavior en IMPLEMENTED_PLATFORMS van en
##   platforms (PlatformFall, MovingBlock y CrumblingBlock); los triggers
##   platform_fall_stop no tienen eventos en el .mfa y siguen inertes.
## - A15: los peligros con params.hazard_type en SpikedRam.HAZARD_TYPES van en
##   spiked_rams y las plataformas con behavior knuckles_breakable van en
##   knux_rocks.
## - A16: los trigger con params.trigger_type en LevelTriggers.SUPPORTED_TYPES
##   van en triggers (bg_*, fall_intro_lock/unlock, zone_secret,
##   knuckles_spring_filter) van en triggers, como los que pida el llamante
##   (ZoneRules.trigger_types); el resto de triggers siguen inertes.
## - A19a: los jefes los crean las reglas del acto a partir de la lista inerte y
##   de inert_params (ZoneRules.create_bosses); las platform boss_platform van en
##   boss_platforms para ZoneRules.create_arena_platform.
## - A129: una platform con behavior character_barrier ("Great! A WALL!")
##   solo existe para Knuckles: en el original se destruye al empezar el acto
##   si el personaje es Sonic o Tails (Acto 1 #2204/#2205, Acto 2 #2171/#2172:
##   GlobalVal B == 0 o == 1). Con otro personaje no se instancia, no queda
##   inerte y no se dibuja; con Knuckles va en platforms (CharacterBarrier). El
##   personaje llega por parámetro (Sonic por omisión): la simulación no lee
##   ajustes globales.
## - A19b: los trigger giant_ring van en giant_rings (GiantRing). Su
##   identificador sale de la X de los trigger special_ring_id_1..3 (aunque
##   estén fuera del mapa), que siguen como antes en la lista inerte o en los
##   descartes. Un anillo gigante fuera del mapa se descarta, salvo los de
##   GIANT_RING_POSITION_FIXES (A19c), que se mueven antes del filtro según el
##   frame_index del layout.
## - A287: el contenido de un monitor se corrige según el frame_index y el id
##   del layout con MONITOR_CONTENT_FIXES (Monitor_SuperForm id 148 del Acto 2
##   pasa a ser la pluma). El layout no se toca.
## - Todo lo demás (resortes azules, jefes, ...) va
##   a la lista inerte como {id, object, kind, x, y}: lo instanciarán bloques
##   posteriores.
## - Filtro fuera del mapa: descarta las entradas con (x, y) fuera de
##   [0, width_px) x [0, height_px) y cuenta los descartes por kind. No se
##   descartan los start_marker (puntos de inicio; el de Sonic de Final Fall 1
##   está en y = -931, sobre el mapa, a propósito). Los objetos que crea un
##   evento no están en "objects" (van en "skipped" con reason
##   event_create_ref), así que el filtro no los toca.
## - Todo sale ordenado por id.
## - Cualquier error (archivo, JSON, schema_version, clave que falta, imagen
##   que no está en el manifiesto) hace push_error y devuelve ok = false SIN
##   objetos: todo o nada, nunca un nivel a medias.
##
## Posición (convención de A6, ver la entrega): el layout da la posición del
## hotspot de la imagen de Fusion. El centro del objeto (x_pos / y_pos de S2)
## es el centro de la imagen: (x - hx + (w + 1) / 2, y - hy + (h + 1) / 2).
## Con ella la cara superior del resorte vertical (yo - 8 en el mapping de
## Obj41) coincide con el borde superior de la imagen del original. El
## cambiador de capa usa su rectángulo de imagen tal cual: (x - hx, y - hy) con
## el ancho y alto de params.

const C = preload("res://engine/physics_constants.gd")
const SCHEMA_VERSION := 1
const IMPLEMENTED_SPRING_COLORS := ["red", "yellow"]
## A9: params.enemy_type de los badniks portados (jefes, Fang, Eggman y la
## plantilla test_template siguen inertes).
const IMPLEMENTED_BADNIKS := ["motobug", "crabmeat", "buzzbomber", "shooter_bot", "frog", "butterfly", "asteron",
	"bouncy_rabbit", "bouncy_rabbit_baby", "bouncy_rabbit_baby_ground", "spiker_a", "spiker_b",
	"fire_ice_crab"]
## A11: params.behavior de las plataformas de la ruta de Sonic portadas.
const IMPLEMENTED_PLATFORMS := ["falling", "moving_block_1", "moving_block_2", "crumbling_block"]
## A14: params.part de los objetos goal que usa ActEnd (el resto, torretas y cañones del jefe,
## sigue inerte). El letrero del layout (y = -19) cae fuera del mapa y se descarta (#2087).
const END_GOAL_PARTS := ["signpost", "capsule", "capsule_base", "capsule_button", "capsule_door_left",
	"capsule_door_right", "capsule_animal"]
## A19b: marcadores Active 31, 32 y 33, en el orden de sus identificadores 0-2.
const SPECIAL_RING_MARKERS := ["special_ring_id_1", "special_ring_id_2", "special_ring_id_3"]


class Result:
	extends RefCounted
	var ok := false
	var width_px := 0
	var height_px := 0
	var rings: Array = []
	var switchers: Array = []
	var springs: Array = []
	## A7: pinchos de dirección conocida y monitores de contenido conocido.
	var spikes: Array = []
	var monitors: Array = []
	## A9: badniks con enemy_type portado y Lamp Posts.
	var badniks: Array = []
	var lamp_posts: Array = []
	## A14: piezas del fin de acto (kind goal con part en END_GOAL_PARTS): {id, object, part, x, y}
	## con la x, y del hotspot del layout. Las usa ActEnd.
	var goal_parts: Array = []
	## A14: plataformas del jefe (bossplatform, behavior boss_platform):
	## {id, object, x, y} con x, y en el centro de la imagen.
	var boss_platforms: Array = []
	## A14: X de los disparadores boss_camera_lock / boss_camera_min (-1 = no hay).
	var boss_lock_x := -1
	var boss_min_x := -1
	## A11: plataformas portadas (PlatformFall, MovingBlock, CrumblingBlock).
	var platforms: Array = []
	## A15: arietes con pinchos (Active 67 / 69) y Knux Rocks.
	var spiked_rams: Array = []
	var knux_rocks: Array = []
	## A16: disparadores portados (LevelTriggers.Trigger).
	var triggers: Array = []
	## A19b: anillos gigantes (GiantRing), ordenados por id.
	var giant_rings: Array = []
	## A35: sacacorchos y rampas (CorkscrewRamp), ya encadenados. Sus objetos
	## quedan además en inert (sin sprite propio).
	var ramps: Array = []
	## A191: piezas "roll_tunnel" del decorado (null = el acto no tiene túneles).
	var roll_tunnel: RollTunnel = null
	## {id, object, kind, x, y} de lo que no se instancia.
	var inert: Array = []
	## id -> params del layout de cada entrada de inert.
	var inert_params := {}
	## kind -> cantidad descartada por estar fuera del mapa.
	var discarded_by_kind := {}
	var discarded := 0


## Ruta del manifiesto de imágenes que corresponde a un layout.
static func manifest_path_for(layout_path: String) -> String:
	return ZoneRules.manifest_of(ZoneRules.assets_dir_of(layout_path))


# --- Estado de una carga (ObjectLoader.new() solo lo usa load_layout) -----

var _layout_path := ""
var _mpath := ""
var _images: Dictionary = {}
var _res: Result = null
var _empty: Result = null
var _failed := false
var _push_limits: Dictionary = {}
var _rabbit_turn_left: Array[Rect2i] = []
var _rabbit_turn_right: Array[Rect2i] = []
var _ring_markers: Array = []
var _ring_fixes: Dictionary = {}
var _monitor_fixes: Dictionary = {}
var _badnik_drops: Dictionary = {}
var _character: int = C.CHARACTER_SONIC
var _trigger_types: Array = []
var _keep_outside_map: Array = []
## tipo de objeto -> función que lo crea (ver _create_instance).
var _creators: Dictionary = {}


func _init() -> void:
	_push_limits = {"pushspring_limit_left": Rect2i(), "pushspring_limit_right": Rect2i()}
	_creators = {
		"ring": _create_ring,
		"spring": _create_spring,
		"spikes": _create_spikes,
		"monitor": _create_monitor,
		"enemy": _create_enemy,
		"checkpoint": _create_checkpoint,
		"platform": _create_platform,
		"hazard": _create_hazard,
		"trigger": _create_trigger,
		"layer_switcher": _create_layer_switcher,
	}


static func load_layout(layout_path: String, character: int = C.CHARACTER_SONIC,
		trigger_types: Array = [], keep_outside_map: Array = []) -> Result:
	return ObjectLoader.new().load(layout_path, character, trigger_types, keep_outside_map)


## Carga un layout en esta instancia (ver la documentación de la clase).
## trigger_types: disparadores propios del acto que también se guardan.
## keep_outside_map: nombres de objeto que se conservan aunque su punto quede fuera del mapa.
func load(layout_path: String, character: int = C.CHARACTER_SONIC,
		trigger_types: Array = [], keep_outside_map: Array = []) -> Result:
	_empty = Result.new()
	_layout_path = layout_path
	_character = character
	_trigger_types = trigger_types
	_keep_outside_map = keep_outside_map
	var data: Variant = _read_json(layout_path)
	if data == null:
		return _empty
	if not data is Dictionary:
		return _fail("%s: la raíz no es un objeto" % layout_path)
	var d: Dictionary = data
	if not d.has("schema_version") or int(d["schema_version"]) != SCHEMA_VERSION:
		return _fail("%s: schema_version %s (se espera %d)" % [layout_path, str(d.get("schema_version")), SCHEMA_VERSION])
	for k in ["width_px", "height_px", "objects"]:
		if not d.has(k):
			return _fail("%s: falta la clave '%s'" % [layout_path, k])
	if not d["objects"] is Array:
		return _fail("%s: 'objects' no es una lista" % layout_path)
	_mpath = manifest_path_for(layout_path)
	var mdata: Variant = _read_json(_mpath)
	if mdata == null:
		return _empty
	if not mdata is Dictionary or not (mdata as Dictionary).has("images"):
		return _fail("%s: falta la clave 'images'" % _mpath)
	_images = mdata["images"]

	_res = Result.new()
	_res.width_px = int(d["width_px"])
	_res.height_px = int(d["height_px"])
	var entries: Array = (d["objects"] as Array).duplicate()
	for e: Variant in entries:
		if not e is Dictionary:
			return _fail("%s: un objeto no es un diccionario" % layout_path)
		for k in ["id", "object", "kind", "x", "y", "params"]:
			if not (e as Dictionary).has(k):
				return _fail("%s: al objeto %s le falta '%s'" % [layout_path, str((e as Dictionary).get("id")), k])
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))

	if _scan_push_limits(entries):
		return _empty
	if _scan_rabbit_turns(entries):
		return _empty
	_scan_ring_markers(entries)
	_ring_fixes = C.GIANT_RING_POSITION_FIXES.get(int(d.get("frame_index", -1)), {})
	_monitor_fixes = C.MONITOR_CONTENT_FIXES.get(int(d.get("frame_index", -1)), {})
	_badnik_drops = C.HIDDEN_BADNIK_DROPS.get(int(d.get("frame_index", -1)), {})

	for e: Dictionary in entries:
		_process_entry(e)
		if _failed:
			return _empty
	CorkscrewRamp.link(_res.ramps)
	if _load_roll_tunnel(d):
		return _empty
	_res.ok = true
	return _res


## A8: rectángulos de imagen de los bloques límite del pushspring (el trigger
## sigue en la lista inerte). Devuelve true si falló.
func _scan_push_limits(entries: Array) -> bool:
	for e: Dictionary in entries:
		var tt := ""
		if e["params"] is Dictionary:
			tt = str((e["params"] as Dictionary).get("trigger_type", ""))
		if str(e["kind"]) != "trigger" or not _push_limits.has(tt):
			continue
		var tkey := str(int(e.get("image", -1)))
		if not _images.has(tkey):
			_fail("%s: la imagen %s del objeto %s no está en %s" % [_layout_path, tkey, str(e["id"]), _mpath])
			return true
		var timg: Dictionary = _images[tkey]
		_push_limits[tt] = Rect2i(int(e["x"]) - int(timg["hotspot"][0]), int(e["y"]) - int(timg["hotspot"][1]),
			int(timg["width"]), int(timg["height"]))
	return false


## A372: rectángulos de los topes rabbitright (rabbit_turn_left) y rabbitleft
## (rabbit_turn_right). Los triggers siguen en la lista inerte. true si falló.
func _scan_rabbit_turns(entries: Array) -> bool:
	_rabbit_turn_left = []
	_rabbit_turn_right = []
	for e: Dictionary in entries:
		if str(e["kind"]) != "trigger" or not e["params"] is Dictionary:
			continue
		var beh := str((e["params"] as Dictionary).get("behavior", ""))
		if beh != "rabbit_turn_left" and beh != "rabbit_turn_right":
			continue
		var tkey := str(int(e.get("image", -1)))
		if not _images.has(tkey):
			_fail("%s: la imagen %s del objeto %s no está en %s" % [_layout_path, tkey, str(e["id"]), _mpath])
			return true
		var timg: Dictionary = _images[tkey]
		var rect := Rect2i(int(e["x"]) - int(timg["hotspot"][0]), int(e["y"]) - int(timg["hotspot"][1]),
			int(timg["width"]), int(timg["height"]))
		if beh == "rabbit_turn_left":
			_rabbit_turn_left.append(rect)
		else:
			_rabbit_turn_right.append(rect)
	return false


## A19b: X de Active 31, 32 y 33 (special_ring_id_1..3), antes del filtro
## fuera del mapa: en Final Fall casi todos están por encima de y = 0, y
## Active 31 del Acto 2 está por debajo del borde inferior (y = 2068). Solo
## cuenta su X: no se dibujan ni colisionan.
func _scan_ring_markers(entries: Array) -> void:
	_ring_markers = [null, null, null]
	for e: Dictionary in entries:
		if str(e["kind"]) != "trigger" or not e["params"] is Dictionary:
			continue
		var marker := SPECIAL_RING_MARKERS.find(str((e["params"] as Dictionary).get("trigger_type", "")))
		if marker >= 0:
			_ring_markers[marker] = int(e["x"])


func _fail(msg: String) -> Result:
	push_error("ObjectLoader: " + msg)
	_failed = true
	return _empty


## Procesa una entrada del layout (filtro fuera del mapa, casos especiales y,
## si toca, la creación de su objeto).
func _process_entry(e: Dictionary) -> void:
	var ctx := {
		"e": e,
		"id": int(e["id"]),
		"oname": str(e["object"]),
		"kind": str(e["kind"]),
		"x": int(e["x"]),
		"y": int(e["y"]),
		"params": e["params"] if e["params"] is Dictionary else {},
	}
	# A19c: correcciones de posición del port para este frame.
	if ctx["kind"] == "trigger" and str(ctx["params"].get("trigger_type", "")) == "giant_ring" \
			and _ring_fixes.has(ctx["id"]):
		var fixed: Vector2i = _ring_fixes[ctx["id"]]
		ctx["x"] = fixed.x
		ctx["y"] = fixed.y
	ctx["y"] += int(_badnik_drops.get(ctx["id"], 0))
	# A129: la barrera de personaje solo existe para Knuckles (ver arriba).
	if ctx["kind"] == "platform" and str(ctx["params"].get("behavior", "")) == "character_barrier" \
			and _character != C.CHARACTER_KNUCKLES:
		return
	if ctx["kind"] != "start_marker" and not (ctx["oname"] in _keep_outside_map) \
			and (ctx["x"] < 0 or ctx["x"] >= _res.width_px or ctx["y"] < 0 or ctx["y"] >= _res.height_px):
		_res.discarded_by_kind[ctx["kind"]] = int(_res.discarded_by_kind.get(ctx["kind"], 0)) + 1
		_res.discarded += 1
		return
	if _special_act_end(ctx) or _special_rings(ctx):
		return
	if not _wants_instance(ctx["kind"], ctx["params"]):
		_res.inert.append({"id": ctx["id"], "object": ctx["oname"], "kind": ctx["kind"],
			"x": ctx["x"], "y": ctx["y"]})
		_res.inert_params[ctx["id"]] = ctx["params"]
		return
	var img := _image_for(e, ctx["id"])
	if _failed:
		return
	var w := int(img["width"])
	var h := int(img["height"])
	var hx := int(img["hotspot"][0])
	var hy := int(img["hotspot"][1])
	ctx["w"] = w
	ctx["h"] = h
	ctx["hx"] = hx
	ctx["hy"] = hy
	ctx["cx"] = ctx["x"] - hx + (w + 1) / 2
	ctx["cy"] = ctx["y"] - hy + (h + 1) / 2
	_create_instance(ctx["kind"], ctx)


## A14: piezas del fin de acto y disparadores de la cámara de jefe (ActEnd).
func _special_act_end(ctx: Dictionary) -> bool:
	var kind: String = ctx["kind"]
	var params: Dictionary = ctx["params"]
	if kind == "goal" and str(params.get("part", "")) in END_GOAL_PARTS:
		_res.goal_parts.append({"id": ctx["id"], "object": ctx["oname"], "part": str(params["part"]),
			"x": ctx["x"], "y": ctx["y"]})
		return true
	if kind == "platform" and str(params.get("behavior", "")) == "boss_platform":
		var pimg := _image_for(ctx["e"], ctx["id"])
		if _failed:
			return true
		_res.boss_platforms.append({"id": ctx["id"], "object": ctx["oname"],
			"x": ctx["x"] - int(pimg["hotspot"][0]) + (int(pimg["width"]) + 1) / 2,
			"y": ctx["y"] - int(pimg["hotspot"][1]) + (int(pimg["height"]) + 1) / 2})
		return true
	if kind == "trigger" and str(params.get("trigger_type", "")) == "boss_camera_lock":
		_res.boss_lock_x = ctx["x"]
		return true
	if kind == "trigger" and str(params.get("trigger_type", "")) == "boss_camera_min":
		_res.boss_min_x = ctx["x"]
		return true
	return false


## A19b: anillo gigante. A35: la máscara del objeto es la trayectoria de la rampa.
func _special_rings(ctx: Dictionary) -> bool:
	var kind: String = ctx["kind"]
	var params: Dictionary = ctx["params"]
	if kind == "trigger" and str(params.get("trigger_type", "")) == "giant_ring":
		var gimg := _image_for(ctx["e"], ctx["id"])
		if _failed:
			return true
		var grect := Rect2i(ctx["x"] - int(gimg["hotspot"][0]), ctx["y"] - int(gimg["hotspot"][1]),
			int(gimg["width"]), int(gimg["height"]))
		_res.giant_rings.append(GiantRing.create(ctx["id"], ctx["oname"], ctx["x"], ctx["y"],
			GiantRing.ring_id_for(ctx["x"], _ring_markers), grect))
		return true
	if kind == "platform" and str(params.get("behavior", "")) in C.RAMP_BEHAVIORS:
		var rkey := str(int((ctx["e"] as Dictionary).get("image", -1)))
		var rimg := _image_for(ctx["e"], ctx["id"])
		if _failed:
			return true
		var mask := _load_mask(_mpath.get_base_dir() + "/%s.png" % rkey)
		if mask == null:
			_fail("%s: no cargó la máscara %s del objeto %d" % [_layout_path, rkey, ctx["id"]])
			return true
		var ramp := CorkscrewRamp.create(ctx["id"], ctx["oname"], str(params["behavior"]), mask,
			Vector2i(ctx["x"] - int(rimg["hotspot"][0]), ctx["y"] - int(rimg["hotspot"][1])))
		if ramp != null:
			_res.ramps.append(ramp)
	return false


## ¿La entrada se instancia (o se queda inerte)?
func _wants_instance(kind: String, params: Dictionary) -> bool:
	if kind == "ring" or kind == "layer_switcher":
		return true
	if kind == "spikes":
		return Spikes.supports(str(params.get("direction", "")))
	if kind == "monitor":
		return Monitor.supports(str(params.get("content", "")))
	if kind == "spring":
		return str(params.get("color", "")) in IMPLEMENTED_SPRING_COLORS \
			and Spring.supports(str(params.get("direction", "")))
	if kind == "enemy":
		return str(params.get("enemy_type", "")) in IMPLEMENTED_BADNIKS
	if kind == "checkpoint":
		return true
	if kind == "platform":
		var beh := str(params.get("behavior", ""))
		return beh in IMPLEMENTED_PLATFORMS or beh in ["knuckles_breakable", "character_barrier"]
	if kind == "hazard":
		return SpikedRam.supports(str(params.get("hazard_type", "")))
	if kind == "trigger":
		var type := str(params.get("trigger_type", ""))
		# El que quita la barrera de personaje solo hace falta donde la hay.
		if type == C.TRIGGER_BARRIER_OPEN_TYPE:
			return _character == C.CHARACTER_KNUCKLES
		return LevelTriggers.supports(type) or type in _trigger_types
	return false


## Crea el objeto con la función de la tabla para su tipo.
func _create_instance(kind: String, ctx: Dictionary) -> void:
	var creator: Callable = _creators.get(kind, Callable())
	if creator.is_valid():
		creator.call(ctx)


## Imagen del manifiesto o {} si falta (queda anotado como fallo).
func _image_for(e: Dictionary, id: int) -> Dictionary:
	var key := str(int(e.get("image", -1)))
	if not _images.has(key):
		_fail("%s: la imagen %s del objeto %d no está en %s" % [_layout_path, key, id, _mpath])
		return {}
	return _images[key]


# --- Creadores por tipo de objeto -----------------------------------------

func _create_ring(ctx: Dictionary) -> void:
	_res.rings.append(Ring.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"]))


func _create_spring(ctx: Dictionary) -> void:
	var params: Dictionary = ctx["params"]
	if bool(params.get("pushable", false)):
		var lim := PushSpring.limits_from_blocks(_push_limits["pushspring_limit_left"],
			_push_limits["pushspring_limit_right"], ctx["w"])
		_res.springs.append(PushSpring.create_push(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"],
			lim.x, lim.y))
	else:
		_res.springs.append(Spring.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"],
			str(params["color"]), str(params["direction"])))


func _create_spikes(ctx: Dictionary) -> void:
	_res.spikes.append(Spikes.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"],
		str(ctx["params"]["direction"])))


func _create_monitor(ctx: Dictionary) -> void:
	var content := str(ctx["params"]["content"])
	if _monitor_fixes.has(ctx["id"]):
		content = str(_monitor_fixes[ctx["id"]])
	_res.monitors.append(Monitor.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"], content))


func _create_enemy(ctx: Dictionary) -> void:
	var b := make_badnik(str(ctx["params"]["enemy_type"]), ctx["id"], ctx["oname"],
		ctx["cx"], ctx["cy"])
	if b is BouncyRabbitBase:
		(b as BouncyRabbitBase).set_turn_zones(_rabbit_turn_left, _rabbit_turn_right)
	_res.badniks.append(b)


func _create_checkpoint(ctx: Dictionary) -> void:
	_res.lamp_posts.append(LampPost.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"]))


func _create_platform(ctx: Dictionary) -> void:
	var beh := str(ctx["params"]["behavior"])
	if beh == "knuckles_breakable":
		_res.knux_rocks.append(KnuxRock.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"]))
	elif beh == "character_barrier":
		_res.platforms.append(CharacterBarrier.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"],
			ctx["w"], ctx["h"]))
	else:
		_res.platforms.append(_make_platform(beh, ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"]))


func _create_hazard(ctx: Dictionary) -> void:
	_res.spiked_rams.append(SpikedRam.create(ctx["id"], ctx["oname"], ctx["cx"], ctx["cy"],
		str(ctx["params"]["hazard_type"])))


func _create_trigger(ctx: Dictionary) -> void:
	var tr := Rect2i(ctx["x"] - ctx["hx"], ctx["y"] - ctx["hy"], ctx["w"], ctx["h"])
	_res.triggers.append(LevelTriggers.Trigger.create(ctx["id"], ctx["oname"],
		str(ctx["params"]["trigger_type"]), tr))


func _create_layer_switcher(ctx: Dictionary) -> void:
	var params: Dictionary = ctx["params"]
	if not params.has("to_layer") or not params.has("width") or not params.has("height"):
		_fail("%s: al cambiador %d le faltan to_layer/width/height" % [_layout_path, ctx["id"]])
		return
	var to: int = -1 if params["to_layer"] == null else int(params["to_layer"])
	var r := Rect2i(ctx["x"] - ctx["hx"], ctx["y"] - ctx["hy"], int(params["width"]), int(params["height"]))
	_res.switchers.append(LayerSwitcher.create(ctx["id"], ctx["oname"], r, to))


## A191: los túneles son piezas de decorado; cuenta su máscara. true si falló.
func _load_roll_tunnel(d: Dictionary) -> bool:
	var tunnel := RollTunnel.new()
	for e: Dictionary in d.get("decor", []):
		if not bool(e.get("roll_tunnel", false)):
			continue
		var tkey := str(int(e.get("image", -1)))
		var mask := _load_mask(_mpath.get_base_dir() + "/%s.png" % tkey) if _images.has(tkey) else null
		if mask == null:
			_fail("%s: no cargó la máscara %s de una pieza de túnel" % [_layout_path, tkey])
			return true
		var hotspot: Array = (_images[tkey] as Dictionary)["hotspot"]
		tunnel.add_piece(Vector2i(int(e["x"]) - int(hotspot[0]), int(e["y"]) - int(hotspot[1])), mask)
	if not tunnel.is_empty():
		_res.roll_tunnel = tunnel
	return false


# --- Ayudantes estáticos --------------------------------------------------

## Badnik de enemy_type t (uno de IMPLEMENTED_BADNIKS) con centro (cx, cy).
static func make_badnik(t: String, id: int, oname: String, cx: int, cy: int) -> Badnik:
	match t:
		"motobug":
			return Motobug.create(id, oname, cx, cy)
		"crabmeat":
			return Crabmeat.create(id, oname, cx, cy)
		"buzzbomber":
			return Buzzbomber.create(id, oname, cx, cy)
		"shooter_bot":
			return ShooterBot.create(id, oname, cx, cy)
		"frog":
			return Frog.create(id, oname, cx, cy)
		"butterfly":
			return Butterfly.create(id, oname, cx, cy)
		"asteron":
			return Asteron.create(id, oname, cx, cy)
		"bouncy_rabbit":
			return BouncyRabbit.create(id, oname, cx, cy)
		"bouncy_rabbit_baby":
			return BouncyRabbitBaby.create(id, oname, cx, cy)
		"bouncy_rabbit_baby_ground":
			return BouncyRabbitBaby.create_ground(id, oname, cx, cy)
		"spiker_a":
			return SpikerA.create(id, oname, cx, cy)
		"spiker_b":
			return SpikerB.create(id, oname, cx, cy)
		"fire_ice_crab":
			return FireIceCrab.create(id, oname, cx, cy)
	return null


static func _make_platform(beh: String, id: int, oname: String, cx: int, cy: int) -> LevelObject:
	match beh:
		"falling":
			return PlatformFall.create(id, oname, cx, cy)
		"moving_block_1":
			return MovingBlock.create(id, oname, cx, cy, 1)
		"moving_block_2":
			return MovingBlock.create(id, oname, cx, cy, -1)
		"crumbling_block":
			return CrumblingBlock.create(id, oname, cx, cy)
	return null


## Imagen de un objeto (para su máscara). null si no carga.
static func _load_mask(path: String) -> Image:
	return LevelDataCache.get_mask_image(path)


static func _read_json(path: String) -> Variant:
	if LevelDataCache.is_cacheable(path) and LevelDataCache.has_json(path):
		return LevelDataCache.get_json(path)
	if not FileAccess.file_exists(path):
		push_error("ObjectLoader: no existe %s" % path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("ObjectLoader: JSON inválido en %s (línea %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	LevelDataCache.put_json(path, json.data)
	return json.data
