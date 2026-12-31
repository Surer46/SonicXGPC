extends SceneTree
# Vuelca los mapas del juego y lo que responden sus sensores en GDScript.
# godot --headless --path SXGPC/port --script <este> -- <carpeta de salida>
# Formato (enteros de 32 bits): ancho, alto, celdas de paleta, consultas; paleta
# (34 por celda); capas A y B; y 4 por consulta: a lo largo, a través, opciones, resultado.
const CONSULTAS := 40000
const MAPAS := {"ff1": "final_fall/collision/act1", "ff2": "final_fall/collision/act2",
	"pp1": "peak_panic/collision/act1", "pp2": "peak_panic/collision/act2",
	"ww1": "wood_works/collision/act1", "ww2": "wood_works/collision/act2"}
func _initialize() -> void:
	# Lo que se vuelca es el GDScript: con la librería puesta se compararía el
	# C++ consigo mismo.
	CosmicLink.enabled = false
	if LevelCollisionMap.create(1, 1).native_terrain() != null:
		push_error("la librería sigue encendida")
		quit(1)
		return
	for nombre: String in MAPAS:
		var m := LevelCollisionMap.load_json("res://assets/%s.json" % MAPAS[nombre])
		var d := PackedInt32Array([m.width_cells, m.height_cells, m.tiles.size(), CONSULTAS])
		for t in m.tiles:
			d.append_array(t.heights); d.append_array(t.widths); d.append(t.angle); d.append(t.solidity)
		d.append_array(m.cells_a); d.append_array(m.cells_b)
		var llenas := PackedInt32Array()
		for i in m.cells_a.size():
			if m.cells_a[i] != -1 or m.cells_b[i] != -1: llenas.append(i)
		var azar := RandomNumberGenerator.new(); azar.seed = 20261230
		for n in CONSULTAS:
			var x := azar.randi_range(-40, m.width_px + 40); var y := azar.randi_range(-40, m.height_px + 40)
			if n % 16 != 0: # casi todas, junto al terreno
				var i := llenas[azar.randi() % llenas.size()]
				x = (i % m.width_cells) * 16 + azar.randi_range(-20, 35); y = (i / m.width_cells) * 16 + azar.randi_range(-20, 35)
			var op := azar.randi(); var vertical := bool(op & 2); var capa := op & 1
			var paso := 16 if op & 4 else -16; var flip := bool(op & 8); var top := bool(op & 16)
			var fun := (op >> 5) % 6 # 0-2: find_floor; 3: find_floor2; 4: tile_h; 5: objeto, altura y sólido
			var largo := y if vertical else x; var traves := x if vertical else y
			var ang := [-7]; var r := 0
			match fun:
				3: r = TileSensor.find_floor2(m, capa, vertical, largo, traves, flip, top, ang, bool(op & 4))
				4: r = TileSensor.tile_h(m, capa, vertical, largo, traves, flip, top, ang)
				5:
					r = TileSensor.object_floor_dist(m, capa, x, y, 9)
					ang[0] = m.height_at(capa, x, y) + (100 if m.is_solid_at(x, y) else 0)
				_: r = TileSensor.find_floor(m, capa, vertical, largo, traves, paso, flip, top, ang)
			d.append_array([largo, traves, (op & 31) | (mini(fun, 5) << 5), (r + 1000) | ((int(ang[0]) + 1000) << 16)])
		var f := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("terreno_%s.bin" % nombre), FileAccess.WRITE)
		f.store_buffer(d.to_byte_array()); f.close()
		print(nombre, " ", m.width_cells, "x", m.height_cells, " paleta=", m.tiles.size())
	quit()
