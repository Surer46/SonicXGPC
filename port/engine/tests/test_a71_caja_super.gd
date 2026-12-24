extends RefCounted
## A71: la caja Super (Monitor_SuperForm) y su icono al romperse
## (MonitorIcon_SuperForm) muestran la esmeralda dorada del HUD, no la S.

const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(400, 240)

const SUPER_BOX_PATH := "res://assets/ui/hud/caja_super.png"
const SUPER_ICON_PATH := "res://assets/ui/hud/efecto_super.png"
const STATIC_FRAME_PATH := "res://assets/final_fall/images/4201.png"
const ACT1_SUPER_LAYOUT_ID := 251
const HANDLE_SUPER_ICON := 442
const HANDLE_10RINGS_ICON := 419


static func _scene(packed: PackedScene) -> Node2D:
	var sc: Node2D = packed.instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	return sc


## Devuelve los monitores super_form del nivel; si el acto no trae ninguno
## dentro del mapa (Acto 1 solo tiene plantillas en x < 0), instancia uno con
## una entrada Monitor_SuperForm del layout de ese acto.
static func _super_layout_id(level: Level) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(level.layout_path))
	if typeof(data) == TYPE_DICTIONARY:
		for e: Dictionary in (data as Dictionary).get("objects", []):
			if str(e.get("kind", "")) == "monitor" and e.get("params") is Dictionary \
					and str((e["params"] as Dictionary).get("content", "")) == "super_form":
				return int(e["id"])
	return ACT1_SUPER_LAYOUT_ID


static func _ensure_super_monitors(level: Level) -> Array:
	var supers := level.monitors.filter(func(m: Monitor) -> bool:
		return m.content == "super_form")
	if supers.is_empty():
		var m := Monitor.new()
		m.id = _super_layout_id(level)
		m.content = "super_form"
		m.x = 500
		m.y = 500
		m.active = true
		m.loaded = true
		level.monitors.append(m)
		supers = [m]
	else:
		for m: Monitor in supers:
			m.active = true
			m.loaded = true
	return supers


static func _view(level: Level) -> LevelObjectsView:
	var v: LevelObjectsView = VIEW.new()
	v.culling = false
	v.setup(level)
	return v


static func _tex_path(sprite: Sprite2D) -> String:
	return sprite.texture.resource_path if sprite != null and sprite.texture != null else ""


# La caja Super usa caja_super.png en los dos actos y conserva 4201.png en el
# cuadro de estática.
func test_caja_super_usa_esmeralda_en_ambos_actos() -> Variant:
	var acts := [["acto 1", SCENE_1], ["acto 2", SCENE_2]]
	var error := ""
	for pair: Array in acts:
		if error != "":
			break
		var label: String = pair[0]
		var sc := _scene(pair[1])
		var level: Level = sc.level
		var supers := _ensure_super_monitors(level)
		var v := _view(level)
		for m: Monitor in supers:
			var sp := v.sprite_of(m.get_instance_id())
			var path := _tex_path(sp)
			if path != SUPER_BOX_PATH:
				error = "%s: caja id=%d usa %s, esperado %s" % [label, m.id, path, SUPER_BOX_PATH]
				break
		if error == "":
			# Velocidad 15 con paso 100: 14 ticks llevan al cuadro 2 (4201.png).
			for _i in 14:
				v.tick()
			var sp0 := v.sprite_of((supers[0] as Monitor).get_instance_id())
			var static_path := _tex_path(sp0)
			if static_path != STATIC_FRAME_PATH:
				error = "%s: cuadro de estática usa %s, esperado %s" % [label, static_path, STATIC_FRAME_PATH]
		v.free()
		sc.free()
	return true if error == "" else error


# Las demás cajas conservan su imagen original del .mfa.
func test_demas_cajas_conservan_su_imagen() -> Variant:
	var acts := [["acto 1", SCENE_1], ["acto 2", SCENE_2]]
	var error := ""
	for pair: Array in acts:
		if error != "":
			break
		var label: String = pair[0]
		var sc := _scene(pair[1])
		var level: Level = sc.level
		var others := level.monitors.filter(func(m: Monitor) -> bool:
			return m.active and m.content != "super_form")
		for m: Monitor in others:
			m.loaded = true
		var v := _view(level)
		if others.is_empty():
			error = "%s: sin cajas distintas de super_form" % label
		else:
			for m: Monitor in others:
				var sp := v.sprite_of(m.get_instance_id())
				var path := _tex_path(sp)
				if path == SUPER_BOX_PATH or path == SUPER_ICON_PATH \
						or not path.begins_with("res://assets/final_fall/images/"):
					error = "%s: caja %s (id=%d) usa %s" % [label, m.content, m.id, path]
					break
		v.free()
		sc.free()
	return true if error == "" else error


# Al romper la caja Super, el icono que sube es la esmeralda; en otra caja, el
# icono original.
func test_icono_al_romper_caja_super_es_esmeralda() -> Variant:
	var acts := [["acto 1", SCENE_1], ["acto 2", SCENE_2]]
	var error := ""
	for pair: Array in acts:
		if error != "":
			break
		var label: String = pair[0]
		var sc := _scene(pair[1])
		var level: Level = sc.level
		var super_mon: Monitor = _ensure_super_monitors(level)[0]
		var other_mon: Monitor = null
		for m: Monitor in level.monitors:
			if m.active and m.content == "10rings":
				m.loaded = true
				other_mon = m
				break
		var v := _view(level)
		if other_mon == null:
			error = "%s: falta monitor 10rings" % label
		else:
			super_mon.broken = true
			other_mon.broken = true
			v.tick()
			var super_icons: Array = v.effects.of_handle(HANDLE_SUPER_ICON)
			var other_icons: Array = v.effects.of_handle(HANDLE_10RINGS_ICON)
			if super_icons.size() != 1:
				error = "%s: iconos super_form=%d, esperado 1" % [label, super_icons.size()]
			else:
				var sp_super: Sprite2D = super_icons[0].sprite
				var path := _tex_path(sp_super)
				if path != SUPER_ICON_PATH:
					error = "%s: icono super_form usa %s, esperado %s" % [label, path, SUPER_ICON_PATH]
			if error == "":
				if other_icons.size() != 1:
					error = "%s: iconos 10rings=%d, esperado 1" % [label, other_icons.size()]
				else:
					var sp_other: Sprite2D = other_icons[0].sprite
					var other_path := _tex_path(sp_other)
					if other_path == SUPER_ICON_PATH \
							or not other_path.begins_with("res://assets/final_fall/images/"):
						error = "%s: icono 10rings usa %s" % [label, other_path]
		v.free()
		sc.free()
	return true if error == "" else error
