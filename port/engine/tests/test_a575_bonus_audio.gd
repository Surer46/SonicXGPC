extends RefCounted
## A575: los tres audios de Bonus Stages están en audio.json, cargan y las
## dos músicas se repiten.

const EXPECTED := [
	["0a_bonus_stage", "0A Bonus Stage", "musica", 48000, 2, [44, 45, 46, 47, 48, 49, 50]],
	["bonus_stage_select", "Bonus Stage Select", "musica", 44100, 2, [5]],
	["s3k_a0", "S3K_A0", "efectos", 44100, 2, [44, 45, 46, 47, 48, 49, 50]],
]


static func _json_entries_by_id() -> Dictionary:
	var text := FileAccess.get_file_as_string(AudioCatalog.CATALOG_JSON_PATH)
	var data: Variant = JSON.parse_string(text)
	var by_id: Dictionary = {}
	if data is Dictionary and data.get("audios") is Array:
		for item: Variant in data["audios"]:
			if item is Dictionary and item.has("id"):
				by_id[str(item["id"])] = item
	return by_id


func test_tres_audios_en_catalogo_y_cargan() -> Variant:
	var by_id := _json_entries_by_id()
	if by_id.is_empty():
		return "no se pudo leer %s" % AudioCatalog.CATALOG_JSON_PATH
	for spec: Array in EXPECTED:
		var id := str(spec[0])
		var nombre := str(spec[1])
		var categoria := str(spec[2])
		var freq := int(spec[3])
		var ch := int(spec[4])
		var escenas: Array = spec[5]
		if not by_id.has(id):
			return "falta '%s' en audio.json" % id
		var raw: Dictionary = by_id[id]
		var escenas_got: Array[int] = []
		for v: Variant in raw.get("escenas", []):
			escenas_got.append(int(v))
		var got := [
			str(raw.get("nombre", "")),
			str(raw.get("categoria", "")),
			int(raw.get("frecuencia", 0)),
			int(raw.get("canales", 0)),
			escenas_got,
		]
		var want := [nombre, categoria, freq, ch, escenas]
		if got != want:
			return "entrada '%s': %s; esperado %s" % [id, str(got), str(want)]
		var dur_ms := int(raw.get("duracion_ms", 0))
		if dur_ms <= 0:
			return "'%s' duracion_ms inválido: %d" % [id, dur_ms]
		var entry := AudioCatalog.get_entry(id)
		if entry.is_empty():
			return "AudioCatalog no tiene '%s'" % id
		var stream := AudioCatalog.load_stream(id, false)
		if stream == null:
			return "no cargó el stream de '%s'" % id
		if stream.get_length() <= 0.0:
			return "'%s' duración del stream <= 0: %f" % [id, stream.get_length()]
	return true


func test_dos_musicas_se_repiten() -> Variant:
	var music_ids := ["0a_bonus_stage", "bonus_stage_select"]
	for id: String in music_ids:
		var entry := AudioCatalog.get_entry(id)
		var nombre := str(entry.get("nombre", ""))
		if not SampleNames.is_music_sample(nombre):
			return "'%s' no está marcado como música" % nombre
		var no_loop := AudioCatalog.load_stream(id, false) as AudioStreamOggVorbis
		if no_loop == null:
			return "'%s' no cargó como OggVorbis sin bucle" % id
		if no_loop.loop:
			return "'%s' no debe tener bucle al cargar sin loop" % id
		var looped := AudioCatalog.load_stream(id, true) as AudioStreamOggVorbis
		if looped == null:
			return "'%s' no cargó como OggVorbis con bucle" % id
		if not looped.loop:
			return "'%s' debe repetirse al cargar con loop = true" % id
		var audio := GameAudio.new()
		var ok := audio.play_music(nombre, true)
		var state := [ok, audio.is_music_playing(), audio.current_music_id(), audio.is_music_looping()]
		audio.stop_all()
		audio.free()
		if state != [true, true, id, true]:
			return "play_music('%s', true): %s; esperado [true, true, '%s', true]" % [
				nombre, str(state), id
			]
	if SampleNames.is_music_sample("S3K_A0"):
		return "'S3K_A0' no debe ser música"
	return true
