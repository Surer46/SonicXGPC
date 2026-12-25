class_name SpecialStageData
extends RefCounted
## Carga y caché de port/assets/special_stages/stages.json.
## Incluye las correcciones aprobadas de defectos del original (5RBC de fase 3).

static var _cache: Dictionary = {}


static func load_all() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var text := FileAccess.get_file_as_string(SpecialStageConstants.STAGES_JSON_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert(typeof(parsed) == TYPE_DICTIONARY, "stages.json inválido")
	_cache = _prepare_data(parsed)
	return _cache


static func get_stage(stage_number: int) -> Dictionary:
	var data := load_all()
	var stages: Array = data["stages"]
	var idx := stage_number - 1
	assert(idx >= 0 and idx < stages.size(), "Fase especial fuera de rango: %d" % stage_number)
	return stages[idx]


static func get_marker_rule(marker_type: String) -> Dictionary:
	var data := load_all()
	var catalog: Dictionary = data["marker_catalog"]
	return catalog.get(marker_type, {})


static func stage_count() -> int:
	var data := load_all()
	return (data["stages"] as Array).size()


static func clear_cache() -> void:
	_cache = {}


static func _prepare_data(raw: Dictionary) -> Dictionary:
	var catalog: Dictionary = raw.get("marker_catalog", {})
	var raw_stages: Array = raw.get("stages", [])
	var defects: Array = raw.get("unassigned_markers", {}).get("defects_x_non_negative", [])
	var prepared_stages: Array = []
	for s_var in raw_stages:
		var s: Dictionary = (s_var as Dictionary).duplicate(true)
		var markers: Array = s.get("markers", [])
		if int(s.get("stage", 0)) == SpecialStageConstants.DEFECT_STAGE_NUMBER:
			_inject_stage3_defects(s, markers, defects, catalog)
		markers.sort_custom(_sort_markers)
		s["markers"] = markers
		prepared_stages.append(s)
	return {
		"stages": prepared_stages,
		"marker_catalog": catalog,
		"scanner": raw.get("scanner", {}),
	}


static func _inject_stage3_defects(
	stage_dict: Dictionary,
	markers: Array,
	defects: Array,
	catalog: Dictionary
) -> void:
	var start_pos: Array = stage_dict.get("start_pos", [0, 0])
	var start_y := float(start_pos[1])
	for d_var in defects:
		var d: Dictionary = d_var
		var m_type := String(d.get("type", ""))
		if not catalog.has(m_type):
			continue
		var box: Array = d.get("box", [0, 0, 0, 0])
		var y := float(d.get("y", 0))
		var first_ov := start_y - (float(box[3]) + float(SpecialStageConstants.SCANNER_HOTSPOT_Y - 1))
		markers.append({
			"type": m_type,
			"object_handle": int(d.get("object_handle", 0)),
			"distance": start_y - y,
			"first_overlap_distance": first_ov,
			"x": float(d.get("x", 0)),
			"y": y,
			"box": box,
		})


static func _sort_markers(a: Dictionary, b: Dictionary) -> bool:
	var da := float(a.get("first_overlap_distance", 0.0))
	var db := float(b.get("first_overlap_distance", 0.0))
	if not is_equal_approx(da, db):
		return da < db
	return float(a.get("distance", 0.0)) < float(b.get("distance", 0.0))
