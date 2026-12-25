extends RefCounted
## A180: LevelDecor no crea sprites para entradas de decorado con
## visible_at_start == false (máscaras de colisión invisibles de los túneles
## de Final Fall 2), mantiene los sprites visibles de los túneles y no cambia
## los sprites del Acto 1.

const ACT1_LAYOUT := "res://assets/final_fall/layout/act1.json"
const ACT2_LAYOUT := "res://assets/final_fall/layout/act2.json"

const INVISIBLE_HANDLES: Array[int] = [1280, 1215, 1195, 1243, 1306, 1308, 1252, 1253, 260]
const VISIBLE_TUNNEL_HANDLES: Array[int] = [1162, 1265, 1284, 1264]


static func _read_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func _sprite_by_draw_order(decor: LevelDecor) -> Dictionary:
	var out := {}
	for layer_idx in decor.layer_nodes:
		var layer: Node2D = decor.layer_nodes[layer_idx]
		for child in layer.get_children():
			var s := child as Sprite2D
			if s != null:
				out[int(s.get_meta("draw_order"))] = {"layer": int(layer_idx), "sprite": s}
	return out


func test_acto2_no_crea_sprites_para_decorado_invisible() -> Variant:
	var data := _read_json(ACT2_LAYOUT)
	var invisible_orders: Array[int] = []
	var bad_flag := ""
	var expected_visible := 0
	var drawn_layers := {}
	for l: Dictionary in data["layers"]:
		if bool(l.get("exported", false)) and LevelDecor.LAYER_SPEC.has(str(l.get("name", ""))):
			drawn_layers[int(l["index"])] = true
	for e: Dictionary in data["decor"]:
		var h := int(e["object_handle"])
		var has_flag := e.has("visible_at_start")
		var is_vis := bool(e.get("visible_at_start", true))
		if INVISIBLE_HANDLES.has(h):
			if not has_flag or is_vis:
				bad_flag = "handle %d draw_order %d sin visible_at_start=false" % [h, int(e["draw_order"])]
				break
			invisible_orders.append(int(e["draw_order"]))
		else:
			if has_flag:
				bad_flag = "handle %d no debería tener visible_at_start" % h
				break
			if drawn_layers.has(int(e["layer"])):
				expected_visible += 1
	if bad_flag != "":
		return bad_flag
	if invisible_orders.is_empty():
		return "no se encontraron entradas invisibles en act2.json"

	var decor := LevelDecor.new()
	if not decor.build(ACT2_LAYOUT):
		decor.free()
		return "LevelDecor.build falló en Acto 2"
	var by_order := _sprite_by_draw_order(decor)
	var leaked: Array[int] = []
	for order in invisible_orders:
		if by_order.has(order):
			leaked.append(order)
	var got_count := decor.sprite_count
	decor.free()
	if not leaked.is_empty():
		return "se crearon sprites para decorado invisible (draw_order=%s)" % str(leaked)
	if got_count != expected_visible:
		return "sprite_count Acto 2: %d esperado %d" % [got_count, expected_visible]
	return true


func test_acto2_crea_sprites_para_tuneles_visibles() -> Variant:
	var data := _read_json(ACT2_LAYOUT)
	var manifest := _read_json(PlayerAnimationData.MANIFEST_PATH)
	var images: Dictionary = manifest["images"]
	var targets: Array[Dictionary] = []
	var seen_handles := {}
	for e: Dictionary in data["decor"]:
		var h := int(e["object_handle"])
		if VISIBLE_TUNNEL_HANDLES.has(h):
			targets.append(e)
			seen_handles[h] = true
	for h in VISIBLE_TUNNEL_HANDLES:
		if not seen_handles.has(h):
			return "falta handle visible %d en act2.json" % h

	var decor := LevelDecor.new()
	if not decor.build(ACT2_LAYOUT):
		decor.free()
		return "LevelDecor.build falló en Acto 2"
	var by_order := _sprite_by_draw_order(decor)
	var error := ""
	for e in targets:
		var order := int(e["draw_order"])
		if not by_order.has(order):
			error = "falta sprite para handle %d draw_order %d" % [int(e["object_handle"]), order]
			break
		var rec: Dictionary = by_order[order]
		var s: Sprite2D = rec["sprite"]
		var id := int(e["image"])
		var hs: Array = images[str(id)]["hotspot"]
		var want_pos := Vector2(int(e["x"]) - int(hs[0]), int(e["y"]) - int(hs[1]))
		if int(rec["layer"]) != int(e["layer"]) or int(s.get_meta("image")) != id \
				or s.texture == null or not s.visible or s.position != want_pos:
			error = "sprite túnel handle %d mal montado: layer=%d pos=%s vis=%s" % [
				int(e["object_handle"]), int(rec["layer"]), str(s.position), str(s.visible)]
			break
	decor.free()
	if error != "":
		return error
	return true


func test_acto1_crea_los_mismos_sprites_que_antes() -> Variant:
	var data := _read_json(ACT1_LAYOUT)
	var want_by_layer := {}
	for l: Dictionary in data["layers"]:
		if bool(l.get("exported", false)) and LevelDecor.LAYER_SPEC.has(str(l.get("name", ""))):
			want_by_layer[int(l["index"])] = 0
	for e: Dictionary in data["decor"]:
		if e.has("visible_at_start"):
			return "act1.json no debería tener visible_at_start (draw_order=%d)" % int(e["draw_order"])
		var idx := int(e["layer"])
		if want_by_layer.has(idx):
			want_by_layer[idx] += 1

	var decor := LevelDecor.new()
	if not decor.build(ACT1_LAYOUT):
		decor.free()
		return "LevelDecor.build falló en Acto 1"
	var got_by_layer := {}
	for idx in want_by_layer:
		got_by_layer[idx] = decor.layer_nodes[idx].get_child_count()
	var total := decor.sprite_count
	decor.free()
	var want_total := 0
	for idx in want_by_layer:
		want_total += int(want_by_layer[idx])
	if got_by_layer != want_by_layer or total != 1312 or total != want_total:
		return "Acto 1 sprites: total=%d esperado=%d capas=%s" % [total, want_total, str(got_by_layer)]
	return true
