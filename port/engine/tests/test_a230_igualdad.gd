extends RefCounted
## A230: las cinemáticas dan exactamente lo mismo tras partir sus funciones.
##
## Guarda la huella del estado completo tick a tick (todos los campos de cada
## actor, el azar, las señales y el jugador) con una semilla y un recorrido
## fijos. Los valores esperados se midieron ANTES del refactor: si cambian, la
## prueba dice cuál cambió.

const H := preload("res://engine/tests/helpers.gd")
const SimScript :=preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall_sim.gd")
const SCENES := preload("res://levels/final_fall/act_2/scenes/act2_scenes.gd")

const DEATH_EGG_MAX_TICKS := 3000
const ACT2_TICKS := 700
const VIEW_EGG := Rect2i(1000, 700, 320, 224)
const VIEW_FANG := Rect2i(9300, 1400, 320, 224)
const VIEW_METAL := Rect2i(6000, 1500, 320, 224)

## Medidas antes del refactor de A230. Solo se actualizan si Zuy lo decide.
## Única excepción: EXPECTED_LOADER se recalculó con las variables ordenadas por
## nombre. El orden de get_property_list() cambió al mover campos de EggmanBoss a
## BossActor sin cambiar ningún valor: reconstruido el orden viejo, la huella
## volvía a ser b1b8471e25cea1aa85892163c04f1b4607228f011f097fd6b8179826d0d805f5.
const EXPECTED_DEATH_EGG := "44ac2dc0268ddf91f260beb89ad2943e6bc24cff7a4135fdf1b7f0423b2a1364"
const EXPECTED_ACT2_EGGMAN := "ef943c530fb771a64618b0829c5e32795c444b9b56a8c4b22c2f9d2a0c58c5e2"
## A331: actualizada porque la bomba cuenta desde un ancho de vista fijo. Con
## FANG_REFERENCE_VIEW_WIDTH = 320 (el de VIEW_FANG) da la huella anterior
## (fd315b9811358303e5234035a60fb2e020c4d8641e12d934fcbaa6b4640c037e).
const EXPECTED_ACT2_FANG := "921fed48aed99c956b670fa11748926438d0a71d04e97323d43f11628368c8f7"
const EXPECTED_ACT2_METAL := "811918891914687b1c077d4d19651eefca8ec72ca324a54a6d67f87b0fceb4b1"
## A287 (MONITOR_CONTENT_FIXES): actualizada porque el monitor 148 del Acto 2
## pasa de "super_form" a "feather"; con MONITOR_CONTENT_FIXES vacío da la
## huella anterior (7d37c31ef40ecfc19f5bbea06158590c0db916b78e156cd8a477e80564813d6f).
## A294: actualizada porque Fang, Eggman y la plataforma de arena cambian de
## carpeta (la huella lleva la ruta del script) y Fang hereda de BossActor los
## campos _escape_speed y _escape_units, que no usa. Deshaciendo solo esas dos
## cosas da la huella anterior
## (83cfac7b5dded9f52cee415b54e71cf740aa42c49909e3b69f62e4ebfc3466aa).
## A306: actualizada solo por las líneas de Knuckles: "Great! A WALL!" pasa de
## inert a platforms (CharacterBarrier) y "cutscebe 4" del Acto 1 a triggers.
## Deshaciendo esas dos cosas da la huella anterior
## (d6c64eba64e6ba79b6001acd4d2adb6e97b2a46edf274dd4cfce75c13d54912c).
## A338 (HIDDEN_BADNIK_DROPS): actualizada porque cuatro ranas bajan unos px; con
## HIDDEN_BADNIK_DROPS vacío da la huella anterior
## (8f292b2ff20ad4a8e537175ec5d53e3783d1c8931136c91ef4028ceee57c45b5).
## A439: actualizada porque BossActor tiene un campo nuevo, reject_wait; sin contarlo
## da la huella anterior
## (104433b681e23493eb39652c8e3af2ac01c3e44061b6dc6c6338b3378ebf1e7e).
const EXPECTED_LOADER := "c612d6bd2a16a365cceac8ac3ab90bf5fb9a89673eda3513ec7c0997c8de7efb"


# --- Huella ---------------------------------------------------------------

static var _fbuf := PackedByteArray()


## Valor exacto y estable: los floats van en hexadecimal de sus 64 bits.
static func _fmt(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "b%d" % int(v)
		TYPE_INT:
			return "i%d" % int(v)
		TYPE_FLOAT:
			if _fbuf.size() != 8:
				_fbuf.resize(8)
			_fbuf.encode_double(0, float(v))
			return "f" + _fbuf.hex_encode()
		TYPE_STRING, TYPE_STRING_NAME:
			return "s" + str(v)
		TYPE_VECTOR2:
			var v2: Vector2 = v
			return "v2(%s,%s)" % [_fmt(v2.x), _fmt(v2.y)]
		TYPE_VECTOR2I:
			var v2i: Vector2i = v
			return "v2i(%d,%d)" % [v2i.x, v2i.y]
		TYPE_RECT2I:
			var r: Rect2i = v
			return "r2i(%d,%d,%d,%d)" % [r.position.x, r.position.y, r.size.x, r.size.y]
		TYPE_ARRAY:
			var arr := v as Array
			var n := arr.size()
			var parts := PackedStringArray()
			parts.resize(n)
			for i in n:
				parts[i] = _fmt(arr[i])
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var d := v as Dictionary
			var keys: Array = d.keys()
			var n := keys.size()
			if n == 0:
				return "{}"
			var all_str := true
			for k: Variant in keys:
				var kt := typeof(k)
				if kt != TYPE_STRING and kt != TYPE_STRING_NAME:
					all_str = false
					break
			var pairs := PackedStringArray()
			pairs.resize(n)
			if all_str:
				keys.sort()
				for i in n:
					var k: Variant = keys[i]
					pairs[i] = "s" + str(k) + "=" + _fmt(d[k])
			else:
				var items: Array = []
				items.resize(n)
				for i in n:
					var k: Variant = keys[i]
					items[i] = [_fmt(k), d[k]]
				items.sort_custom(func(a: Array, b: Array) -> bool: return String(a[0]) < String(b[0]))
				for i in n:
					var item: Array = items[i]
					pairs[i] = String(item[0]) + "=" + _fmt(item[1])
			return "{" + ",".join(pairs) + "}"
		TYPE_OBJECT:
			var o: Object = v
			if o == null:
				return "obj:null"
			var script_path := ""
			if o.get_script() != null:
				script_path = (o.get_script() as Script).resource_path
			if o.has_method("state"):
				return "obj:%s:%s" % [script_path, _fmt(o.call("state"))]
			return "obj:%s" % script_path
	return "?:%s" % str(v)


static func _digest(lines: PackedStringArray) -> String:
	return "\n".join(lines).sha256_text()


# --- Death Egg Fall -------------------------------------------------------

static func death_egg_digest() -> String:
	var sim: DeathEggFallSim = SimScript.new()
	var lines: PackedStringArray = []
	for _i in DEATH_EGG_MAX_TICKS:
		sim.step()
		lines.append(_fmt(sim.snapshot()))
		if sim.is_finished():
			break
	return _digest(lines)


func test_death_egg_fall_igual() -> Variant:
	var got := death_egg_digest()
	if got != EXPECTED_DEATH_EGG:
		return "huella de Death Egg Fall: %s (esperada %s)" % [got, EXPECTED_DEATH_EGG]
	return true


# --- Escenas de Final Fall Acto 2 ------------------------------------------

static func _make_player(px: int, py: int) -> Player:
	var p := Player.new()
	p.x_sub = px * 256
	p.y_sub = py * 256
	p.grounded = true
	return p


static func act2_digest(kind: String) -> String:
	var s: FinalFallAct2Scenes = SCENES.new()
	var log := {"sounds": [], "music": [], "effects": [], "shakes": [], "bgs": []}
	s.sound_requested.connect(func(n: String) -> void: log["sounds"].append(n))
	s.music_requested.connect(func(a: String, n: String, v: int) -> void: log["music"].append([a, n, v]))
	s.effect_requested.connect(func(n: String, pos: Vector2i) -> void: log["effects"].append([n, pos]))
	s.shake_requested.connect(func(amt: int) -> void: log["shakes"].append(amt))
	s.background_requested.connect(func(st: int) -> void: log["bgs"].append(st))
	var p: Player
	var view: Rect2i
	match kind:
		"eggman":
			p = _make_player(1170, 900)
			p.gsp = 6 * 256
			view = VIEW_EGG
		"fang":
			p = _make_player(9310, 1230)
			view = VIEW_FANG
		_:
			p = _make_player(6060, 1560)
			view = VIEW_METAL
	var lines: PackedStringArray = []
	for _i in ACT2_TICKS:
		s.step(null, [p], view)
		var player_state := [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp,
			p.control_locked, p.facing_left, p.look_moves_camera]
		lines.append(_fmt(s.snapshot()) + "|" + _fmt(player_state) + "|" + _fmt(log))
		for key: String in log:
			(log[key] as Array).clear()
	p.free()
	return _digest(lines)


func test_escena_eggman_igual() -> Variant:
	var got := act2_digest("eggman")
	if got != EXPECTED_ACT2_EGGMAN:
		return "huella de la escena de Eggman: %s (esperada %s)" % [got, EXPECTED_ACT2_EGGMAN]
	return true


func test_escena_fang_igual() -> Variant:
	var got := act2_digest("fang")
	if got != EXPECTED_ACT2_FANG:
		return "huella de la escena de Fang: %s (esperada %s)" % [got, EXPECTED_ACT2_FANG]
	return true


func test_escena_metal_igual() -> Variant:
	var got := act2_digest("metal")
	if got != EXPECTED_ACT2_METAL:
		return "huella de la escena de Metal Sonic: %s (esperada %s)" % [got, EXPECTED_ACT2_METAL]
	return true


# --- Cargador de objetos ---------------------------------------------------

static func _object_dump(o: Variant) -> String:
	if o == null:
		return "null"
	if o is Dictionary:
		return _fmt(o)
	var obj: Object = o
	var script_path := ""
	if obj.get_script() != null:
		script_path = (obj.get_script() as Script).resource_path
	var fields: Array = [script_path]
	# Las variables van ordenadas por nombre: el orden de la lista de
	# propiedades depende de dónde se declare cada campo (moverlo a una
	# clase base lo cambia sin cambiar el estado) y no es parte del estado.
	var values := {}
	for prop in obj.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var name := String(prop["name"])
			var value: Variant = obj.get(name)
			values[name] = "obj" if typeof(value) == TYPE_OBJECT else _fmt(value)
	var names: Array = values.keys()
	names.sort()
	for name: String in names:
		fields.append([name, values[name]])
	return _fmt(fields)


static func _list_dump(list: Array) -> Array:
	var out: Array = []
	for e: Variant in list:
		out.append(_object_dump(e))
	return out


static func loader_digest() -> String:
	var lines: PackedStringArray = []
	for path in ["res://assets/final_fall/layout/act1.json", "res://assets/final_fall/layout/act2.json"]:
		for who in [0, 2]:  # Sonic y Knuckles
			var rules := H.ff_rules(1)
			var res := ObjectLoader.load_layout(path, who, rules.trigger_types)
			# Los jefes y las plataformas de arena los arman las reglas del acto
			# (A294); la huella guarda lo mismo que cuando lo hacía el cargador.
			# A306: Fang solo sale con Knuckles; se pide así para que la huella
			# siga cubriendo a Fang con los dos layouts cargados.
			var bosses := rules.create_bosses(res.inert, res.inert_params,
					PhysicsConstants.CHARACTER_KNUCKLES)
			var fang: BossActor = null
			var eggman: BossActor = null
			for b: BossActor in bosses:
				if b is FangBoss:
					fang = b
				else:
					eggman = b
			res.boss_platforms = res.boss_platforms.map(func(e: Dictionary) -> LevelObject:
				return rules.create_arena_platform(e["id"], e["object"], e["x"], e["y"]))
			var fields: Array = [res.ok, res.width_px, res.height_px, res.boss_lock_x, res.boss_min_x,
				res.discarded, res.discarded_by_kind]
			for field in ["rings", "switchers", "springs", "spikes", "monitors", "badniks",
					"lamp_posts", "goal_parts", "boss_platforms", "platforms", "spiked_rams",
					"knux_rocks", "triggers", "giant_rings", "ramps", "inert"]:
				fields.append([field, _list_dump(res.get(field))])
			fields.append(["fang", _object_dump(fang)])
			fields.append(["eggman", _object_dump(eggman)])
			fields.append(["roll_tunnel", res.roll_tunnel != null])
			lines.append(_fmt(fields))
	return _digest(lines)


func test_cargador_igual() -> Variant:
	var got := loader_digest()
	if got != EXPECTED_LOADER:
		return "huella del cargador: %s (esperada %s)" % [got, EXPECTED_LOADER]
	return true


# --- Informe para medir las huellas (no empieza con test_) ----------------

func report() -> void:
	print("HUELLA death_egg ", death_egg_digest())
	print("HUELLA act2_eggman ", act2_digest("eggman"))
	print("HUELLA act2_fang ", act2_digest("fang"))
	print("HUELLA act2_metal ", act2_digest("metal"))
	print("HUELLA loader ", loader_digest())
