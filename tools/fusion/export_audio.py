"""Deterministic exporter for the sounds used by ported and next scenes.

Reads the read-only Clickteam Fusion 2.5 .mfa via tools/fusion/mfa_reader.py,
collects every sound parameter (Sample) used by the frames in
FRAME_INDICES, copies the matching files from the Sounds folder byte-for-byte into
port/assets/audio/musica (>= 10 s) or port/assets/audio/efectos, and writes
audio.json.

Usage (from worktree root):
    python -I -B tools/fusion/export_audio.py <mfa> <carpeta Sounds> port/assets/audio
"""

from __future__ import annotations

import argparse
import array
import io
import json
import shutil
import struct
import sys
import unicodedata
import wave
from pathlib import Path
from typing import Any, Iterable, Mapping

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import mfa_reader  # noqa: E402

SCHEMA_VERSION = 1
FRAME_INDICES: tuple[int, ...] = (0, 1, 2, 3, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 52)
EXPECTED_SOUND_COUNT = 124
MUSIC_MIN_MS = 10_000

# Muestras que el port necesita aunque ningún evento de los frames portados
# las use. Se exportan y se marcan en todos los frames exportados: cualquier
# acto con badniks puede pedir la explosión. A152 (decisión de Zuy): el badnik
# destruido suena con la "Explosion" de la demo original; "boom" es el mismo
# archivo y no se exporta. "S3K_6B" es el sonido de reanudar la partida (Zuy).
PORT_ONLY_SOUNDS: tuple[str, ...] = ("Explosion", "S3K_6B")

# Muestras de Bonus Stages (frames 5 y 44..50) que el port necesita sin
# importar las plantillas de acto ni los sonidos sin uso de esos frames.
EXTRA_SOUNDS: dict[str, tuple[int, ...]] = {
    "0A Bonus Stage": (44, 45, 46, 47, 48, 49, 50),
    "Bonus Stage Select": (5,),
    "S3K_A0": (44, 45, 46, 47, 48, 49, 50),
}

# Zumbidos cortos que la escena original repite: vueltas enteras y milisegundos
# de más en los que se apagan, para que no se corten de golpe (Zuy).
REPEATED_SOUNDS: dict[str, tuple[int, int]] = {"Eggmobile": (2, 1500)}

_MP3_BITRATES: dict[tuple[int, int], tuple[int, ...]] = {
    (1, 1): (0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448),
    (1, 2): (0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384),
    (1, 3): (0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320),
    (2, 1): (0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256),
    (2, 2): (0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160),
    (2, 3): (0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160),
}

_MP3_SAMPLE_RATES: dict[int, tuple[int, int, int]] = {
    1: (44100, 48000, 32000),  # MPEG1
    2: (22050, 24000, 16000),  # MPEG2
    25: (11025, 12000, 8000),  # MPEG2.5
}

_PCM_SUBFORMAT = b"\x01\x00\x00\x00\x00\x00\x10\x00\x80\x00\x00\xaa\x00\x38\x9b\x71"


def normalize_id(name: str) -> str:
    """Lowercase ASCII id: strip accents, replace non a-z0-9 with one '_'."""
    decomposed = unicodedata.normalize("NFKD", name)
    no_marks = "".join(c for c in decomposed if not unicodedata.combining(c))
    lowered = no_marks.lower()
    chars: list[str] = []
    pending_sep = False
    for ch in lowered:
        if "a" <= ch <= "z" or "0" <= ch <= "9":
            if pending_sep and chars:
                chars.append("_")
            chars.append(ch)
            pending_sep = False
        else:
            pending_sep = True
    return "".join(chars)


def collect_sound_uses(mfa: mfa_reader.MFAReader) -> dict[str, list[int]]:
    """Return {sample_name: sorted_frame_indices} for the target frames."""
    uses: dict[str, set[int]] = {}
    for frame_index in FRAME_INDICES:
        frame = mfa.read_frame_events(frame_index)
        for event in frame.events:
            for clause in (*event.conditions, *event.actions):
                for param in clause.params:
                    if param.kind == "sample":
                        name = str(param.value["name"])
                        uses.setdefault(name, set()).add(frame_index)
    for name in PORT_ONLY_SOUNDS:
        uses[name] = set(FRAME_INDICES)
    for name, frames in EXTRA_SOUNDS.items():
        uses.setdefault(name, set()).update(frames)
    if len(uses) != EXPECTED_SOUND_COUNT:
        raise ValueError(
            f"Expected {EXPECTED_SOUND_COUNT} sound names, found {len(uses)}"
        )
    return {name: sorted(frames) for name, frames in sorted(uses.items())}


def _measure_wav(path: Path) -> tuple[int, int, int]:
    with wave.open(str(path), "rb") as wav_file:
        frames = wav_file.getnframes()
        frequency = wav_file.getframerate()
        channels = wav_file.getnchannels()
    if frequency <= 0 or channels <= 0 or frames <= 0:
        raise ValueError(f"WAV sin duración válida: {path.name}")
    duration_ms = int(round(frames * 1000 / frequency))
    return duration_ms, frequency, channels


def _measure_ogg(path: Path) -> tuple[int, int, int]:
    data = path.read_bytes()
    pos = 0
    channels: int | None = None
    frequency = 0
    stream_serial: int | None = None
    last_granule: int | None = None
    while pos + 27 <= len(data):
        if data[pos : pos + 4] != b"OggS":
            raise ValueError(f"Página Ogg inválida en {path.name} (offset {pos})")
        page_granule = struct.unpack_from("<q", data, pos + 6)[0]
        serial = struct.unpack_from("<I", data, pos + 14)[0]
        segment_count = data[pos + 26]
        table_end = pos + 27 + segment_count
        if table_end > len(data):
            raise ValueError(f"Página Ogg truncada en {path.name}")
        payload_len = sum(data[pos + 27 : table_end])
        payload_end = table_end + payload_len
        if payload_end > len(data):
            raise ValueError(f"Página Ogg truncada en {path.name}")
        payload = data[table_end:payload_end]
        pos = payload_end
        if channels is None:
            marker = payload.find(b"\x01vorbis")
            if marker >= 0 and marker + 16 <= len(payload):
                channels = payload[marker + 11]
                frequency = struct.unpack_from("<I", payload, marker + 12)[0]
                stream_serial = serial
        if (
            channels is not None
            and serial == stream_serial
            and page_granule >= 0
        ):
            last_granule = page_granule
    if channels is None or frequency <= 0 or channels <= 0:
        raise ValueError(f"OGG Vorbis sin cabecera válida: {path.name}")
    if last_granule is None or last_granule <= 0:
        raise ValueError(f"OGG Vorbis sin duración válida: {path.name}")
    duration_ms = int(round(last_granule * 1000 / frequency))
    return duration_ms, frequency, channels


def _decode_mp3_header(data: bytes, offset: int) -> dict[str, int] | None:
    if offset + 4 > len(data):
        return None
    header = struct.unpack_from(">I", data, offset)[0]
    if (header & 0xFFE00000) != 0xFFE00000:
        return None
    version_bits = (header >> 19) & 0x3
    if version_bits == 1:
        return None
    layer_bits = (header >> 17) & 0x3
    if layer_bits == 0:
        return None
    bitrate_index = (header >> 12) & 0xF
    sample_rate_index = (header >> 10) & 0x3
    if bitrate_index in (0, 15) or sample_rate_index == 3:
        return None
    padding = (header >> 9) & 0x1
    mode = (header >> 6) & 0x3
    version = 1 if version_bits == 3 else (2 if version_bits == 2 else 25)
    layer = 4 - layer_bits
    bitrate_kbps = _MP3_BITRATES[(1 if version == 1 else 2, layer)][bitrate_index]
    frequency = _MP3_SAMPLE_RATES[version][sample_rate_index]
    bitrate = bitrate_kbps * 1000
    if layer == 1:
        samples_per_frame = 384
        frame_length = (12 * bitrate // frequency + padding) * 4
    elif layer == 2:
        samples_per_frame = 1152
        frame_length = 144 * bitrate // frequency + padding
    else:
        samples_per_frame = 1152 if version == 1 else 576
        coefficient = 144 if version == 1 else 72
        frame_length = coefficient * bitrate // frequency + padding
    if frame_length <= 4:
        return None
    return {
        "version": version,
        "layer": layer,
        "mode": mode,
        "frequency": frequency,
        "samples_per_frame": samples_per_frame,
        "frame_length": frame_length,
    }


def _measure_mp3(path: Path) -> tuple[int, int, int]:
    data = path.read_bytes()
    offset = 0
    if data[:3] == b"ID3" and len(data) >= 10:
        size = (
            ((data[6] & 0x7F) << 21)
            | ((data[7] & 0x7F) << 14)
            | ((data[8] & 0x7F) << 7)
            | (data[9] & 0x7F)
        )
        offset = 10 + size
        if data[5] & 0x10:
            offset += 10
    info: dict[str, int] | None = None
    while offset + 4 <= len(data):
        info = _decode_mp3_header(data, offset)
        if info is not None:
            break
        offset += 1
    if info is None:
        raise ValueError(f"MP3 sin cabecera válida: {path.name}")

    side_info = 17 if info["mode"] == 3 else 32
    if info["version"] != 1:
        side_info = 9 if info["mode"] == 3 else 17
    xing_pos = offset + 4 + side_info
    total_frames = 0
    if data[xing_pos : xing_pos + 4] in (b"Xing", b"Info") and xing_pos + 8 <= len(data):
        flags = struct.unpack_from(">I", data, xing_pos + 4)[0]
        if flags & 0x1 and xing_pos + 12 <= len(data):
            total_frames = struct.unpack_from(">I", data, xing_pos + 8)[0]
    if total_frames == 0:
        pos = offset
        while pos + 4 <= len(data):
            frame = _decode_mp3_header(data, pos)
            if frame is None:
                break
            total_frames += 1
            pos += frame["frame_length"]
    if total_frames <= 0:
        raise ValueError(f"MP3 sin tramas válidas: {path.name}")
    frequency = info["frequency"]
    channels = 1 if info["mode"] == 3 else 2
    duration_ms = int(
        round(total_frames * info["samples_per_frame"] * 1000 / frequency)
    )
    return duration_ms, frequency, channels


def convert_wav_extensible(data: bytes, name: str) -> bytes | None:
    """Return PCM WAV bytes for WAVE_FORMAT_EXTENSIBLE, or None if not needed."""
    if len(data) < 12 or data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        return None
    chunks: list[tuple[bytes, bytes]] = []
    pos = 12
    fmt_index: int | None = None
    while pos + 8 <= len(data):
        chunk_id = data[pos : pos + 4]
        size = struct.unpack_from("<I", data, pos + 4)[0]
        payload_start = pos + 8
        payload_end = payload_start + size
        if chunk_id == b"fmt " and fmt_index is None:
            if payload_end <= len(data) and size >= 2:
                if struct.unpack_from("<H", data, payload_start)[0] != 0xFFFE:
                    return None
            fmt_index = len(chunks)
        if payload_end > len(data):
            raise ValueError(f"Chunk {chunk_id!r} truncado en {name}")
        payload = data[payload_start:payload_end]
        chunks.append((chunk_id, payload))
        pos = payload_end + (size & 1)
        if pos > len(data):
            raise ValueError(f"Chunk {chunk_id!r} truncado en {name}")
    if pos != len(data):
        raise ValueError(f"Datos sobrantes en {name}")
    if fmt_index is None:
        raise ValueError(f"WAV sin bloque fmt en {name}")
    fmt = chunks[fmt_index][1]
    if len(fmt) < 40:
        raise ValueError(f"WAV extensible truncado en {name}")
    subformat = fmt[24:40]
    if subformat != _PCM_SUBFORMAT:
        raise ValueError(
            f"WAV extensible con subformato no PCM en {name}: {subformat.hex()}"
        )
    channels, frequency, byte_rate, block_align, bits = struct.unpack_from(
        "<HIIHH", fmt, 2
    )
    pcm_fmt = struct.pack(
        "<HHIIHH", 1, channels, frequency, byte_rate, block_align, bits
    )
    body_parts = [b"WAVE"]
    for index, (chunk_id, payload) in enumerate(chunks):
        if index == fmt_index:
            payload = pcm_fmt
        body_parts.append(chunk_id)
        body_parts.append(struct.pack("<I", len(payload)))
        body_parts.append(payload)
        if len(payload) & 1:
            body_parts.append(b"\x00")
    body = b"".join(body_parts)
    return b"RIFF" + struct.pack("<I", len(body)) + body


def repeat_with_fade(data: bytes, loops: int, fade_ms: int) -> bytes:
    """Repeat a 16-bit PCM WAV loops times and keep looping while it fades out."""
    with wave.open(io.BytesIO(data)) as wav_in:
        params = wav_in.getparams()
        frames = wav_in.readframes(params.nframes)
    if params.sampwidth != 2:
        raise ValueError(f"Se esperaba PCM de 16 bits, no {params.sampwidth * 8}")
    samples = array.array("h", frames)
    if sys.byteorder == "big":
        samples.byteswap()
    channels = params.nchannels
    fade_frames = params.framerate * fade_ms // 1000
    out = samples * loops
    for frame in range(fade_frames):
        base = (frame % params.nframes) * channels
        for channel in range(channels):
            out.append(samples[base + channel] * (fade_frames - frame) // fade_frames)
    if sys.byteorder == "big":
        out.byteswap()
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as wav_out:
        wav_out.setnchannels(channels)
        wav_out.setsampwidth(2)
        wav_out.setframerate(params.framerate)
        wav_out.writeframes(out.tobytes())
    return buffer.getvalue()


def measure_audio(path: Path) -> tuple[int, int, int]:
    """Return (duracion_ms, frecuencia, canales) for wav, ogg or mp3."""
    suffix = path.suffix.lower()
    if suffix == ".wav":
        return _measure_wav(path)
    if suffix == ".ogg":
        return _measure_ogg(path)
    if suffix == ".mp3":
        return _measure_mp3(path)
    raise ValueError(f"Formato de audio no soportado: {path.name}")


def export_from_uses(
    uses: Mapping[str, Iterable[int]],
    sounds_dir: Path,
    out_dir: Path,
) -> list[dict[str, Any]]:
    """Copy used sounds from sounds_dir into out_dir and write audio.json."""
    files_by_stem: dict[str, list[Path]] = {}
    for path in sorted(sounds_dir.iterdir(), key=lambda p: p.name):
        if path.is_file():
            files_by_stem.setdefault(path.stem, []).append(path)

    entries: list[dict[str, Any]] = []
    sources: list[tuple[Path, str, str, bytes | None]] = []
    seen_ids: dict[str, str] = {}
    for name in sorted(uses):
        sound_id = normalize_id(name)
        if not sound_id:
            raise ValueError(f"El sonido {name!r} deja un id vacío")
        if sound_id in seen_ids:
            raise ValueError(
                f"Colisión de nombres: {seen_ids[sound_id]!r} y {name!r} "
                f"producen el mismo id {sound_id!r}"
            )
        seen_ids[sound_id] = name
        candidates = files_by_stem.get(name, [])
        if not candidates:
            raise ValueError(f"Falta el archivo del sonido {name!r} en {sounds_dir}")
        if len(candidates) > 1:
            raise ValueError(
                f"Varios archivos para el sonido {name!r}: "
                f"{[p.name for p in candidates]}"
            )
        source = candidates[0]
        extension = source.suffix.lower()
        converted = None
        if extension == ".wav":
            converted = convert_wav_extensible(source.read_bytes(), source.name)
        duration_ms, frequency, channels = measure_audio(source)
        if name in REPEATED_SOUNDS:
            loops, fade_ms = REPEATED_SOUNDS[name]
            converted = repeat_with_fade(converted or source.read_bytes(), loops, fade_ms)
            duration_ms = duration_ms * loops + fade_ms
        category = "musica" if duration_ms >= MUSIC_MIN_MS else "efectos"
        scenes = sorted(set(int(i) for i in uses[name]))
        entries.append(
            {
                "id": sound_id,
                "archivo": f"{category}/{sound_id}{extension}",
                "categoria": category,
                "nombre": name,
                "duracion_ms": duration_ms,
                "frecuencia": frequency,
                "canales": channels,
                "escenas": scenes,
            }
        )
        sources.append((source, category, f"{sound_id}{extension}", converted))

    entries.sort(key=lambda entry: entry["id"])
    out_dir.mkdir(parents=True, exist_ok=True)
    for source, category, filename, converted in sources:
        category_dir = out_dir / category
        category_dir.mkdir(parents=True, exist_ok=True)
        if converted is None:
            shutil.copyfile(source, category_dir / filename)
        else:
            (category_dir / filename).write_bytes(converted)
    payload = {"schema_version": SCHEMA_VERSION, "audios": entries}
    json_bytes = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    (out_dir / "audio.json").write_bytes(json_bytes)
    return entries


def export_audio(
    mfa_path: Path,
    sounds_dir: Path,
    out_dir: Path,
) -> list[dict[str, Any]]:
    """Collect sound uses from the .mfa and export them to out_dir."""
    with mfa_reader.MFAReader(mfa_path) as mfa:
        uses = collect_sound_uses(mfa)
    return export_from_uses(uses, sounds_dir, out_dir)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Export sounds used by ported scenes from .mfa."
    )
    parser.add_argument("mfa", type=Path, help="Path to read-only .mfa file")
    parser.add_argument("sounds_dir", type=Path, help="Path to Sounds folder")
    parser.add_argument("out_dir", type=Path, help="Output directory (port/assets/audio)")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    entries = export_audio(args.mfa, args.sounds_dir, args.out_dir)
    music = sum(1 for e in entries if e["categoria"] == "musica")
    effects = len(entries) - music
    print(f"{len(entries)} audios: {music} musica, {effects} efectos")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
