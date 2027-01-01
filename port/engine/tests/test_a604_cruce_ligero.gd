extends RefCounted
## A604: Cosmic Engine — cruce ligero (CosmicQuick) para traction, wall_room,
## can_be_hurt y can_breathe en Final Fall 1, Peak Panic 2 y Wood Works 2, con
## los tres personajes. Comprueba igualdad con y sin la librería en al menos
## 2000 estados por función, variedad de resultados, cero caídas al GDScript
## con la librería puesta y que solo traction modifica xsp e ysp del jugador.

const C = preload("res://engine/physics_constants.gd")
const ACTS := {
	"ff1": "res://levels/final_fall/act_1/final_fall_1.tscn",
	"pp2": "res://levels/peak_panic/act_2/peak_panic_2.tscn",
	"ww2": "res://levels/wood_works/act_2/wood_works_2.tscn",
}
const CHARACTERS := [
	C.CHARACTER_SONIC,
	C.CHARACTER_TAILS,
	C.CHARACTER_KNUCKLES,
]
const MIN_STATES := 2000
const STATES_PER_CASE := 240 # 3 actos * 3 personajes * 240 = 2160 >= 2000


func test_a_cruce_ligero_igual_y_sin_mutacion() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available() or not ClassDB.class_exists(CosmicTick.PLAYER_CLASS):
		return "CosmicPlayer no está cargado"
	var count := 0
	var traction_seen := {}
	var wall_seen := {}
	var hurt_seen := {}
	var breathe_seen := {}
	for act_key: String in ACTS:
		var path: String = ACTS[act_key]
		var scene: Node2D = (load(path) as PackedScene).instantiate()
		if not scene.setup(Vector2i(384, 240), false, InputSource.new()):
			scene.free()
			AudioCatalog.set_zone("")
			return "no se pudo montar %s" % act_key
		var lv: Level = scene.level
		var p: Player = scene.player
		var spots := _sample_spots(p.collision_map, 16)
		for cid: int in CHARACTERS:
			p.character = CharacterFactory.create(cid)
			for i: int in STATES_PER_CASE:
				var err := _check_state(lv, p, spots, cid, i, traction_seen, wall_seen, hurt_seen, breathe_seen)
				if err != "":
					var msg := "%s cid=%d i=%d: %s" % [act_key, cid, i, err]
					scene.free()
					AudioCatalog.set_zone("")
					CosmicLink.enabled = true
					return msg
				count += 1
		scene.free()
		AudioCatalog.set_zone("")
	CosmicLink.enabled = true
	if count < MIN_STATES:
		return "solo %d estados (mínimo %d)" % [count, MIN_STATES]
	if traction_seen.size() < 4:
		return "traction dio pocos valores distintos: %d" % traction_seen.size()
	if wall_seen.size() < 4:
		return "wall_room dio pocos valores distintos: %d" % wall_seen.size()
	if not hurt_seen.has(true) or not hurt_seen.has(false):
		return "can_be_hurt no dio ambos valores: %s" % [hurt_seen.keys()]
	if not breathe_seen.has(true) or not breathe_seen.has(false):
		return "can_breathe no dio ambos valores: %s" % [breathe_seen.keys()]
	return true


func test_b_traction_fuera_de_32_bits() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available() or not ClassDB.class_exists(CosmicTick.PLAYER_CLASS):
		return "CosmicPlayer no está cargado"
	var p := Player.new()
	p.collision_map = LevelCollisionMap.new()
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	p.ground_angle = 0x20
	p.gsp = 0x80000000
	var calls := CosmicQuick.script_calls
	CosmicLink.enabled = true
	PlayerGround.traction(p)
	var nx := p.xsp
	var ny := p.ysp
	var fell_back := CosmicQuick.script_calls > calls
	CosmicLink.enabled = false
	PlayerGround.traction(p)
	var sx := p.xsp
	var sy := p.ysp
	CosmicLink.enabled = true
	p.free()
	if not fell_back:
		return "gsp > INT32_MAX no volvió al GDScript"
	if nx != sx or ny != sy:
		return "gsp > INT32_MAX difiere: (%d,%d) != (%d,%d)" % [nx, ny, sx, sy]
	return true


func _check_state(lv: Level, p: Player, spots: Array[Vector2i], cid: int, i: int,
		traction_seen: Dictionary, wall_seen: Dictionary, hurt_seen: Dictionary, breathe_seen: Dictionary) -> String:
	var spot: Vector2i = spots[i % spots.size()]
	var seed := i * 37 + cid * 13
	p.x_sub = (spot.x << C.SUBPIXEL_SHIFT) | (seed & 0xFF)
	p.y_sub = (spot.y << C.SUBPIXEL_SHIFT) | ((seed * 3) & 0xFF)
	p.xsp = ((seed % 19) - 9) * 0x40
	p.ysp = ((seed % 17) - 8) * 0x40
	p.gsp = ((seed % 41) - 20) * 0x55
	p.ground_angle = (seed * 11) & 0xFF
	p.collision_layer_index = seed & 1
	p.grounded = (seed & 2) != 0
	p.pushing = (seed & 4) != 0
	p.rolling = (seed & 8) != 0
	p._angle_slots = [(seed * 7) & 0xFF, (seed * 13) & 0xFF]
	var dir := 1 if (seed & 16) == 0 else -1
	p.hurt = (seed % 7) == 0
	p.dead = (seed % 11) == 0
	p.invincible = (seed % 13) == 0
	p.super_form.active = (seed % 17) == 0
	p.invulnerable_time = 0 if (seed % 5) != 0 else (seed % 90)
	lv.presenting = (seed % 19) == 0
	p.drowning = (seed % 23) == 0
	p.frozen = (seed % 29) == 0
	p.shield = seed % 5

	var before := _snapshot(p)
	var before_xsp := p.xsp
	var before_ysp := p.ysp

	# 1. traction: solo puede cambiar xsp e ysp.
	var calls := CosmicQuick.script_calls
	CosmicLink.enabled = true
	PlayerGround.traction(p)
	if CosmicQuick.script_calls != calls:
		return "traction cayó al GDScript"
	var nx := p.xsp
	var ny := p.ysp
	var after_tr := _snapshot(p)
	if after_tr != before:
		return "traction cambió otro campo: %s != %s" % [after_tr, before]
	p.xsp = before_xsp
	p.ysp = before_ysp
	CosmicLink.enabled = false
	PlayerGround.traction(p)
	if nx != p.xsp or ny != p.ysp:
		return "traction difiere: C++=(%d,%d) GD=(%d,%d) gsp=%d ang=%d" % [nx, ny, p.xsp, p.ysp, p.gsp, p.ground_angle]
	traction_seen[Vector2i(nx, ny)] = true
	p.xsp = before_xsp
	p.ysp = before_ysp

	# 2. wall_room: no cambia nada del jugador.
	calls = CosmicQuick.script_calls
	CosmicLink.enabled = true
	var nw := PlayerTerrain.wall_room(p, dir)
	if CosmicQuick.script_calls != calls:
		return "wall_room cayó al GDScript"
	if _snapshot(p) != before or p.xsp != before_xsp or p.ysp != before_ysp:
		return "wall_room cambió al jugador"
	CosmicLink.enabled = false
	var sw := PlayerTerrain.wall_room(p, dir)
	if nw != sw:
		return "wall_room difiere: C++=%d GD=%d dir=%d pos=(%d,%d) ang=%d layer=%d" % [
				nw, sw, dir, p.x_sub, p.y_sub, p.ground_angle, p.collision_layer_index]
	wall_seen[nw] = true

	# 3. can_be_hurt: no cambia nada del jugador.
	calls = CosmicQuick.script_calls
	CosmicLink.enabled = true
	var nh := PlayerHealth.can_be_hurt(p)
	if CosmicQuick.script_calls != calls:
		return "can_be_hurt cayó al GDScript"
	if _snapshot(p) != before or p.xsp != before_xsp or p.ysp != before_ysp:
		return "can_be_hurt cambió al jugador"
	CosmicLink.enabled = false
	var sh := PlayerHealth.can_be_hurt(p)
	if nh != sh:
		return "can_be_hurt difiere: C++=%s GD=%s" % [nh, sh]
	hurt_seen[nh] = true

	# 4. can_breathe: no cambia nada del jugador.
	calls = CosmicQuick.script_calls
	CosmicLink.enabled = true
	var nb := PlayerWater.can_breathe(p)
	if CosmicQuick.script_calls != calls:
		return "can_breathe cayó al GDScript"
	if _snapshot(p) != before or p.xsp != before_xsp or p.ysp != before_ysp:
		return "can_breathe cambió al jugador"
	CosmicLink.enabled = false
	var sb := PlayerWater.can_breathe(p)
	if nb != sb:
		return "can_breathe difiere: C++=%s GD=%s" % [nb, sb]
	breathe_seen[nb] = true

	CosmicLink.enabled = true
	return ""


## Campos del jugador que ninguna de las cuatro funciones debe tocar (ni
## traction). xsp e ysp se comprueban aparte.
func _snapshot(p: Player) -> Array:
	return [
		p.x_sub, p.y_sub, p.gsp, p.ground_angle, p.collision_layer_index,
		p.grounded, p.pushing, p.rolling, p.width_radius, p.height_radius,
		p._angle_slots[0], p._angle_slots[1],
		p.hurt, p.dead, p.invincible, p.super_form.active, p.invulnerable_time,
		p.drowning, p.frozen, p.shield,
	]


## Muestra posiciones cerca de terreno sólido (y también en abierto) para que
## wall_room devuelva distancias variadas, incluyendo negativas, 0 y positivas.
func _sample_spots(map: LevelCollisionMap, want: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w := map.width_cells
	var h := map.height_cells
	var step_x := maxi(1, w / 8)
	var step_y := maxi(1, h / 6)
	for cy: int in range(2, h - 2, step_y):
		for cx: int in range(2, w - 2, step_x):
			out.append(Vector2i(cx * C.TILE_SIZE + 8, cy * C.TILE_SIZE + 8))
			if out.size() >= want:
				return out
	if out.is_empty():
		out.append(Vector2i(128, 128))
	return out
