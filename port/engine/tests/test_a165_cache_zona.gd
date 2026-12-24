extends RefCounted
## A165: al cambiar de zona se vacían PlayerAnimationData._cache (salvo
## personajes jugables) y LevelParallax._dedither_cache; al reiniciar o pasar
## de acto se conservan; volver a entrar monta lo mismo; PlayerAnimator usa
## C.SKID_MIN_SPEED sin constante local.

const C = preload("res://engine/physics_constants.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const OTHER_ZONE := "res://levels/otra_zona"
const SONIC_HANDLE := PlayerAnimator.SONIC_OBJECT_HANDLE
const LEVEL_OBJECT_HANDLE := 462  # Effects_Dust01


func _anim_key(handle: int) -> String:
	return "%s|%s|%d" % [PlayerAnimationData.ANIMATIONS_PATH, PlayerAnimationData.MANIFEST_PATH, handle]


func _enter(packed: PackedScene) -> Node2D:
	var sc: Node2D = packed.instantiate()
	if not sc.setup():
		sc.free()
		return null
	return sc


func _parallax_snapshot(sc: Node2D) -> Dictionary:
	var out := {}
	if sc == null or sc.parallax == null:
		return out
	for p in sc.parallax.pieces:
		out[p.object] = {
			"tex_w": p.sprite.texture.get_width() if p.sprite.texture != null else 0,
			"tex_h": p.sprite.texture.get_height() if p.sprite.texture != null else 0,
			"modulate": p.sprite.modulate,
			"pos": p.sprite.position,
			"box_height": p.box_height,
			"loop_period": p.loop_period,
		}
	return out


func test_cambiar_de_zona_vacia_nivel_y_dedither_y_conserva_personaje() -> Variant:
	LevelZoneCache.enter(OTHER_ZONE)
	var sc := _enter(SCENE_1)
	if sc == null:
		return "acto 1: setup() falló"
	var sonic_data := PlayerAnimationData.for_object(SONIC_HANDLE)
	var obj_data := PlayerAnimationData.for_object(LEVEL_OBJECT_HANDLE)
	if sonic_data == null or obj_data == null:
		sc.free()
		return "no se pudieron cargar animaciones de prueba"
	if LevelParallax._dedither_cache.is_empty():
		sc.free()
		return "LevelParallax._dedither_cache debería estar lleno tras cargar Final Fall 1"

	var kept_tex: Texture2D = null
	for k in LevelParallax._dedither_cache:
		if LevelParallax._dedither_cache[k] is Texture2D:
			kept_tex = LevelParallax._dedither_cache[k]
			break
	var sprite := Sprite2D.new()
	sprite.texture = kept_tex
	var expected_w := kept_tex.get_width() if kept_tex != null else -1
	sc.free()

	LevelZoneCache.enter(OTHER_ZONE)
	var err := ""
	if not LevelParallax._dedither_cache.is_empty():
		err = "cambiar de zona no vació LevelParallax._dedither_cache (%d entradas)" % LevelParallax._dedither_cache.size()
	elif not PlayerAnimationData._cache.has(_anim_key(SONIC_HANDLE)):
		err = "cambiar de zona soltó PlayerSkin_Sonic (%d)" % SONIC_HANDLE
	elif PlayerAnimationData._cache[_anim_key(SONIC_HANDLE)] != sonic_data:
		err = "cambiar de zona reemplazó la instancia de PlayerSkin_Sonic"
	elif PlayerAnimationData._cache.has(_anim_key(LEVEL_OBJECT_HANDLE)):
		err = "cambiar de zona no soltó el objeto del nivel (%d)" % LEVEL_OBJECT_HANDLE
	elif kept_tex != null and (not is_instance_valid(sprite.texture) or sprite.texture.get_width() != expected_w):
		err = "la textura en uso por otro nodo dejó de ser válida tras soltar la caché"
	sprite.free()
	return err if err != "" else true


func test_reinicio_y_cambio_de_acto_conservan_caches() -> Variant:
	LevelZoneCache.enter(OTHER_ZONE)
	var sc1 := _enter(SCENE_1)
	if sc1 == null:
		return "acto 1: setup() falló"
	var sonic_data := PlayerAnimationData.for_object(SONIC_HANDLE)
	var obj_data := PlayerAnimationData.for_object(LEVEL_OBJECT_HANDLE)
	var dedither_count := LevelParallax._dedither_cache.size()
	if dedither_count == 0:
		sc1.free()
		return "dedither vacío tras acto 1"
	var first_key: Variant = LevelParallax._dedither_cache.keys()[0]
	var first_val: Variant = LevelParallax._dedither_cache[first_key]
	sc1.free()

	var sc_restart := _enter(SCENE_1)
	if sc_restart == null:
		return "reinicio: setup() falló"
	sc_restart.free()
	if LevelParallax._dedither_cache.size() < dedither_count or LevelParallax._dedither_cache.get(first_key) != first_val:
		return "reiniciar vació LevelParallax._dedither_cache"
	if PlayerAnimationData._cache.get(_anim_key(SONIC_HANDLE)) != sonic_data:
		return "reiniciar vació PlayerSkin_Sonic"
	if PlayerAnimationData._cache.get(_anim_key(LEVEL_OBJECT_HANDLE)) != obj_data:
		return "reiniciar vació el objeto del nivel"

	var sc2 := _enter(SCENE_2)
	if sc2 == null:
		return "acto 2: setup() falló"
	sc2.free()
	if LevelParallax._dedither_cache.get(first_key) != first_val:
		return "pasar al acto 2 vació LevelParallax._dedither_cache"
	if PlayerAnimationData._cache.get(_anim_key(SONIC_HANDLE)) != sonic_data:
		return "pasar al acto 2 vació PlayerSkin_Sonic"
	if PlayerAnimationData._cache.get(_anim_key(LEVEL_OBJECT_HANDLE)) != obj_data:
		return "pasar al acto 2 vació el objeto del nivel"
	return true


func test_volver_a_entrar_monta_lo_mismo() -> Variant:
	LevelZoneCache.enter(OTHER_ZONE)
	var sc1 := _enter(SCENE_1)
	if sc1 == null:
		return "primera entrada: setup() falló"
	var snap1 := _parallax_snapshot(sc1)
	var obj1 := PlayerAnimationData.for_object(LEVEL_OBJECT_HANDLE)
	var obj1_anims := obj1.animation_count()
	sc1.free()

	LevelZoneCache.enter(OTHER_ZONE)
	if not LevelParallax._dedither_cache.is_empty():
		return "no se vació dedither antes de reentrar"
	if PlayerAnimationData._cache.has(_anim_key(LEVEL_OBJECT_HANDLE)):
		return "no se vació objeto de nivel antes de reentrar"

	var sc2 := _enter(SCENE_1)
	if sc2 == null:
		return "segunda entrada: setup() falló"
	var snap2 := _parallax_snapshot(sc2)
	var obj2 := PlayerAnimationData.for_object(LEVEL_OBJECT_HANDLE)
	sc2.free()

	if snap1 != snap2:
		return "parallax distinto tras volver a entrar: %s vs %s" % [str(snap1), str(snap2)]
	if obj2 == null or obj2.animation_count() != obj1_anims:
		return "animación de objeto distinta tras volver a entrar"
	if LevelParallax._dedither_cache.is_empty():
		return "dedither no se volvió a llenar al reentrar"
	return true


func test_skid_usa_constante_de_fisica() -> Variant:
	var p := Player.new()
	p.grounded = true
	p.move_lock = 0
	var inp := InputState.new()
	inp.left = true
	p.last_input = inp

	p.gsp = C.SKID_MIN_SPEED - 1
	var below := PlayerAnimator.anim_for(p, -1)
	p.gsp = C.SKID_MIN_SPEED
	var at_min := PlayerAnimator.anim_for(p, -1)
	p.free()

	if below == PlayerAnimator.ANIM_SKID:
		return "frenó bajo C.SKID_MIN_SPEED (%d)" % (C.SKID_MIN_SPEED - 1)
	if at_min != PlayerAnimator.ANIM_SKID:
		return "no frenó en C.SKID_MIN_SPEED (%d): anim=%d" % [C.SKID_MIN_SPEED, at_min]
	return true
