extends RefCounted
## A175: los efectos arrancan tras el silencio inicial de su WAV.

const DIR := "res://assets/audio/efectos/"
const DEMO_DIR := "res://assets/audio_demo/efectos/"
const THRESHOLD_PERCENT := 1
const MARGIN_MS := 2.0
const MIN_SKIP_MS := 8.0
## La tabla guarda dos decimales.
const TOLERANCE_MS := 0.01
const WAV_FORMATS: Array[int] = [1, 0xFFFE]


## Milisegundos hasta la primera muestra por encima del umbral; -1 si el archivo
## no es PCM de 8, 16 o 24 bits.
static func _onset_ms(path: String) -> float:
	var b := FileAccess.get_file_as_bytes(path)
	var pos := 12
	var format := 0
	var channels := 0
	var rate := 0
	var bits := 0
	var start := 0
	var size := 0
	while pos + 8 <= b.size():
		var tag := b.slice(pos, pos + 4).get_string_from_ascii()
		var length := b.decode_u32(pos + 4)
		if tag == "fmt ":
			format = b.decode_u16(pos + 8)
			channels = b.decode_u16(pos + 10)
			rate = b.decode_u32(pos + 12)
			bits = b.decode_u16(pos + 22)
		elif tag == "data":
			start = pos + 8
			size = mini(length, b.size() - start)
		pos += 8 + length + (length & 1)
	if not WAV_FORMATS.has(format) or not [8, 16, 24].has(bits) or size == 0:
		return -1.0
	var width := bits >> 3
	var values := PackedInt32Array()
	values.resize(size / width)
	var peak := 0
	for i in values.size():
		var o := start + i * width
		var v := 0
		if bits == 8:
			v = b[o] - 128
		elif bits == 16:
			v = b.decode_s16(o)
		else:
			v = b[o] | (b[o + 1] << 8) | (b[o + 2] << 16)
			if v >= 0x800000:
				v -= 0x1000000
		values[i] = v
		peak = maxi(peak, absi(v))
	for i in values.size():
		if absi(values[i]) * 100 > peak * THRESHOLD_PERCENT:
			return float(i / channels) * 1000.0 / float(rate)
	return 0.0


func test_la_tabla_coincide_con_los_wav() -> Variant:
	var measured: Dictionary = {}
	var seen := 0
	for entry in AudioCatalog.effect_entries():
		var path := str(entry["path"])
		if not path.ends_with(".wav"):
			continue
		var onset := _onset_ms(path)
		if onset < 0.0:
			return "%s: no se pudo medir" % path
		seen += 1
		if onset - MARGIN_MS >= MIN_SKIP_MS:
			measured[str(entry["id"])] = onset - MARGIN_MS
	var files := 0
	for dir_path: String in [DIR, DEMO_DIR]:
		if not DirAccess.dir_exists_absolute(dir_path):
			continue
		for f in DirAccess.get_files_at(dir_path):
			if f.ends_with(".wav"):
				files += 1
	if seen == 0 or seen != files:
		return "medidos %d de %d WAV" % [seen, files]
	for id: String in measured:
		if not SampleLeadIn.SKIP_MS.has(id):
			return "%s falta en la tabla (%.2f ms)" % [id, measured[id]]
	for id: String in SampleLeadIn.SKIP_MS:
		if not measured.has(id):
			return "%s sobra en la tabla" % id
		if absf(float(SampleLeadIn.SKIP_MS[id]) - float(measured[id])) > TOLERANCE_MS:
			return "%s: tabla %.2f, medido %.2f" % [id, SampleLeadIn.SKIP_MS[id], measured[id]]
	return true


## [punto de arranque, duración guardada, duración del archivo] tras play_effect.
static func _play(key: String, loop: bool = false) -> Array:
	var audio := GameAudio.new()
	var out: Array = []
	if audio.play_effect(key, GameAudio.SIDE_CENTER_CHANNEL, loop):
		out = [audio.last_effect_start(), audio.last_effect_duration(),
			AudioCatalog.load_stream(key, loop).get_length()]
	audio.stop_all()
	audio.free()
	return out


static func _check(key: String, start: float, loop: bool = false) -> Variant:
	var got := _play(key, loop)
	if got.is_empty():
		return "%s: no sonó" % key
	if not is_equal_approx(got[0], start):
		return "%s: empieza en %f; esperado %f" % [key, got[0], start]
	if not is_equal_approx(got[1], got[2] - start):
		return "%s: duración %f; esperada %f" % [key, got[1], got[2] - start]
	return true


func test_los_efectos_con_silencio_empiezan_en_su_punto() -> Variant:
	for pair: Array in [[SampleNames.DASH, 0.03351], ["18flame", 0.06476], ["20lightning", 0.04807]]:
		var result: Variant = _check(pair[0], pair[1])
		if typeof(result) != TYPE_BOOL:
			return result
	return true


func test_sin_silencio_bucles_y_jingles_empiezan_en_cero() -> Variant:
	var keys: Array[String] = [SampleNames.SKID, SampleNames.JUMP]
	keys.append_array(SampleNames.LOOPED)
	keys.append_array(SampleNames.MUSIC_JINGLES)
	for key in keys:
		var result: Variant = _check(key, 0.0, SampleNames.LOOPED.has(key))
		if typeof(result) != TYPE_BOOL:
			return result
	# Un efecto con silencio en la tabla tampoco lo salta si se pide en bucle.
	return _check(SampleNames.DASH, 0.0, true)
