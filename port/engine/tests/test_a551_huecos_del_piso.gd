extends RefCounted
## A551: los huecos cerrados entre plataforma (top_only) y sólido (full) se
## cruzan en bola a 8, 10 y 12 px/tick sin despegarse del suelo ni ponerse de pie.

const WW1_COLLISION := "res://assets/wood_works/collision/act1.json"
const WW2_COLLISION := "res://assets/wood_works/collision/act2.json"
const PP1_COLLISION := "res://assets/peak_panic/collision/act1.json"

const LAYER_A := LevelCollisionMap.Layer.A
const LAYER_B := LevelCollisionMap.Layer.B
const SPEEDS := [8, 10, 12]
const APPROACH_PX := 24
const EXIT_PX := 16

## Cada entrada: [etiqueta, x_izq, x_der, y_piso, capa, direcciones, tope_pared].
const WW1_GAPS := [
	["WW1 (4144,1603)", 4144, 4160, 1603, LAYER_A, [1, -1], false],
	["WW1 (4320,672)", 4320, 4336, 673, LAYER_A, [1, -1], false],
	["WW1 (4448,673)", 4448, 4464, 673, LAYER_A, [1, -1], false],
	["WW1 (6720,808)", 6720, 6736, 808, LAYER_A, [1, -1], false],
	["WW1 (13024,1850)", 13024, 13040, 1850, LAYER_A, [1, -1], false],
	["WW1 (13408,1762)", 13408, 13424, 1762, LAYER_A, [1, -1], false],
	["WW1 (13488,1230)", 13488, 13504, 1230, LAYER_A, [1, -1], false],
]

const WW2_GAPS := [
	["WW2 (9232,1649)", 9232, 9248, 1649, LAYER_A, [1, -1], false],
	["WW2 (12608,1851)", 12608, 12640, 1851, LAYER_A, [1, -1], false],
]

const PP1_GAPS := [
	["PP1 (2656,418)", 2656, 2672, 418, LAYER_A, [1, -1], false],
	["PP1 (10720,198)", 10720, 10736, 198, LAYER_A, [1, -1], false],
	["PP1 (10864,198)", 10864, 10928, 198, LAYER_A, [1, -1], false],
	# Tope de pared a la izquierda (Quick Backdrop 2 en x=10721): solo se puede rodar hacia ella.
	["PP1 (10720,368)", 10720, 10736, 370, LAYER_A, [-1], true],
	["PP1 (10720,704)", 10720, 10736, 705, LAYER_A, [-1], true],
	["PP1 (4416,824)", 4416, 4432, 824, LAYER_B, [1, -1], false],
]


static func _check_act(path: String, gaps: Array) -> Variant:
	var map := LevelCollisionMap.load_json(path)
	if map == null:
		return "no se pudo cargar %s" % path
	var errors := ""
	var checked := 0
	for gap: Array in gaps:
		var label: String = gap[0]
		var x0: int = gap[1]
		var x1: int = gap[2]
		var floor_y: int = gap[3]
		var layer: int = gap[4]
		var dirs: Array = gap[5]
		var hits_wall: bool = gap[6]
		for speed_px: int in SPEEDS:
			for dir: int in dirs:
				var lv := Level.new()
				if not lv.load_map(map):
					lv.free()
					return "no se pudo cargar mapa en Level: %s" % path
				var start_x: int = x0 - APPROACH_PX if dir > 0 else x1 + APPROACH_PX
				var target_x: int = x1 + EXIT_PX if dir > 0 else x0 - EXIT_PX
				var p := lv.add_player(InputSource.new(), start_x, floor_y)
				p.collision_layer_index = layer
				p.set_roll_radii()
				p.set_pixel_position(start_x, floor_y - p.height_radius)
				p.grounded = true
				p.rolling = true
				p.ground_angle = 0
				p.gsp = dir * speed_px * 256
				p.xsp = p.gsp
				p.ysp = 0
				p.facing_left = dir < 0
				lv.camera.set_target(p)
				lv.camera.reset_to_target()
				checked += 1
				for tick in 24:
					lv.tick()
					var px: int = p.pixel_x()
					var inside: bool = px >= x0 - 4 and px <= x1 + 4
					if inside:
						if not p.grounded or (not hits_wall and not p.rolling):
							errors += "%s v=%d dir=%d t=%d x=%d y=%d grounded=%s rolling=%s; " % [
								label, speed_px, dir, tick, px, p.pixel_y(), p.grounded, p.rolling
							]
							break
						if hits_wall and not p.rolling:
							break
					if (dir > 0 and px >= target_x) or (dir < 0 and px <= target_x):
						break
				lv.free()
	if checked == 0:
		return "no se pudo iniciar ninguna pasada en %s" % path
	return true if errors == "" else errors


func test_wood_works_1_huecos_cerrados() -> Variant:
	return _check_act(WW1_COLLISION, WW1_GAPS)


func test_wood_works_2_huecos_cerrados() -> Variant:
	return _check_act(WW2_COLLISION, WW2_GAPS)


func test_peak_panic_1_huecos_cerrados() -> Variant:
	return _check_act(PP1_COLLISION, PP1_GAPS)
