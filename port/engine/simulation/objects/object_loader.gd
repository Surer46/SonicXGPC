class_name ObjectLoader
extends RefCounted
## Cargador de objetos del layout de un acto (bloque A6).
##
## Lee port/assets/<zona>/layout/actN.json (schema_version 1, lo genera el
## Ejecutor B) y el manifiesto de imágenes de la zona
## (port/assets/<zona>/images/manifest.json, junto a la carpeta layout/) para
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
##   knuckles_spring_filter); el resto de triggers siguen inertes.
## - A19a: el enemigo fang_drill es el minijefe (Result.fang, una sola vez);
##   fang_escape y fang_projectile son plantillas que FangBoss crea él mismo y
##   no se instancian ni quedan inertes. Los trigger fang_* van en triggers.
## - A129: una platform con behavior character_barrier ("Great! A WALL!")
##   solo existe para Knuckles: en el original se destruye al empezar el acto
##   si el personaje es Sonic o Tails (Acto 1 #2204/#2205, Acto 2 #2171/#2172:
##   GlobalVal B == 0 o == 1). Con otro personaje no se instancia, no queda
##   inerte y no se dibuja. El personaje llega por parámetro (Sonic por
##   omisión): la simulación no lee ajustes globales.
## - A19b: los trigger giant_ring van en giant_rings (GiantRing). Su
##   identificador sale de la X de los trigger special_ring_id_1..3 (aunque
##   estén fuera del mapa), que siguen como antes en la lista inerte o en los
##   descartes. Un anillo gigante fuera del mapa se descarta, salvo los de
##   GIANT_RING_POSITION_FIXES (A19c), que se mueven antes del filtro según el
##   frame_index del layout.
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
const IMPLEMENTED_BADNIKS := ["motobug", "crabmeat", "buzzbomber", "shooter_bot", "frog", "butterfly", "asteron"]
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
	## A14: plataformas del jefe (bossplatform, behavior boss_platform).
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
	## A19a: minijefe Fang (null = el acto no lo tiene).
	var fang: FangBoss = null
	## A39: minijefe de Eggman (null = el acto no lo tiene).
	var eggman: EggmanBoss = null
	## A19b: anillos gigantes (GiantRing), ordenados por id.
	var giant_rings: Array = []
	## A35: sacacorchos y rampas (CorkscrewRamp), ya encadenados. Sus objetos
	## quedan además en inert (sin sprite propio).
	var ramps: Array = []
	## A191: piezas "roll_tunnel" del decorado (null = el acto no tiene túneles).
	var roll_tunnel: RollTunnel = null
	## {id, object, kind, x, y} de lo que no se instancia.
	var inert: Array = []
	## kind -> cantidad descartada por estar fuera del mapa.
	var discarded_by_kind := {}
	var discarded := 0


## Ruta del manifiesto de imágenes que corresponde a un layout.
static func manifest_path_for(layout_path: String) -> String:
	return layout_path.get_base_dir().get_base_dir() + "/images/manifest.json"


static func load_layout(layout_path: String, character: int = C.CHARACTER_SONIC) -> Result:
	var empty := Result.new()
	var data: Variant = _read_json(layout_path)
	if data == null:
		return empty
	if not data is Dictionary:
		return _fail(empty, "%s: la raíz no es un objeto" % layout_path)
	var d: Dictionary = data
	if not d.has("schema_version") or int(d["schema_version"]) != SCHEMA_VERSION:
		return _fail(empty, "%s: schema_version %s (se espera %d)" % [layout_path, str(d.get("schema_version")), SCHEMA_VERSION])
	for k in ["width_px", "height_px", "objects"]:
		if not d.has(k):
			return _fail(empty, "%s: falta la clave '%s'" % [layout_path, k])
	if not d["objects"] is Array:
		return _fail(empty, "%s: 'objects' no es una lista" % layout_path)
	var mpath := manifest_path_for(layout_path)
	var mdata: Variant = _read_json(mpath)
	if mdata == null:
		return empty
	if not mdata is Dictionary or not (mdata as Dictionary).has("images"):
		return _fail(empty, "%s: falta la clave 'images'" % mpath)
	var images: Dictionary = mdata["images"]

	var res := Result.new()
	res.width_px = int(d["width_px"])
	res.height_px = int(d["height_px"])
	var entries: Array = (d["objects"] as Array).duplicate()
	for e: Variant in entries:
		if not e is Dictionary:
			return _fail(empty, "%s: un objeto no es un diccionario" % layout_path)
		for k in ["id", "object", "kind", "x", "y", "params"]:
			if not (e as Dictionary).has(k):
				return _fail(empty, "%s: al objeto %s le falta '%s'" % [layout_path, str((e as Dictionary).get("id")), k])
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))

	# A8: rectángulos de imagen de los bloques límite del pushspring (el
	# trigger sigue en la lista inerte).
	var push_limits := {"pushspring_limit_left": Rect2i(), "pushspring_limit_right": Rect2i()}
	for e: Dictionary in entries:
		var tt := ""
		if e["params"] is Dictionary:
			tt = str((e["params"] as Dictionary).get("trigger_type", ""))
		if str(e["kind"]) != "trigger" or not push_limits.has(tt):
			continue
		var tkey := str(int(e.get("image", -1)))
		if not images.has(tkey):
			return _fail(empty, "%s: la imagen %s del objeto %s no está en %s" % [layout_path, tkey, str(e["id"]), mpath])
		var timg: Dictionary = images[tkey]
		var trect := Rect2i(int(e["x"]) - int(timg["hotspot"][0]), int(e["y"]) - int(timg["hotspot"][1]),
			int(timg["width"]), int(timg["height"]))
		push_limits[tt] = trect

	# A19b: X de Active 31, 32 y 33 (special_ring_id_1..3), antes del filtro
	# fuera del mapa: en Final Fall casi todos están por encima de y = 0, y
	# Active 31 del Acto 2 está por debajo del borde inferior (y = 2068). Solo
	# cuenta su X: no se dibujan ni colisionan.
	var ring_markers: Array = [null, null, null]
	for e: Dictionary in entries:
		if str(e["kind"]) != "trigger" or not e["params"] is Dictionary:
			continue
		var marker := SPECIAL_RING_MARKERS.find(str((e["params"] as Dictionary).get("trigger_type", "")))
		if marker >= 0:
			ring_markers[marker] = int(e["x"])

	# A19c: correcciones de posición del port para este frame.
	var ring_fixes: Dictionary = C.GIANT_RING_POSITION_FIXES.get(int(d.get("frame_index", -1)), {})

	for e: Dictionary in entries:
		var id := int(e["id"])
		var oname := str(e["object"])
		var kind := str(e["kind"])
		var x := int(e["x"])
		var y := int(e["y"])
		var params: Dictionary = e["params"] if e["params"] is Dictionary else {}
		if kind == "trigger" and str(params.get("trigger_type", "")) == "giant_ring" and ring_fixes.has(id):
			var fixed: Vector2i = ring_fixes[id]
			x = fixed.x
			y = fixed.y
		# A129: la barrera de personaje solo existe para Knuckles (ver arriba).
		if kind == "platform" and str(params.get("behavior", "")) == "character_barrier" \
				and character != C.CHARACTER_KNUCKLES:
			continue
		if kind != "start_marker" and (x < 0 or x >= res.width_px or y < 0 or y >= res.height_px):
			res.discarded_by_kind[kind] = int(res.discarded_by_kind.get(kind, 0)) + 1
			res.discarded += 1
			continue
		# A14: piezas del fin de acto y disparadores de la cámara de jefe (ActEnd).
		if kind == "goal" and str(params.get("part", "")) in END_GOAL_PARTS:
			res.goal_parts.append({"id": id, "object": oname, "part": str(params["part"]), "x": x, "y": y})
			continue
		if kind == "platform" and str(params.get("behavior", "")) == "boss_platform":
			var pimg_key := str(int(e.get("image", -1)))
			if not images.has(pimg_key):
				return _fail(empty, "%s: la imagen %s del objeto %d no está en %s" % [layout_path, pimg_key, id, mpath])
			var pimg: Dictionary = images[pimg_key]
			res.boss_platforms.append(BossPlatform.create(id, oname,
				x - int(pimg["hotspot"][0]) + (int(pimg["width"]) + 1) / 2,
				y - int(pimg["hotspot"][1]) + (int(pimg["height"]) + 1) / 2))
			continue
		if kind == "trigger" and str(params.get("trigger_type", "")) == "boss_camera_lock":
			res.boss_lock_x = x
			continue
		if kind == "trigger" and str(params.get("trigger_type", "")) == "boss_camera_min":
			res.boss_min_x = x
			continue
		# A19a: minijefe Fang y sus plantillas.
		if kind == "enemy" and str(params.get("enemy_type", "")) == "fang_drill":
			if res.fang == null:
				var alt: Dictionary = params.get("alterable_values", {})
				res.fang = FangBoss.create(id, oname, x, y, int(alt.get("2", C.FANG_HITS)))
			continue
		if (kind == "enemy" and str(params.get("enemy_type", "")) == "fang_escape") \
				or (kind == "hazard" and str(params.get("hazard_type", "")) == "fang_projectile"):
			continue
		# A39: minijefe de Eggman. La entrada sigue además en inert (sin sprite
		# fijo), como las rampas.
		if kind == "enemy" and str(params.get("enemy_type", "")) == C.EGGMAN_ENEMY_TYPE and res.eggman == null:
			res.eggman = EggmanBoss.create(id, oname, x, y)
		# A19b: anillo gigante.
		if kind == "trigger" and str(params.get("trigger_type", "")) == "giant_ring":
			var gkey := str(int(e.get("image", -1)))
			if not images.has(gkey):
				return _fail(empty, "%s: la imagen %s del objeto %d no está en %s" % [layout_path, gkey, id, mpath])
			var gimg: Dictionary = images[gkey]
			var grect := Rect2i(x - int(gimg["hotspot"][0]), y - int(gimg["hotspot"][1]),
				int(gimg["width"]), int(gimg["height"]))
			res.giant_rings.append(GiantRing.create(id, oname, x, y, GiantRing.ring_id_for(x, ring_markers), grect))
			continue
		# A35: la máscara del objeto es la trayectoria de la rampa.
		if kind == "platform" and str(params.get("behavior", "")) in C.RAMP_BEHAVIORS:
			var rkey := str(int(e.get("image", -1)))
			if not images.has(rkey):
				return _fail(empty, "%s: la imagen %s del objeto %d no está en %s" % [layout_path, rkey, id, mpath])
			var rimg: Dictionary = images[rkey]
			var mask := _load_mask(mpath.get_base_dir() + "/%s.png" % rkey)
			if mask == null:
				return _fail(empty, "%s: no cargó la máscara %s del objeto %d" % [layout_path, rkey, id])
			var ramp := CorkscrewRamp.create(id, oname, str(params["behavior"]), mask,
				Vector2i(x - int(rimg["hotspot"][0]), y - int(rimg["hotspot"][1])))
			if ramp != null:
				res.ramps.append(ramp)
		var instance_it := kind == "ring" or kind == "layer_switcher"
		if kind == "spikes":
			instance_it = Spikes.supports(str(params.get("direction", "")))
		elif kind == "monitor":
			instance_it = Monitor.supports(str(params.get("content", "")))
		elif kind == "spring":
			instance_it = str(params.get("color", "")) in IMPLEMENTED_SPRING_COLORS \
				and Spring.supports(str(params.get("direction", "")))
		elif kind == "enemy":
			instance_it = str(params.get("enemy_type", "")) in IMPLEMENTED_BADNIKS
		elif kind == "checkpoint":
			instance_it = true
		elif kind == "platform":
			var beh := str(params.get("behavior", ""))
			instance_it = beh in IMPLEMENTED_PLATFORMS or beh == "knuckles_breakable"
		elif kind == "hazard":
			instance_it = SpikedRam.supports(str(params.get("hazard_type", "")))
		elif kind == "trigger":
			instance_it = LevelTriggers.supports(str(params.get("trigger_type", "")))
		if not instance_it:
			res.inert.append({"id": id, "object": oname, "kind": kind, "x": x, "y": y})
			continue
		var img_key := str(int(e.get("image", -1)))
		if not images.has(img_key):
			return _fail(empty, "%s: la imagen %s del objeto %d no está en %s" % [layout_path, img_key, id, mpath])
		var img: Dictionary = images[img_key]
		var w := int(img["width"])
		var h := int(img["height"])
		var hx := int(img["hotspot"][0])
		var hy := int(img["hotspot"][1])
		var cx := x - hx + (w + 1) / 2
		var cy := y - hy + (h + 1) / 2
		match kind:
			"ring":
				res.rings.append(Ring.create(id, oname, cx, cy))
			"spring":
				if bool(params.get("pushable", false)):
					var lim := PushSpring.limits_from_blocks(push_limits["pushspring_limit_left"],
						push_limits["pushspring_limit_right"], w)
					res.springs.append(PushSpring.create_push(id, oname, cx, cy, lim.x, lim.y))
				else:
					res.springs.append(Spring.create(id, oname, cx, cy, str(params["color"]), str(params["direction"])))
			"spikes":
				res.spikes.append(Spikes.create(id, oname, cx, cy, str(params["direction"])))
			"monitor":
				res.monitors.append(Monitor.create(id, oname, cx, cy, str(params["content"])))
			"enemy":
				res.badniks.append(make_badnik(str(params["enemy_type"]), id, oname, cx, cy))
			"checkpoint":
				res.lamp_posts.append(LampPost.create(id, oname, cx, cy))
			"platform":
				var beh := str(params["behavior"])
				if beh == "knuckles_breakable":
					res.knux_rocks.append(KnuxRock.create(id, oname, cx, cy))
				else:
					res.platforms.append(_make_platform(beh, id, oname, cx, cy))
			"hazard":
				res.spiked_rams.append(SpikedRam.create(id, oname, cx, cy, str(params["hazard_type"])))
			"trigger":
				var tr := Rect2i(x - hx, y - hy, w, h)
				res.triggers.append(LevelTriggers.Trigger.create(id, oname, str(params["trigger_type"]), tr))
			"layer_switcher":
				if not params.has("to_layer") or not params.has("width") or not params.has("height"):
					return _fail(empty, "%s: al cambiador %d le faltan to_layer/width/height" % [layout_path, id])
				var to: int = -1 if params["to_layer"] == null else int(params["to_layer"])
				var r := Rect2i(x - hx, y - hy, int(params["width"]), int(params["height"]))
				res.switchers.append(LayerSwitcher.create(id, oname, r, to))
	CorkscrewRamp.link(res.ramps)
	# A191: los túneles son piezas de decorado; cuenta su máscara.
	var tunnel := RollTunnel.new()
	for e: Dictionary in d.get("decor", []):
		if not bool(e.get("roll_tunnel", false)):
			continue
		var tkey := str(int(e.get("image", -1)))
		var mask := _load_mask(mpath.get_base_dir() + "/%s.png" % tkey) if images.has(tkey) else null
		if mask == null:
			return _fail(empty, "%s: no cargó la máscara %s de una pieza de túnel" % [layout_path, tkey])
		var hotspot: Array = (images[tkey] as Dictionary)["hotspot"]
		tunnel.add_piece(Vector2i(int(e["x"]) - int(hotspot[0]), int(e["y"]) - int(hotspot[1])), mask)
	if not tunnel.is_empty():
		res.roll_tunnel = tunnel
	res.ok = true
	return res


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


static func _fail(empty: Result, msg: String) -> Result:
	push_error("ObjectLoader: " + msg)
	return empty
