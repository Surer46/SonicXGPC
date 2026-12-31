"""Unit and integration tests for tools/fusion/export_audio.py and port/assets/audio/.

Run from the worktree root:
    python -I -B -m unittest discover -s tests\\fusion -t . -p "test_export_audio.py"
"""

from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
import wave
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
FUSION_TOOLS_DIR = REPO_ROOT / "tools" / "fusion"
for _p in (FUSION_TOOLS_DIR,):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))

import export_audio  # noqa: E402

AUDIO_DIR = REPO_ROOT / "port" / "assets" / "audio"


def _write_wav(path: Path, frequency: int, channels: int, frames: int) -> None:
    with wave.open(str(path), "wb") as wav_file:
        wav_file.setnchannels(channels)
        wav_file.setsampwidth(2)
        wav_file.setframerate(frequency)
        wav_file.writeframes(b"\x00\x00" * frames * channels)


_PCM_SUBFORMAT = bytes.fromhex("0100000000001000800000aa00389b71")
_FLOAT_SUBFORMAT = bytes.fromhex("0300000000001000800000aa00389b71")


def _write_wav_extensible(
    path: Path,
    frequency: int,
    channels: int,
    frames: int,
    subformat: bytes = _PCM_SUBFORMAT,
) -> bytes:
    bits = 16
    block_align = channels * 2
    byte_rate = frequency * block_align
    samples = bytes((index * 7) % 256 for index in range(frames * block_align))
    fmt = (
        struct.pack(
            "<HHIIHHHHI",
            0xFFFE,
            channels,
            frequency,
            byte_rate,
            block_align,
            bits,
            22,
            bits,
            0,
        )
        + subformat
    )
    body = (
        b"WAVE"
        + b"fmt "
        + struct.pack("<I", len(fmt))
        + fmt
        + b"data"
        + struct.pack("<I", len(samples))
        + samples
    )
    path.write_bytes(b"RIFF" + struct.pack("<I", len(body)) + body)
    return samples


def _parse_wav_chunks(data: bytes) -> dict[bytes, bytes]:
    chunks: dict[bytes, bytes] = {}
    pos = 12
    while pos + 8 <= len(data):
        chunk_id = data[pos : pos + 4]
        size = struct.unpack_from("<I", data, pos + 4)[0]
        chunks[chunk_id] = data[pos + 8 : pos + 8 + size]
        pos += 8 + size + (size & 1)
    return chunks


def _ogg_page(
    payload: bytes,
    granule: int,
    serial: int = 1,
    sequence: int = 0,
    header_type: int = 0,
) -> bytes:
    lacing: list[int] = []
    remaining = len(payload)
    while remaining >= 255:
        lacing.append(255)
        remaining -= 255
    lacing.append(remaining)
    header = (
        b"OggS"
        + bytes((0, header_type))
        + struct.pack("<qII", granule, serial, sequence)
        + b"\x00\x00\x00\x00"
        + bytes((len(lacing),))
        + bytes(lacing)
    )
    return header + payload


def _write_ogg(path: Path, frequency: int, channels: int, granule: int) -> None:
    ident = b"\x01vorbis" + struct.pack(
        "<IBIiiiBB", 0, channels, frequency, 0, 0, 0, 0xB8, 1
    )
    data = _ogg_page(ident, 0, header_type=2) + _ogg_page(b"\x00" * 16, granule, sequence=1, header_type=4)
    path.write_bytes(data)


class TestExportAudioUnits(unittest.TestCase):
    """Tests with invented files; no .mfa and no original Sounds folder."""

    def test_normalize_id(self) -> None:
        self.assertEqual(export_audio.normalize_id("00game over"), "00game_over")
        self.assertEqual(export_audio.normalize_id("A  Cheap---trick!"), "a_cheap_trick")
        self.assertEqual(export_audio.normalize_id("Canción Ñoña"), "cancion_nona")
        self.assertEqual(export_audio.normalize_id("  ___S3K_4E... "), "s3k_4e")
        self.assertEqual(export_audio.normalize_id("ding fix.wav"), "ding_fix_wav")

    def test_extensible_pcm_wav_is_converted_with_same_samples(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            sounds = tmp_path / "sounds"
            sounds.mkdir()
            source = sounds / "Ding Extensible.wav"
            samples = _write_wav_extensible(source, 44100, 2, 4410)
            out = tmp_path / "out"
            entries = export_audio.export_from_uses(
                {"Ding Extensible": [1]}, sounds, out
            )
            self.assertEqual(entries[0]["id"], "ding_extensible")
            self.assertEqual(entries[0]["duracion_ms"], 100)
            output = (out / "efectos" / "ding_extensible.wav").read_bytes()
            chunks = _parse_wav_chunks(output)
            fmt = chunks[b"fmt "]
            self.assertEqual(len(fmt), 16)
            self.assertEqual(struct.unpack_from("<H", fmt, 0)[0], 1)
            self.assertEqual(
                struct.unpack_from("<HIIHH", fmt, 2),
                (2, 44100, 44100 * 4, 4, 16),
            )
            self.assertEqual(chunks[b"data"], samples)
            self.assertEqual(struct.unpack_from("<I", output, 4)[0], len(output) - 8)

    def test_normal_wav_is_copied_byte_for_byte(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            sounds = tmp_path / "sounds"
            sounds.mkdir()
            source = sounds / "Normal.wav"
            _write_wav(source, 22050, 1, 2205)
            out = tmp_path / "out"
            export_audio.export_from_uses({"Normal": [2]}, sounds, out)
            self.assertEqual(
                (out / "efectos" / "normal.wav").read_bytes(),
                source.read_bytes(),
            )

    def test_repeated_sound_plays_whole_loops_and_fades_to_silence(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            sounds = tmp_path / "sounds"
            sounds.mkdir()
            source = sounds / "Eggmobile.wav"
            loop = struct.pack("<4h", 1000, -1000, 2000, -2000) * 1000
            with wave.open(str(source), "wb") as wav_file:
                wav_file.setnchannels(2)
                wav_file.setsampwidth(2)
                wav_file.setframerate(10000)
                wav_file.writeframes(loop)
            out = tmp_path / "out"
            entry = export_audio.export_from_uses({"Eggmobile": [52]}, sounds, out)[0]
            loops, fade_ms = export_audio.REPEATED_SOUNDS["Eggmobile"]
            with wave.open(str(out / entry["archivo"])) as wav_file:
                frames = wav_file.readframes(wav_file.getnframes())
                self.assertEqual(wav_file.getnframes(), 2000 * loops + 10 * fade_ms)
            self.assertEqual(entry["duracion_ms"], 200 * loops + fade_ms)
            self.assertEqual(frames[: len(loop) * loops], loop * loops)
            tail = struct.unpack(f"<{20 * fade_ms}h", frames[len(loop) * loops :])
            self.assertEqual(tail[0], 1000)
            self.assertLess(max(abs(v) for v in tail[-200:]), 30)

    def test_extensible_non_pcm_subformat_raises(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            sounds = tmp_path / "sounds"
            sounds.mkdir()
            _write_wav_extensible(
                sounds / "Ding Flotante.wav", 44100, 2, 441, _FLOAT_SUBFORMAT
            )
            with self.assertRaises(ValueError) as ctx:
                export_audio.export_from_uses(
                    {"Ding Flotante": [1]}, sounds, tmp_path / "out"
                )
            self.assertIn("subformato no PCM", str(ctx.exception))
            self.assertIn("Ding Flotante.wav", str(ctx.exception))

    def test_wav_duration_frequency_and_channels(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "test.wav"
            _write_wav(path, 44100, 2, 44100)
            self.assertEqual(export_audio.measure_audio(path), (1000, 44100, 2))
            path2 = Path(tmp) / "short.wav"
            _write_wav(path2, 22050, 1, 11025)
            self.assertEqual(export_audio.measure_audio(path2), (500, 22050, 1))

    def test_ogg_last_granule_over_frequency(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "test.ogg"
            _write_ogg(path, 48000, 2, 120000)
            self.assertEqual(export_audio.measure_audio(path), (2500, 48000, 2))
            path2 = Path(tmp) / "odd.ogg"
            _write_ogg(path2, 48000, 2, 107486)
            self.assertEqual(export_audio.measure_audio(path2), (2239, 48000, 2))

    def test_name_collision_raises(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            sounds = Path(tmp) / "sounds"
            sounds.mkdir()
            _write_wav(sounds / "A B.wav", 44100, 1, 4410)
            _write_wav(sounds / "a-b.wav", 44100, 1, 4410)
            uses = {"A B": [1], "a-b": [2]}
            with self.assertRaises(ValueError) as ctx:
                export_audio.export_from_uses(uses, sounds, Path(tmp) / "out")
            self.assertIn("Colisión", str(ctx.exception))

    def test_missing_file_error_names_sound(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            sounds = Path(tmp) / "sounds"
            sounds.mkdir()
            uses = {"Sonido Que No Existe": [1]}
            with self.assertRaises(ValueError) as ctx:
                export_audio.export_from_uses(uses, sounds, Path(tmp) / "out")
            self.assertIn("Sonido Que No Existe", str(ctx.exception))

    def test_export_from_invented_files_is_deterministic(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            sounds = tmp_path / "sounds"
            sounds.mkdir()
            short_wav = sounds / "Sound Ring!.wav"
            long_ogg = sounds / "Café Theme!.ogg"
            _write_wav(short_wav, 44100, 1, 8820)
            _write_ogg(long_ogg, 44100, 2, 44100 * 12)
            uses = {"Sound Ring!": [1, 3, 1], "Café Theme!": [9, 10]}
            out_a = tmp_path / "a"
            out_b = tmp_path / "b"
            entries_a = export_audio.export_from_uses(uses, sounds, out_a)
            entries_b = export_audio.export_from_uses(uses, sounds, out_b)
            self.assertEqual(entries_a, entries_b)
            self.assertEqual([e["id"] for e in entries_a], ["cafe_theme", "sound_ring"])
            by_id = {e["id"]: e for e in entries_a}
            self.assertEqual(by_id["sound_ring"]["categoria"], "efectos")
            self.assertEqual(by_id["sound_ring"]["duracion_ms"], 200)
            self.assertEqual(by_id["sound_ring"]["escenas"], [1, 3])
            self.assertEqual(by_id["sound_ring"]["canales"], 1)
            self.assertEqual(by_id["cafe_theme"]["categoria"], "musica")
            self.assertEqual(by_id["cafe_theme"]["duracion_ms"], 12000)
            self.assertEqual(by_id["cafe_theme"]["frecuencia"], 44100)
            self.assertEqual(by_id["cafe_theme"]["canales"], 2)
            files_a = sorted(
                p.relative_to(out_a).as_posix()
                for p in out_a.rglob("*")
                if p.is_file()
            )
            files_b = sorted(
                p.relative_to(out_b).as_posix()
                for p in out_b.rglob("*")
                if p.is_file()
            )
            self.assertEqual(files_a, files_b)
            self.assertEqual(
                files_a,
                ["audio.json", "efectos/sound_ring.wav", "musica/cafe_theme.ogg"],
            )
            for rel in files_a:
                self.assertEqual((out_a / rel).read_bytes(), (out_b / rel).read_bytes())
            self.assertEqual(
                (out_a / "efectos/sound_ring.wav").read_bytes(),
                short_wav.read_bytes(),
            )
            self.assertEqual(
                (out_a / "musica/cafe_theme.ogg").read_bytes(),
                long_ogg.read_bytes(),
            )
            payload = json.loads((out_a / "audio.json").read_text(encoding="utf-8"))
            self.assertEqual(payload["schema_version"], 1)
            self.assertEqual(payload["audios"], entries_a)


class TestExportedAudio(unittest.TestCase):
    """Integration tests over port/assets/audio/ without the .mfa or Sounds."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.audio_json = json.loads(
            (AUDIO_DIR / "audio.json").read_text(encoding="utf-8")
        )

    def test_schema_and_121_unique_sorted_entries(self) -> None:
        self.assertEqual(self.audio_json["schema_version"], 1)
        entries = self.audio_json["audios"]
        self.assertEqual(len(entries), 124)
        ids = [e["id"] for e in entries]
        self.assertEqual(len(set(ids)), 124)
        self.assertEqual(ids, sorted(ids))
        names = {e["nombre"] for e in entries}
        self.assertIn("Explosion", names)
        self.assertIn("Special Stage", names)

    def test_wood_works_sounds_mark_scene_13_or_14(self) -> None:
        names = {
            "Arrow Land",
            "Arrow Launch",
            "Launched",
            "Rumbling",
            "Wood Works Act 1",
            "Wood Works Act 2",
        }
        by_name = {e["nombre"]: e for e in self.audio_json["audios"]}
        self.assertEqual(names, names & set(by_name))
        for name in sorted(names):
            with self.subTest(sound=name):
                self.assertTrue(
                    {13, 14} & set(by_name[name]["escenas"]),
                    f"{name} no marca la escena 13 ni la 14: {by_name[name]['escenas']}",
                )

    def test_desert_dash_sounds_mark_scene_15_or_16(self) -> None:
        names = {
            "45",
            "Desert Dash Act 1",
            "Desert Dash Act 2",
            "VS Metal Sonic",
        }
        by_name = {e["nombre"]: e for e in self.audio_json["audios"]}
        self.assertEqual(names, names & set(by_name))
        for name in sorted(names):
            with self.subTest(sound=name):
                self.assertTrue(
                    {15, 16} & set(by_name[name]["escenas"]),
                    f"{name} no marca la escena 15 ni la 16: {by_name[name]['escenas']}",
                )

    def test_peak_panic_sounds_mark_scene_11_or_12(self) -> None:
        entries = self.audio_json["audios"]
        names = {
            "Peak Panic Act 1",
            "Peak Panic Act 2",
            "Snowboard",
            "Fang Boss 2",
            "IcerFreeze",
            "S3K_4E",
            "S3K_6B",
            "Something is falling",
        }
        by_name = {e["nombre"]: e for e in entries}
        for name in sorted(names):
            with self.subTest(sound=name):
                self.assertIn(name, by_name)
                self.assertTrue(
                    {11, 12} & set(by_name[name]["escenas"]),
                    f"{name} no marca la escena 11 ni la 12: {by_name[name]['escenas']}",
                )

    def test_port_only_sounds_mark_every_frame(self) -> None:
        by_name = {e["nombre"]: e for e in self.audio_json["audios"]}
        frames = [0, 1, 2, 3, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 52]
        for name in ("Explosion", "S3K_6B"):
            with self.subTest(sound=name):
                self.assertIn(name, by_name)
                self.assertEqual(by_name[name]["escenas"], frames)

    def test_files_exist_and_no_extra_audio_files(self) -> None:
        entries = self.audio_json["audios"]
        declared = {e["archivo"] for e in entries}
        actual = {
            p.relative_to(AUDIO_DIR).as_posix()
            for p in AUDIO_DIR.rglob("*")
            if p.is_file()
            and p.name != "audio.json"
            and not p.name.endswith(".import")
        }
        self.assertEqual(actual, declared)
        for entry in entries:
            with self.subTest(audio=entry["id"]):
                path = AUDIO_DIR / entry["archivo"]
                self.assertTrue(path.is_file(), f"Missing {path}")
                self.assertGreater(path.stat().st_size, 0, f"Empty {path}")
                self.assertEqual(entry["archivo"].split("/")[0], entry["categoria"])

    def test_no_import_uses_importer_keep(self) -> None:
        import_files = sorted(AUDIO_DIR.rglob("*.import"))
        self.assertTrue(import_files)
        for path in import_files:
            with self.subTest(path=path.relative_to(AUDIO_DIR).as_posix()):
                text = path.read_text(encoding="utf-8")
                self.assertNotIn('importer="keep"', text)
        ding_import = AUDIO_DIR / "efectos" / "ding.wav.import"
        self.assertTrue(ding_import.is_file())
        self.assertIn('importer="wav"', ding_import.read_text(encoding="utf-8"))

    def test_positive_duration_and_coherent_category(self) -> None:
        base_scenes = set(export_audio.FRAME_INDICES)
        for entry in self.audio_json["audios"]:
            with self.subTest(audio=entry["id"]):
                self.assertGreater(entry["duracion_ms"], 0)
                self.assertGreater(entry["frecuencia"], 0)
                self.assertGreater(entry["canales"], 0)
                self.assertIn(entry["categoria"], ("musica", "efectos"))
                if entry["duracion_ms"] >= 10000:
                    self.assertEqual(entry["categoria"], "musica")
                else:
                    self.assertEqual(entry["categoria"], "efectos")
                self.assertTrue(entry["escenas"])
                self.assertEqual(entry["escenas"], sorted(set(entry["escenas"])))
                valid_scenes = (
                    set(export_audio.EXTRA_SOUNDS[entry["nombre"]])
                    if entry["nombre"] in export_audio.EXTRA_SOUNDS
                    else base_scenes
                )
                self.assertLessEqual(set(entry["escenas"]), valid_scenes)


if __name__ == "__main__":
    unittest.main()
