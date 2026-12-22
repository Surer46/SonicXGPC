extends RefCounted
## A185: los efectos en bucle repiten la muestra entera.
## AudioCatalog.apply_loop() calcula loop_end con la duración real del recurso
## (get_length()), no con el tamaño de los datos: en QOA e IMA ADPCM los datos
## van comprimidos y dan menos muestras de las que tiene el sonido.

const H := preload("res://engine/tests/helpers.gd")


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


## WAV de 16 bits con `frames` muestras por canal (todas a cero).
static func _make_wav(stereo: bool, frames: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = stereo
	var data := PackedByteArray()
	data.resize(frames * (2 if stereo else 1) * 2)
	wav.data = data
	return wav


## Las dos muestras de SampleNames.LOOPED están importadas en QOA: el bucle
## tiene que llegar al total de muestras, no a data.size() / bytes por muestra.
func test_muestras_en_bucle_cubren_toda_la_muestra() -> Variant:
	for name in SampleNames.LOOPED:
		var path := AudioCatalog.resource_path(name)
		var loaded := load(path) as AudioStreamWAV
		if loaded == null:
			return "no carga %s" % path
		var wav := loaded.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		wav.loop_end = 0
		AudioCatalog.apply_loop(wav, true)
		var total := roundi(wav.get_length() * float(wav.mix_rate))
		var res: Variant = _expect(name + " modo", wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		if typeof(res) == TYPE_BOOL:
			res = _expect(name + " inicio", wav.loop_begin, 0)
		if typeof(res) == TYPE_BOOL and absi(wav.loop_end - total) > 1:
			res = "%s: loop_end=%d; esperado %d (±1)" % [name, wav.loop_end, total]
		if typeof(res) != TYPE_BOOL:
			return res
	return true


func test_wav_16_bits_mono() -> Variant:
	var wav := _make_wav(false, 200)
	AudioCatalog.apply_loop(wav, true)
	return _expect("mono", [wav.loop_mode, wav.loop_begin, wav.loop_end],
		[AudioStreamWAV.LOOP_FORWARD, 0, 200])


func test_wav_16_bits_estereo() -> Variant:
	var wav := _make_wav(true, 100)
	AudioCatalog.apply_loop(wav, true)
	return _expect("estéreo", [wav.loop_mode, wav.loop_begin, wav.loop_end],
		[AudioStreamWAV.LOOP_FORWARD, 0, 100])


func test_loop_end_previo_se_respeta() -> Variant:
	var wav := _make_wav(false, 200)
	wav.loop_end = 40
	AudioCatalog.apply_loop(wav, true)
	return _expect("loop_end previo", wav.loop_end, 40)


func test_sin_bucle_queda_desactivado() -> Variant:
	var wav := _make_wav(false, 200)
	AudioCatalog.apply_loop(wav, false)
	var stays := wav.loop_mode
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	AudioCatalog.apply_loop(wav, false)
	return _expect("sin bucle", [stays, wav.loop_mode],
		[AudioStreamWAV.LOOP_DISABLED, AudioStreamWAV.LOOP_DISABLED])
