extends RefCounted
## A229: los datos y animaciones del fondo de Final Fall viven en su carpeta de
## zona (port/levels/final_fall/) y LevelParallax los recibe por perfil.
##
## Comprueba que el perfil de cada acto está registrado y que sus tablas (las
## que antes estaban dentro de level_parallax.gd) se conservan tal cual: estados
## de `background`, visibilidad, continuación horizontal, signo de la Y y
## periodo del bucle (F9 G225, F10 G222/G209).

const C = preload("res://engine/physics_constants.gd")
const BG := preload("res://levels/final_fall/common/final_fall_background.gd")
const PARALLAX := preload("res://levels/final_fall/common/final_fall_parallax.gd")
const RULES := preload("res://levels/final_fall/common/final_fall_rules.gd")
const LEVEL_PARALLAX := preload("res://engine/presentation/level/level_parallax.gd")
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"


func test_perfiles_registrados_por_frame() -> Variant:
	var p9: RefCounted = LEVEL_PARALLAX.profile_for(C.FRAME_FINAL_FALL_1)
	var p10: RefCounted = LEVEL_PARALLAX.profile_for(C.FRAME_FINAL_FALL_2)
	if p9 == null or p10 == null:
		return "perfiles registrados: acto 1 %s, acto 2 %s" % [str(p9), str(p10)]
	var got := [p9.supports_frame(C.FRAME_FINAL_FALL_1),
		p9.supports_frame(C.FRAME_FINAL_FALL_2),
		p10.supports_frame(C.FRAME_FINAL_FALL_2),
		LEVEL_PARALLAX.profile_for(3) == null,
		LEVEL_PARALLAX.register_profile(3, p9)]
	var want := [true, false, true, true, false]
	if got != want:
		return "soporte/registro: %s esperado %s" % [str(got), str(want)]
	return true


func test_build_solo_con_frame() -> Variant:
	var px: Node2D = LEVEL_PARALLAX.new()
	var ok: bool = px.build(LAYOUT_1, C.FRAME_FINAL_FALL_1)
	var n: int = px.pieces.size()
	var has_profile: bool = px.profile != null
	var bad: bool = px.build(LAYOUT_1, 3)
	var n_after: int = px.pieces.size() + px.get_child_count()
	px.free()
	if not ok or n != 12 or not has_profile or bad or n_after != 0:
		return "build: ok=%s piezas=%d perfil=%s frame 3=%s restos=%d" % [
			str(ok), n, str(has_profile), str(bad), n_after]
	return true


func test_visibilidad_de_los_dos_actos() -> Variant:
	var f1_out: Dictionary = PARALLAX.FF1_VISIBILITY.get(BG.FF1_OUTSIDE, {})
	var f1_in: Dictionary = PARALLAX.FF1_VISIBILITY.get(BG.FF1_INSIDE, {})
	var f2_out: Dictionary = PARALLAX.FF2_VISIBILITY.get(BG.FF2_OUTSIDE, {})
	var f2_out2: Dictionary = PARALLAX.FF2_VISIBILITY.get(BG.FF2_OUTSIDE_2, {})
	var f2_in: Dictionary = PARALLAX.FF2_VISIBILITY.get(BG.FF2_INSIDE, {})
	var f2_169: Dictionary = PARALLAX.FF2_VISIBILITY_16_9.get(BG.FF2_OUTSIDE, {})
	var got := [
		f1_out.get("hp1.1"), f1_out.get("Level_Parallax_Piece0"),
		f1_in.get("hp1.1"), f1_in.get("Level_Parallax_Piece0"),
		f2_out2.get("hp1.2"), f2_out.get("hp1.2"), f2_out.get("ff2. 6"),
		f2_out.get("hp1. 7"), f2_in.get("hp1. 3"), f2_in.get("ff2. 6"),
		f2_169.get("hp1.2"), f2_169.get("hp1. 7"),
	]
	var want := [false, true, true, false,
		false, true, true, false, true, false, false, true]
	if got != want:
		return "visibilidad: %s esperado %s" % [str(got), str(want)]
	return true


func test_continuacion_horizontal_por_pieza() -> Variant:
	var p9: RefCounted = LEVEL_PARALLAX.profile_for(C.FRAME_FINAL_FALL_1)
	var p10: RefCounted = LEVEL_PARALLAX.profile_for(C.FRAME_FINAL_FALL_2)
	var wide: Dictionary = p10.horizontal_edge("hp1. 7")
	var centered: Dictionary = p10.horizontal_edge("ff2. 6")
	var tile2: Dictionary = p10.horizontal_edge("hp1.4")
	var tile1: Dictionary = p9.horizontal_edge("hp1. 7")
	var got := [int(wide.get("mode", -1)), str(wide.get("texture", "")),
		int(centered.get("mode", -1)), str(centered.get("texture", "")),
		int(centered.get("center_x", -1)), int(tile2.get("mode", -1)), int(tile1.get("mode", -1))]
	var want := [LEVEL_PARALLAX.HEdge.WIDE,
		"res://assets/final_fall/parallax/ff2_islands_wide.png",
		LEVEL_PARALLAX.HEdge.CENTERED,
		"res://assets/final_fall/parallax/ff2_death_egg.png", 265,
		LEVEL_PARALLAX.HEdge.TILE, LEVEL_PARALLAX.HEdge.TILE]
	if got != want:
		return "continuación: %s esperado %s" % [str(got), str(want)]
	return true


func test_signo_y_bucle_vertical() -> Variant:
	var p9: RefCounted = LEVEL_PARALLAX.profile_for(C.FRAME_FINAL_FALL_1)
	var p10: RefCounted = LEVEL_PARALLAX.profile_for(C.FRAME_FINAL_FALL_2)
	var got := [p9.y_sign(), p10.y_sign(),
		p9.vertical_loop_period("hp1.3"),
		p10.vertical_loop_period("hp1.3"),
		p10.vertical_loop_period("hp1.2")]
	var want := [1, -1, 0, int(C.PARALLAX_FF2_HP1_3_LIMIT), 0]
	if got != want:
		return "signo/bucle: %s esperado %s" % [str(got), str(want)]
	return true


## Las reglas de la zona conservan sus alias de los estados de `background`.
func test_alias_de_los_estados() -> Variant:
	var got := [RULES.BG_STATE_FF1_OUTSIDE, RULES.BG_STATE_FF1_INSIDE,
		RULES.BG_STATE_FF2_OUTSIDE_2, RULES.BG_STATE_FF2_OUTSIDE, RULES.BG_STATE_FF2_INSIDE]
	var want := [BG.FF1_OUTSIDE, BG.FF1_INSIDE, BG.FF2_OUTSIDE_2, BG.FF2_OUTSIDE, BG.FF2_INSIDE]
	if got != want:
		return "alias: %s esperado %s" % [str(got), str(want)]
	return true
