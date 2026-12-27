extends RefCounted
## A435: no precargar pistas vacías de jefes.

const H := preload("res://engine/tests/helpers.gd")


class TrackBoss extends BossActor:
	var track := ""

	func preload_track() -> String:
		return track


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


func test_pistas_de_jefe_vacias_y_reales() -> Variant:
	AudioCatalog.clear_cache()
	var lv: Level = H.BossLevel.new()
	lv.zone = ZoneRules.new()
	lv.load_map(H.flat_floor_map(), null, 9)
	var empty_boss := TrackBoss.new()
	var track_boss := TrackBoss.new()
	track_boss.track = SampleNames.SUPER_MUSIC
	lv.bosses.append(empty_boss)
	lv.bosses.append(track_boss)

	LevelMusic.preload_level_tracks(lv)
	var has_real_request := AudioCatalog.pending_preload_count() > 0 \
			or AudioCatalog.is_cached(SampleNames.SUPER_MUSIC, true)
	var res: Variant = _expect("pista real de jefe solicitada", has_real_request, true)
	lv.free()
	return res
