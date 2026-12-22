class_name EffectPcm
extends RefCounted
## Convierte efectos a WAV PCM de 16 bits, mono, 48000 Hz, para la salida rápida
## de Android (A177). Se puede llamar desde un hilo: no toca AudioCatalog.

const RATE := 48000
const DIR := "user://effects_pcm/"
## Subirla si cambia la conversión, para rehacer los archivos guardados.
const FORMAT_VERSION := 1
const HEADER_BYTES := 44
const BYTES_PER_FRAME := 2
const CHUNK_FRAMES := 4096


## Archivo WAV de una muestra, convertido solo si no está ya guardado.
## from_seconds: silencio inicial que se quita. Devuelve {path, seconds} o {}.
static func cached_wav(id: String, source_path: String, from_seconds: float,
		dir: String = DIR) -> Dictionary:
	var source := _source_md5(source_path)
	var stamp := ("%d|%f|%s" % [FORMAT_VERSION, from_seconds, source]).md5_text()
	var file_name := "%s.%s.wav" % [id, stamp]
	var path := dir.path_join(file_name)
	# Sin huella del origen no se puede saber si lo guardado sigue valiendo.
	if source == "" or not FileAccess.file_exists(path):
		var stream := load(source_path) as AudioStream
		if stream == null:
			return {}
		var bytes := encode(stream, from_seconds)
		if bytes.is_empty() or not _write(dir, file_name, id, bytes):
			return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var frames := float(file.get_length() - HEADER_BYTES) / BYTES_PER_FRAME
	return {"path": path, "seconds": frames / RATE}


## Bytes del archivo WAV completo; vacío si no se pudo decodificar.
static func encode(stream: AudioStream, from_seconds: float = 0.0) -> PackedByteArray:
	var playback := stream.instantiate_playback()
	var total := roundi((stream.get_length() - from_seconds) * RATE)
	if playback == null or total <= 0:
		return PackedByteArray()
	# mix_audio() entrega a la frecuencia de mezcla del equipo: se corrige aquí.
	var rate_scale := AudioServer.get_mix_rate() * AudioServer.playback_speed_scale / RATE
	var pcm := PackedByteArray()
	pcm.resize(total * BYTES_PER_FRAME)
	playback.start(from_seconds)
	var done := 0
	while done < total:
		var wanted := mini(CHUNK_FRAMES, total - done)
		var frames := playback.mix_audio(rate_scale, wanted)
		for i in mini(frames.size(), wanted):
			var mono := (frames[i].x + frames[i].y) * 0.5
			pcm.encode_s16((done + i) * BYTES_PER_FRAME, clampi(roundi(mono * 32767.0), -32768, 32767))
		done += mini(frames.size(), wanted)
		if frames.size() < wanted:
			break
	playback.stop()
	if done == 0:
		return PackedByteArray()
	pcm.resize(done * BYTES_PER_FRAME)
	return _header(pcm.size()) + pcm


static func _header(data_size: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(HEADER_BYTES)
	_tag(b, 0, "RIFF")
	b.encode_u32(4, HEADER_BYTES - 8 + data_size)
	_tag(b, 8, "WAVE")
	_tag(b, 12, "fmt ")
	b.encode_u32(16, 16)
	b.encode_u16(20, 1)  # PCM
	b.encode_u16(22, 1)  # mono
	b.encode_u32(24, RATE)
	b.encode_u32(28, RATE * BYTES_PER_FRAME)
	b.encode_u16(32, BYTES_PER_FRAME)
	b.encode_u16(34, BYTES_PER_FRAME * 8)
	_tag(b, 36, "data")
	b.encode_u32(40, data_size)
	return b


static func _tag(bytes: PackedByteArray, at: int, tag: String) -> void:
	for i in tag.length():
		bytes[at + i] = tag.unicode_at(i)


## Huella del recurso importado (también existe en la app exportada).
static func _source_md5(source_path: String) -> String:
	var remap := ConfigFile.new()
	if remap.load(source_path + ".import") != OK:
		return ""
	var imported := str(remap.get_value("remap", "path", ""))
	return FileAccess.get_md5(imported) if imported != "" else ""


## Escribe por un temporal (un corte no deja un WAV a medias) y borra las
## versiones anteriores de la misma muestra.
static func _write(dir: String, file_name: String, id: String, bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	for old in DirAccess.get_files_at(dir):
		if old.begins_with(id + "."):
			DirAccess.remove_absolute(dir.path_join(old))
	var temp := dir.path_join(file_name + ".tmp")
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_buffer(bytes)
	file.close()
	return stored and DirAccess.rename_absolute(temp, dir.path_join(file_name)) == OK
