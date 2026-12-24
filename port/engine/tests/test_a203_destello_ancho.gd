extends RefCounted
## A203: el destello blanco del jefe cubre la vista entera en los dos actos
## para todos los anchos (320, 384, 427, 520 y 576 px), en su punto máximo y
## mientras la cámara se mueve durante la salida.

const H := preload("res://engine/tests/helpers.gd")
const VIEW :=preload("res://engine/presentation/level/level_objects_view.gd")
const LEVEL_FX := preload("res://engine/presentation/level/level_effects.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const WIDTHS := [320, 384, 427, 520, 576]
const VIEW_H := 240
const FADE_IN := BossFlash.FADE_IN_TICKS
const FADE_OUT := BossFlash.FADE_OUT_TICKS
const EPS := 0.001


func _run_act(frame: int) -> Variant:
	var bad: Array = []
	for w: int in WIDTHS:
		var screen := Vector2i(w, VIEW_H)
		var sc: Node2D = (SCENE_1 if frame == 9 else SCENE_2).instantiate()
		sc.setup(screen, false, ReplayInput.new())
		var level: Level = sc.level
		var boss: BossActor = H.eggman(level) if frame == 9 else H.zone_boss(level)
		if boss == null:
			boss = FangBoss.create(1, "Active 8", 800, 120)
			H.set_boss(level, FangBoss, boss)
		var v: LevelObjectsView = VIEW.new()
		v.setup(level)
		var cam := level.camera
		boss.flash_on = true
		for _i in range(FADE_IN):
			v.tick()
		var rect := v.effects.boss_flash_rect()
		if rect == null:
			bad.append("Acto %d ancho %d: sin destello en el máximo" % [frame, w])
			v.free()
			sc.free()
			continue
		if rect.position != Vector2(cam.cam_x, cam.view_y()) \
				or rect.size != Vector2(screen):
			bad.append("Acto %d ancho %d máximo: pos=%s size=%s (esperado pos=%s size=%s)" % [
				frame, w, str(rect.position), str(rect.size),
				str(Vector2(cam.cam_x, cam.view_y())), str(Vector2(screen))])
		if absf(rect.color.a - 1.0) >= EPS:
			bad.append("Acto %d ancho %d máximo: alfa=%s (esperado 1.0)" % [frame, w, str(rect.color.a)])
		if rect.z_index != LEVEL_FX.BOSS_FLASH_Z:
			bad.append("Acto %d ancho %d: z_index=%d (esperado %d)" % [
				frame, w, rect.z_index, LEVEL_FX.BOSS_FLASH_Z])
		boss.flash_on = false
		var start_x := cam.cam_x
		var start_y := cam.view_y()
		for step in range(1, FADE_OUT):
			cam.cam_x = start_x + step * 3
			cam.cam_y = start_y + step
			v.tick()
			rect = v.effects.boss_flash_rect()
			if rect == null:
				bad.append("Acto %d ancho %d salida tick %d: liberado antes de tiempo" % [frame, w, step])
				break
			var expected_pos := Vector2(cam.cam_x, cam.view_y())
			if rect.position != expected_pos or rect.size != Vector2(screen):
				bad.append("Acto %d ancho %d salida tick %d: pos=%s size=%s (esperado pos=%s size=%s)" % [
					frame, w, step, str(rect.position), str(rect.size),
					str(expected_pos), str(Vector2(screen))])
				break
		v.tick()
		if v.effects.boss_flash_rect() != null:
			bad.append("Acto %d ancho %d: sigue vivo tras %d ticks de salida" % [frame, w, FADE_OUT])
		v.free()
		sc.free()
	return true if bad.is_empty() else str(bad)


func test_destello_cubre_vista_acto_1() -> Variant:
	return _run_act(9)


func test_destello_cubre_vista_acto_2() -> Variant:
	return _run_act(10)
