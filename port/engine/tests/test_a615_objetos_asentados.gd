extends RefCounted
## A615 (T608): pinchos fijos detrás del decorado de su suelo (sin tapar la
## punta ni quedar detrás del fondo/agua ni de un carámbano) y arietes de Final
## Fall 2 pegados a su pared al salir del todo sin cambiar recorrido ni tiempos.

const C := preload("res://engine/physics_constants.gd")
const ACTS := [
	"res://levels/final_fall/act_1/final_fall_1.tscn",
	"res://levels/final_fall/act_2/final_fall_2.tscn",
	"res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"res://levels/peak_panic/act_2/peak_panic_2.tscn",
	"res://levels/wood_works/act_1/wood_works_1.tscn",
	"res://levels/wood_works/act_2/wood_works_2.tscn",
]
const FF2_SCENE := "res://levels/final_fall/act_2/final_fall_2.tscn"
## Imagen de los carámbanos (Spike) en Peak Panic: nunca deben cubrir un pincho fijo.
const ICICLE_IMAGE_ID := 2923
## Separación máxima admitida entre spawn_x y el borde sólido de la pared (px).
## id 9 pasa de 15 a 8; ids 17, 231 y 331 quedan en 11 (5 px dentro de la pared).
const MAX_RAM_WALL_DIST := 11
const MAX_RAM_ID9_WALL_DIST := 9


## Todos los pinchos fijos de los seis actos se cuelgan en un slot de su capa
## justo antes de una pieza sólida de suelo/pared que no tapa su punta ni es un
## carámbano, manteniendo su z_index de capa (por delante del fondo).
func test_pinchos_detras_del_suelo_en_los_seis_actos() -> Variant:
	var total := 0
	for path: String in ACTS:
		var sc: Node2D = load(path).instantiate()
		if not sc.setup(Vector2i(520, 240), true):
			sc.free()
			return "no se armó %s" % path
		sc.flush_staged_setup()
		var lv: Level = sc.level
		var ov: LevelObjectsView = sc.objects_view
		var dec: LevelDecor = sc.decor
		var data: Dictionary = LevelDataCache.get_json(lv.layout_path)
		var assets_dir := LevelDecor.images_source_of(lv.layout_path)
		var manifest: Dictionary = LevelDataCache.get_json(ZoneRules.manifest_of(assets_dir))["images"]
		var by_id := {}
		for e: Dictionary in data.get("objects", []):
			by_id[int(e["id"])] = e
		var imgs := {}
		for s: Spikes in lv.spikes:
			total += 1
			var err := _check_spike(path, s, by_id[s.id], manifest, ov, dec, assets_dir, imgs)
			if err != "":
				sc.free()
				return err
		# Un tick extra no debe mover los sprites ni volver a buscar decorado.
		var parents := {}
		for s: Spikes in lv.spikes:
			parents[s.id] = ov.sprite_of(s.get_instance_id()).get_parent()
		ov.tick()
		for s: Spikes in lv.spikes:
			if ov.sprite_of(s.get_instance_id()).get_parent() != parents[s.id]:
				var msg := "%s spike id=%d cambió de padre en tick()" % [path, s.id]
				sc.free()
				return msg
		sc.free()
	if total < 100:
		return "solo se comprobaron %d pinchos en los seis actos" % total
	return true


static func _check_spike(path: String, s: Spikes, le: Dictionary, manifest: Dictionary,
		ov: LevelObjectsView, dec: LevelDecor, assets_dir: String, imgs: Dictionary) -> String:
	var sp: Sprite2D = ov.sprite_of(s.get_instance_id())
	if sp == null:
		return "%s spike id=%d sin sprite" % [path, s.id]
	var layer := int(le["layer"])
	var layer_node: Node2D = dec.layer_nodes.get(layer)
	if layer_node == null:
		return "%s spike id=%d sin nodo de capa %d" % [path, s.id, layer]
	var parent := sp.get_parent()
	if parent == ov or parent.get_parent() != layer_node:
		return "%s spike id=%d no está dentro de un slot de la capa %d" % [path, s.id, layer]
	if sp.z_as_relative:
		return "%s spike id=%d conserva z_as_relative = true" % [path, s.id]
	if sp.z_index != layer_node.z_index:
		return "%s spike id=%d z_index %d != capa %d" % [path, s.id, sp.z_index, layer_node.z_index]
	var slot_idx := parent.get_index()
	if slot_idx + 1 >= layer_node.get_child_count():
		return "%s spike id=%d slot sin pieza detrás" % [path, s.id]
	var cover := layer_node.get_child(slot_idx + 1) as Sprite2D
	if cover == null or not cover.has_meta("solid"):
		return "%s spike id=%d pieza siguiente no es sólida" % [path, s.id]
	var cimg := int(cover.get_meta("image", -1))
	if cimg == ICICLE_IMAGE_ID:
		return "%s spike id=%d quedó detrás de un carámbano (%d)" % [path, s.id, cimg]
	var img: Dictionary = manifest[str(int(le["image"]))]
	var w := int(img["width"])
	var h := int(img["height"])
	var left := int(le["x"]) - int(img["hotspot"][0])
	var top := int(le["y"]) - int(img["hotspot"][1])
	var tip: Rect2i
	match s.direction:
		"up":
			tip = Rect2i(left + 2, top, maxi(1, w - 4), 3)
		"down":
			tip = Rect2i(left + 2, top + h - 3, maxi(1, w - 4), 3)
		"left":
			tip = Rect2i(left, top + 2, 3, maxi(1, h - 4))
		_:
			tip = Rect2i(left + w - 3, top + 2, 3, maxi(1, h - 4))
	var cr := Rect2i(LevelDecor.sprite_rect(cover))
	var inter := cr.intersection(tip)
	if inter.size.x > 0 and inter.size.y > 0:
		if not imgs.has(cimg):
			var p := ProjectSettings.globalize_path(LevelDecor.image_path(cimg, assets_dir))
			imgs[cimg] = Image.load_from_file(p) if FileAccess.file_exists(p) else null
		var pim: Image = imgs[cimg]
		if pim != null:
			for wy in range(inter.position.y, inter.end.y):
				for wx in range(inter.position.x, inter.end.x):
					var lx := (wx - cr.position.x) % pim.get_width()
					var ly := (wy - cr.position.y) % pim.get_height()
					if pim.get_pixel(lx, ly).a > 0.1:
						return "%s spike id=%d punta tapada por img=%d en (%d,%d)" % [
							path, s.id, cimg, wx, wy]
	return ""


## Posición, caja y daño de un pincho fijo no cambian al dibujarse detrás del suelo.
func test_pincho_conserva_posicion_caja_y_dano() -> Variant:
	var sc: Node2D = load("res://levels/final_fall/act_1/final_fall_1.tscn").instantiate()
	if not sc.setup(Vector2i(520, 240), true):
		sc.free()
		return "no se armó Final Fall 1"
	sc.flush_staged_setup()
	var lv: Level = sc.level
	var s62: Spikes = null
	for s: Spikes in lv.spikes:
		if s.id == 62:
			s62 = s
			break
	if s62 == null:
		sc.free()
		return "no está el pincho id=62 en Final Fall 1"
	var ok_geom := s62.x == 8837 and s62.y == 969 and s62.width_pixels == C.SPIKES_WIDTH_PIXELS \
		and s62.y_radius == C.SPIKES_Y_RADIUS and s62.direction == "up"
	if not ok_geom:
		var msg := "pincho id=62 cambió: x=%d y=%d w=%d r=%d dir=%s" % [
			s62.x, s62.y, s62.width_pixels, s62.y_radius, s62.direction]
		sc.free()
		return msg
	var p: Player = sc.player
	p.rings = 5
	p.hurt = false
	p.dead = false
	p.set_pixel_position(s62.x, s62.y - s62.y_radius - C.SPIKES_SOLID_EXTRA_D3 - p.height_radius)
	p.ysp = 0
	p.grounded = true
	s62.loaded = true
	s62.step(lv)
	var hurt := p.hurt or p.rings < 5 or p.dead
	sc.free()
	return true if hurt else "el pincho id=62 no hirió al jugador encima"


## Todos los arietes de Final Fall 2 tienen su pared a <= 9 px de spawn_x
## (ids 9, 17, 231 y 331 acercados por apply_layout_fixes) y su base entra en
## la pared al salir del todo, conservando amplitud (40) y ángulo.
func test_arietes_ff2_pegados_a_la_pared() -> Variant:
	var sc: Node2D = load(FF2_SCENE).instantiate()
	if not sc.setup(Vector2i(520, 240), false):
		sc.free()
		return "no se armó Final Fall 2"
	var lv: Level = sc.level
	var m := lv.collision_map
	var data: Dictionary = LevelDataCache.get_json(lv.layout_path)
	var assets_dir := LevelDecor.images_source_of(lv.layout_path)
	var manifest: Dictionary = LevelDataCache.get_json(ZoneRules.manifest_of(assets_dir))["images"]
	var by_id := {}
	for e: Dictionary in data.get("objects", []):
		by_id[int(e["id"])] = e
	for ram: SpikedRam in lv.spiked_rams:
		var wall_x := _find_wall_x(m, ram)
		if wall_x < 0:
			var msg := "ariete id=%d sin pared sólida" % ram.id
			sc.free()
			return msg
		var dist := absi(ram.spawn_x - wall_x)
		var limit := MAX_RAM_ID9_WALL_DIST if ram.id == 9 else MAX_RAM_WALL_DIST
		if dist > limit:
			var msg := "ariete id=%d pared a %d px de spawn_x (%d vs %d, máx %d)" % [
				ram.id, dist, ram.spawn_x, wall_x, limit]
			sc.free()
			return msg
		var info: Dictionary = manifest[str(int(by_id[ram.id]["image"]))]
		var w := int(info["width"])
		var hs_x := int(info["hotspot"][0])
		var hs_off_x := (w + 1) / 2 - hs_x
		var x_ext := ram.spawn_x + SpikedRam.cos_offset(C.SPIKED_RAM_HALF_TENTHS, ram.phase_sign)
		var base_x := (x_ext - hs_off_x - hs_x) if ram.spike_side > 0 else (x_ext - hs_off_x - hs_x + w - 1)
		var inside := base_x <= wall_x if ram.spike_side > 0 else base_x >= wall_x
		if not inside:
			var msg := "ariete id=%d base despegada de la pared al salir (base=%d, wall=%d)" % [
				ram.id, base_x, wall_x]
			sc.free()
			return msg
		if absi(x_ext - ram.spawn_x) != C.SPIKED_RAM_AMPLITUDE:
			var msg := "ariete id=%d cambió amplitud: %d" % [ram.id, absi(x_ext - ram.spawn_x)]
			sc.free()
			return msg
	sc.free()
	return true


static func _find_wall_x(m: LevelCollisionMap, ram: SpikedRam) -> int:
	var dir_to_wall := -ram.spike_side
	var found := false
	var wall_x := -1
	var probe := ram.spawn_x + dir_to_wall * 28
	for d in range(0, 60):
		var px := probe - dir_to_wall * d
		var t: TileCollision = m.get_cell(LevelCollisionMap.Layer.A, px >> 4, ram.y >> 4)
		var sol := t != null and (int(t.widths[ram.y & 15]) >= 16 or int(t.heights[px & 15]) >= 16 \
			or (int(t.widths[ram.y & 15]) > 0 and (px & 15) >= 16 - int(t.widths[ram.y & 15])))
		if sol:
			found = true
			wall_x = px
		elif found:
			break
	return wall_x
