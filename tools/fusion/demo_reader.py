"""Read-only parser for the 2007 Sonic XG demo runtime executable (MMF2).

The demo ships as a Clickteam Multimedia Fusion 2 runtime ``.exe``: the game
data lives in a ``PAME`` block inside the PE overlay (byte 2,476,821 in the
2007 demo). From ``PAME + 16`` the data is a flat stream of chunks::

    u16 chunk_id, u16 mode, u32 size, size bytes of data

``mode == 0`` stores the data raw; ``mode == 1`` stores an 8-byte prefix
(u32 decompressed size + u32 compressed size) followed by a zlib stream.
No chunk is encrypted.

Chunks used by this frame (the Angel Island Destruction "Untitled" frame):

* ``0x2229`` FrameItems: u32 object count, then one framed entry per object
  (``0x4444`` header, ``0x4445`` name, ``0x4446`` properties, ``0x7F7F`` end).
  The header starts with ``u16 index`` and ``u16 type_id`` (same type ids as
  the .mfa: 1 Backdrop, 2 Active, ...). Texts are cp1252, not UTF-16.
* ``0x3333`` Frame: sub-chunks ``0x3334`` size (u32 width, u32 height, u32
  COLORREF background, u32 flags), ``0x3335`` name, ``0x3338`` instances and
  ``0x333D`` events, closed by ``0x7F7F``.
* ``0x6666`` ImageBank: u32 image count, then per image ``u32 handle``,
  ``u32 checksum``, ``u32 data size`` and a zlib stream. The decompressed
  image is a 32-byte header (u32 pixel size at 8, i16 width at 12, i16 height
  at 14, u8 graphic mode at 16, u8 flags at 17, i16 hotspot at 20/22, i16
  action point at 24/26, RGBA transparent color at 28) followed by the pixels.
  All 2,593 demo images use graphic mode 7 = 16-bit RGB565.
* ``0x6668`` SoundBank (only counted here).

Instance records (``0x3338``, 20 bytes each, after ``u32 count`` and ``u32
frame flags``) were checked against the complete version's frame 53: ``i32 x``
at 0, ``i32 y`` at 4, then four u16 fields and ``u16 object_index`` at 18.
The same objects land on the same coordinates in both versions (Tornado,
clouds, explosions).

The runtime event stream is the same ``Evts`` format decoded by
``mfa_reader.decode_evts_block``; it is wrapped in an ``ER>>`` header and a
``<<ER`` trailer. ``mfa_reader`` already provides the binary primitives, the
image metadata container and the event/expression decoders, so this module
only adds what the runtime format has different.
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
import zlib
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, BinaryIO, Iterator

from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import mfa_reader  # noqa: E402

PAME_MAGIC = b"PAME"
PAME_HEADER_SIZE = 16

# Top-level chunk ids (subset of inspect_exe.CHUNK_NAMES that the demo uses).
CHUNK_NAMES: dict[int, str] = {
    0x2223: "AppHeader",
    0x2224: "AppName",
    0x2225: "AppAuthor",
    0x2226: "AppMenu",
    0x2229: "FrameItems",
    0x222B: "FrameHandles",
    0x222C: "ExtData",
    0x222E: "AppEditorFilename",
    0x222F: "AppTargetFilename",
    0x2231: "AppIcon",
    0x2232: "GlobalValues",
    0x2234: "ExtensionsList",
    0x2235: "Icon",
    0x2237: "SecurityNumber",
    0x223A: "AboutText",
    0x223B: "Copyright",
    0x223E: "MovementExtensions",
    0x2240: "ExeOnly",
    0x3333: "Frame",
    0x5555: "ImageOffsets25Plus",
    0x5556: "FontOffsets25Plus",
    0x5557: "SoundOffsets25Plus",
    0x6666: "ImageBank",
    0x6667: "FontBank",
    0x6668: "SoundBank",
    0x7F7F: "Last",
}

ITEM_CHUNK_NAMES: dict[int, str] = {
    0x4444: "ObjectHeader",
    0x4445: "ObjectName",
    0x4446: "ObjectProperties",
    0x4447: "ObjectExtra",
    0x7F7F: "ObjectEnd",
}

FRAME_CHUNK_NAMES: dict[int, str] = {
    0x3334: "FrameSize",
    0x3335: "FrameName",
    0x3337: "FramePalette",
    0x3338: "FrameInstances",
    0x333B: "FrameExtraB",
    0x333C: "FrameExtraC",
    0x333D: "FrameEvents",
    0x3341: "FrameLayers",
    0x3342: "FrameFlags",
    0x7F7F: "FrameEnd",
}

IMAGE_HEADER_SIZE = 32
GRAPHIC_MODE_16BIT = 7


class RuntimeFormatError(ValueError):
    """Raised when a PAME/chunk stream does not match the MMF2 runtime layout."""


@dataclass
class RuntimeChunk:
    chunk_id: int
    mode: int
    offset: int
    size: int

    @property
    def name(self) -> str:
        return CHUNK_NAMES.get(self.chunk_id, f"0x{self.chunk_id:04X}")

    def to_dict(self) -> dict[str, Any]:
        return {
            "id": self.chunk_id,
            "nombre": self.name,
            "modo": self.mode,
            "tamano": self.size,
            "offset": self.offset,
        }


@dataclass
class RuntimeObject:
    index: int
    type_id: int
    type_name: str
    name: str = ""
    header_words: list[int] = field(default_factory=list)
    properties_size: int = 0
    ink_effect: int = 0
    ink_param: int = 0
    transparent: bool = True
    animations: list[dict[str, Any]] = field(default_factory=list)
    image_handles: list[int] = field(default_factory=list)
    movements: list[dict[str, Any]] = field(default_factory=list)

    def to_dict(self) -> dict[str, Any]:
        return {
            "indice": self.index,
            "nombre": self.name,
            "tipo_id": self.type_id,
            "tipo": self.type_name,
            "cabecera": list(self.header_words),
            "tamano_propiedades": self.properties_size,
            "tinta": self.ink_effect,
            "tinta_param": self.ink_param,
            "transparente": self.transparent,
            "animaciones": self.animations,
            "imagenes": list(self.image_handles),
            "movimientos": self.movements,
        }


@dataclass
class RuntimeInstance:
    x: int
    y: int
    object_index: int
    parent_type: int = 0
    parent_object: int = 0
    field_6: int = 0
    field_7: int = 0
    order: int = 0
    raw_words: list[int] = field(default_factory=list)

    def to_scene_dict(self) -> dict[str, Any]:
        return {"x": self.x, "y": self.y, "capa": 0, "handle": self.object_index}

    def to_dict(self) -> dict[str, Any]:
        return {
            "x": self.x,
            "y": self.y,
            "objeto": self.object_index,
            "tipo_padre": self.parent_type,
            "objeto_padre": self.parent_object,
            "campo_6": self.field_6,
            "campo_7": self.field_7,
            "orden": self.order,
        }


@dataclass
class RuntimeFrame:
    index: int
    name: str
    width: int
    height: int
    background_color: list[int]
    flags: int
    instances: list[RuntimeInstance]
    events: list[mfa_reader.EventEntry]
    event_bytes: int = 0
    subchunks: list[dict[str, Any]] = field(default_factory=list)

    def object_indices(self) -> set[int]:
        return {inst.object_index for inst in self.instances}


class DemoReader:
    """Reader for the MMF2 runtime data of the 2007 Sonic XG demo."""

    def __init__(self, path: str | Path, pame_offset: int | None = None) -> None:
        self.path = Path(path)
        self._fp: BinaryIO | None = None
        self.pame_offset = 0
        self.header: dict[str, Any] = {}
        self.chunks: list[RuntimeChunk] = []
        self._chunks_by_id: dict[int, list[RuntimeChunk]] = {}
        self.objects: dict[int, RuntimeObject] = {}
        self.frames: list[RuntimeFrame] = []
        self.images: dict[int, mfa_reader.ImageEntry] = {}
        self._image_payloads: dict[int, bytes] = {}
        self.sound_count = 0
        try:
            self._parse(pame_offset)
        except Exception:
            self.close()
            raise

    # -- lifecycle -----------------------------------------------------
    def close(self) -> None:
        if self._fp is not None:
            self._fp.close()
            self._fp = None

    def __enter__(self) -> "DemoReader":
        return self

    def __exit__(self, exc_type: Any, exc: Any, tb: Any) -> None:
        self.close()

    def _stream(self) -> mfa_reader.BinaryStreamReader:
        if self._fp is None:
            self._fp = self.path.open("rb")
        return mfa_reader.BinaryStreamReader(self._fp, unicode_default=False)

    # -- parsing -------------------------------------------------------
    def _parse(self, pame_offset: int | None) -> None:
        r = self._stream()
        candidates = [pame_offset] if pame_offset is not None else self._find_pame_candidates(r)
        chosen = None
        for candidate in candidates:
            if self._validate_pame(r, candidate):
                chosen = candidate
                break
        if chosen is None:
            raise RuntimeFormatError(f"No se encontro una cabecera PAME valida en {self.path}")
        self.pame_offset = chosen
        r.seek(chosen)
        magic = r.read_ascii(4)
        if magic != PAME_MAGIC.decode("ascii"):
            raise RuntimeFormatError(f"Firma inesperada en 0x{chosen:X}: {magic!r}")
        self.header = {
            "magic": magic,
            "runtime_version": r.read_u16(),
            "runtime_subversion": r.read_u16(),
            "product_version": r.read_i32(),
            "product_build": r.read_i32(),
            "pame_offset": chosen,
            "source": self.path.name,
        }
        self._read_chunks(r)

    @staticmethod
    def _find_pame_candidates(r: mfa_reader.BinaryStreamReader) -> list[int]:
        r.seek(0)
        data = r.read_bytes(r.size())
        candidates: list[int] = []
        at = 0
        while True:
            hit = data.find(PAME_MAGIC, at)
            if hit < 0:
                break
            candidates.append(hit)
            at = hit + 1
        return candidates

    def _validate_pame(self, r: mfa_reader.BinaryStreamReader, offset: int) -> bool:
        """Accept only a PAME whose chunk stream walks cleanly through known ids."""
        if offset < 0 or offset + PAME_HEADER_SIZE > r.size():
            return False
        r.seek(offset + PAME_HEADER_SIZE)
        known = 0
        for _ in range(3):
            if r.remaining() < 8:
                return False
            chunk_id = r.read_u16()
            r.read_u16()  # mode
            size = r.read_u32()
            if chunk_id not in CHUNK_NAMES or size > r.remaining():
                return False
            known += 1
            r.skip(size)
        return known == 3

    def _read_chunks(self, r: mfa_reader.BinaryStreamReader) -> None:
        self.chunks = []
        while r.remaining() >= 8:
            chunk_id = r.read_u16()
            mode = r.read_u16()
            size = r.read_u32()
            if size > r.remaining():
                raise RuntimeFormatError(
                    f"Trozo 0x{chunk_id:04X} truncado en 0x{r.tell() - 8:X}: "
                    f"tamano {size}, quedan {r.remaining()}"
                )
            chunk = RuntimeChunk(chunk_id=chunk_id, mode=mode, offset=r.tell(), size=size)
            self.chunks.append(chunk)
            self._chunks_by_id.setdefault(chunk_id, []).append(chunk)
            r.skip(size)
            if chunk_id == 0x7F7F:
                break

        for chunk in self._chunks_by_id.get(0x2229, [])[:1]:
            self._read_items(chunk)
        for chunk in self._chunks_by_id.get(0x6666, [])[:1]:
            self._index_image_bank(chunk)
        sound_bank = self._chunks_by_id.get(0x6668, [])
        if sound_bank:
            self.sound_count = self._count_sound_bank(sound_bank[0])
        for index, chunk in enumerate(self._chunks_by_id.get(0x3333, [])):
            self.frames.append(self._read_frame(chunk, index))

    # -- chunk payloads -------------------------------------------------
    def _read_payload(self, chunk: RuntimeChunk) -> bytes:
        r = self._stream()
        r.seek(chunk.offset)
        raw = r.read_bytes(chunk.size)
        return self._inflate(raw, chunk.mode)

    @staticmethod
    def _inflate(raw: bytes, mode: int) -> bytes:
        if mode == 0:
            return raw
        if mode != 1:
            raise RuntimeFormatError(f"Modo de trozo desconocido: {mode}")
        if len(raw) < 8:
            raise RuntimeFormatError("Trozo comprimido sin prefijo de 8 bytes")
        expected = struct.unpack_from("<I", raw, 0)[0]
        data = zlib.decompress(raw[8:])
        if len(data) != expected:
            raise RuntimeFormatError(
                f"Tamano descomprimido {len(data)} distinto del declarado {expected}"
            )
        return data

    @staticmethod
    def _iter_subchunks(data: bytes) -> Iterator[tuple[int, int, int, int]]:
        """Yield (chunk_id, mode, offset, size) for a framed runtime block."""
        pos = 0
        while pos + 8 <= len(data):
            chunk_id, mode, size = struct.unpack_from("<HHI", data, pos)
            body = pos + 8
            if body + size > len(data):
                raise RuntimeFormatError(
                    f"Sub-trozo 0x{chunk_id:04X} truncado en {pos}: {size} > {len(data) - body}"
                )
            yield chunk_id, mode, body, size
            pos = body + size

    def _read_items(self, chunk: RuntimeChunk) -> None:
        data = self._read_payload(chunk)
        if len(data) < 4:
            raise RuntimeFormatError("FrameItems vacio")
        count = struct.unpack_from("<I", data, 0)[0]
        index = -1
        current = 0
        for chunk_id, mode, offset, size in self._iter_subchunks(data[4:]):
            payload = self._inflate(data[4 + offset : 4 + offset + size], mode)
            if chunk_id == 0x4444 and len(payload) >= 4:
                index += 1
                current = index
                words = list(struct.unpack_from(f"<{len(payload) // 2}H", payload, 0))
                type_id = words[1] if len(words) > 1 else 0
                ink_effect = 0
                ink_param = 0
                transparent = True
                if len(payload) >= 12:
                    ink_raw = struct.unpack_from("<I", payload, 8)[0]
                    ink_effect = ink_raw & 0xFFFF
                    transparent = bool(ink_raw & 0x10000000)
                if len(payload) >= 16:
                    ink_param = struct.unpack_from("<I", payload, 12)[0]
                self.objects[current] = RuntimeObject(
                    index=current,
                    type_id=type_id,
                    type_name=self._object_type_name(type_id),
                    header_words=words,
                    ink_effect=ink_effect,
                    ink_param=ink_param,
                    transparent=transparent,
                )
            elif chunk_id == 0x4445 and current in self.objects:
                self.objects[current].name = payload.decode("cp1252", errors="replace").rstrip("\x00")
            elif chunk_id == 0x4446 and current in self.objects:
                obj = self.objects[current]
                obj.properties_size = len(payload)
                if obj.type_id == 2:
                    anims, handles = self._parse_active_animations(payload)
                    obj.animations = anims
                    obj.image_handles = handles
                    obj.movements = self._parse_active_movements(payload)
                elif obj.type_id == 1:
                    handle = self._parse_backdrop_image(payload)
                    if handle is not None:
                        obj.image_handles = [handle]
        if len(self.objects) != count:
            raise RuntimeFormatError(
                f"FrameItems declara {count} objetos y se leyeron {len(self.objects)}"
            )

    @staticmethod
    def _parse_active_movements(payload: bytes) -> list[dict[str, Any]]:
        """Decode MMF2 ObjectCommon movements (ocMovements at offset 4).

        Each entry starts with a 12-byte common header (control u16, type u16,
        move_at_start u8, padding, dir_at_start u32). For type 5 (Path), a
        10-byte header follows (num_nodes u16, min_speed u16, max_speed u16,
        loop u8, reposition_at_end u8, reverse_at_end u8, pad u8) and then
        18-byte node records (prev u8, step u8, speed u8, dir u8, dx i16,
        dy i16, cos i16, sin i16, length u16, pause i16, pad u16).
        """
        if len(payload) < 8:
            return []
        mov_off = struct.unpack_from("<H", payload, 4)[0]
        if mov_off == 0 or mov_off + 4 > len(payload):
            return []
        count = struct.unpack_from("<I", payload, mov_off)[0]
        movements: list[dict[str, Any]] = []
        pos = mov_off + 4
        for idx in range(count):
            if pos + 16 > len(payload):
                break
            _name_off, mov_id, new_mov_off, mov_len = struct.unpack_from("<IIII", payload, pos)
            pos += 16
            mabs = mov_off + new_mov_off
            if mabs + 12 > len(payload) or mabs + mov_len > len(payload):
                continue
            mdata = payload[mabs : mabs + mov_len]
            control, mtype, move_at_start, _p1, _p2, dir_at_start = struct.unpack_from(
                "<HHBBHI", mdata, 0
            )
            entry: dict[str, Any] = {
                "index": idx,
                "id": int(mov_id),
                "type": int(mtype),
                "control": int(control),
                "move_at_start": bool(move_at_start),
                "dir_at_start": int(dir_at_start),
            }
            if mtype == 5 and len(mdata) >= 22:
                num_nodes, min_spd, max_spd, loop, repos, rev, _pad = struct.unpack_from(
                    "<HHHBBBB", mdata, 12
                )
                nodes: list[dict[str, Any]] = []
                npos = 22
                for _ni in range(num_nodes):
                    if npos + 16 > len(mdata):
                        break
                    prev_n, step, speed, ndir, dx, dy, cos_i, sin_i, length, pause = (
                        struct.unpack_from("<BBBBhhhhHh", mdata, npos)
                    )
                    nodes.append(
                        {
                            "prev": int(prev_n),
                            "next": int(step),
                            "speed": int(speed),
                            "dir": int(ndir),
                            "dx": int(dx),
                            "dy": int(dy),
                            "cos": round(cos_i / 16384.0, 6),
                            "sin": round(sin_i / 16384.0, 6),
                            "length": int(length),
                            "pause": int(pause),
                        }
                    )
                    npos += step if step >= 16 else 18
                entry.update(
                    {
                        "type_name": "path",
                        "min_speed": int(min_spd),
                        "max_speed": int(max_spd),
                        "loop": bool(loop),
                        "reposition_at_end": bool(repos),
                        "reverse_at_end": bool(rev),
                        "nodes": nodes,
                    }
                )
            elif mtype == 4 and len(mdata) >= 18:
                decel, speed, rand_val = struct.unpack_from("<HHH", mdata, 12)
                entry.update(
                    {
                        "type_name": "ball",
                        "decel": int(decel),
                        "speed": int(speed),
                        "randomizer": int(rand_val),
                    }
                )
            elif mtype == 0:
                entry["type_name"] = "static"
            movements.append(entry)
        return movements

    @staticmethod
    def _parse_backdrop_image(payload: bytes) -> int | None:
        if len(payload) < 18:
            return None
        return int(struct.unpack_from("<H", payload, 16)[0])

    @staticmethod
    def _parse_active_animations(payload: bytes) -> tuple[list[dict[str, Any]], list[int]]:
        """Decode MMF2 ObjectCommon animations (ocAnimations at offset 6)."""
        if len(payload) < 8:
            return [], []
        anim_off = struct.unpack_from("<H", payload, 6)[0]
        if anim_off == 0 or anim_off + 4 > len(payload):
            return [], []
        _anim_sz, anim_cnt = struct.unpack_from("<HH", payload, anim_off)
        if anim_cnt == 0 or anim_off + 4 + anim_cnt * 2 > len(payload):
            return [], []
        anim_ptrs = struct.unpack_from(f"<{anim_cnt}H", payload, anim_off + 4)
        animations: list[dict[str, Any]] = []
        image_handles: list[int] = []
        seen: set[int] = set()
        for anim_index, anim_ptr in enumerate(anim_ptrs):
            if anim_ptr == 0:
                continue
            anim_abs = anim_off + anim_ptr
            if anim_abs + 64 > len(payload):
                continue
            dir_ptrs = struct.unpack_from("<32H", payload, anim_abs)
            directions: list[dict[str, Any]] = []
            for dir_index, dir_ptr in enumerate(dir_ptrs):
                if dir_ptr == 0:
                    continue
                dir_abs = anim_abs + dir_ptr
                if dir_abs + 8 > len(payload):
                    continue
                min_spd, max_spd, repeat, back_to, num_frames = struct.unpack_from(
                    "<BBhhh", payload, dir_abs
                )
                if num_frames < 0 or dir_abs + 8 + num_frames * 2 > len(payload):
                    continue
                frames = [
                    int(h)
                    for h in struct.unpack_from(f"<{num_frames}H", payload, dir_abs + 8)
                ]
                for h in frames:
                    if h not in seen:
                        seen.add(h)
                        image_handles.append(h)
                directions.append(
                    {
                        "direction": dir_index,
                        "min_speed": int(min_spd),
                        "max_speed": int(max_spd),
                        "repeat": int(repeat),
                        "repeat_frame": int(back_to),
                        "frames": frames,
                    }
                )
            if directions:
                animations.append(
                    {
                        "index": anim_index,
                        "name": f"Animation {anim_index}",
                        "directions": directions,
                    }
                )
        return animations, image_handles

    @staticmethod
    def _object_type_name(type_id: int) -> str:
        if type_id in mfa_reader.OBJECT_TYPE_NAMES:
            return mfa_reader.OBJECT_TYPE_NAMES[type_id]
        return f"Extension:{type_id}"

    def _index_image_bank(self, chunk: RuntimeChunk) -> None:
        data = self._read_payload(chunk)
        if len(data) < 4:
            raise RuntimeFormatError("Banco de imagenes vacio")
        count = struct.unpack_from("<I", data, 0)[0]
        pos = 4
        entries: dict[int, mfa_reader.ImageEntry] = {}
        for _ in range(count):
            if pos + 12 > len(data):
                raise RuntimeFormatError("Banco de imagenes truncado en la cabecera")
            handle, checksum, data_size = struct.unpack_from("<III", data, pos)
            payload = data[pos + 12 : pos + 12 + data_size]
            pos += 12 + data_size
            if len(payload) != data_size:
                raise RuntimeFormatError(f"Imagen {handle} truncada")
            image = zlib.decompress(payload)
            if len(image) < IMAGE_HEADER_SIZE:
                raise RuntimeFormatError(f"Imagen {handle} sin cabecera completa")
            width, height = struct.unpack_from("<hh", image, 12)
            graphic_mode = image[16]
            flags = image[17]
            hx, hy, ax, ay = struct.unpack_from("<hhhh", image, 20)
            transparent = list(image[28:32])
            entries[handle] = mfa_reader.ImageEntry(
                handle=handle,
                checksum=checksum,
                references=0,
                width=width,
                height=height,
                graphic_mode=graphic_mode,
                flags=flags,
                hotspot_x=hx,
                hotspot_y=hy,
                action_x=ax,
                action_y=ay,
                transparent_color=transparent,
                payload_offset=0,
                payload_size=data_size,
            )
            # The zlib payload is kept compressed (2.8 MB for the whole demo
            # bank); decompressing all images at once would be ~54 MB.
            self._image_payloads[handle] = payload
        if pos != len(data):
            raise RuntimeFormatError(
                f"Banco de imagenes: desajuste de {len(data) - pos} bytes tras {count} imagenes"
            )
        self.images = entries

    def _count_sound_bank(self, chunk: RuntimeChunk) -> int:
        data = self._read_payload(chunk)
        if len(data) < 4:
            return 0
        return struct.unpack_from("<I", data, 0)[0]

    def _read_frame(self, chunk: RuntimeChunk, index: int) -> RuntimeFrame:
        data = self._read_payload(chunk)
        name = ""
        width = height = 0
        background: list[int] = [0, 0, 0]
        flags = 0
        instances: list[RuntimeInstance] = []
        events: list[mfa_reader.EventEntry] = []
        event_bytes = 0
        subchunks: list[dict[str, Any]] = []
        for chunk_id, mode, offset, size in self._iter_subchunks(data):
            payload = self._inflate(data[offset : offset + size], mode)
            subchunks.append(
                {
                    "id": chunk_id,
                    "nombre": FRAME_CHUNK_NAMES.get(chunk_id, f"0x{chunk_id:04X}"),
                    "modo": mode,
                    "tamano": size,
                }
            )
            if chunk_id == 0x3335:
                name = payload.decode("cp1252", errors="replace").rstrip("\x00")
            elif chunk_id == 0x3334 and len(payload) >= 12:
                width, height, colorref = struct.unpack_from("<III", payload, 0)
                background = [colorref & 0xFF, (colorref >> 8) & 0xFF, (colorref >> 16) & 0xFF]
                flags = struct.unpack_from("<I", payload, 12)[0] if len(payload) >= 16 else 0
            elif chunk_id == 0x3338:
                instances = self._read_instances(payload)
            elif chunk_id == 0x333D:
                event_bytes = len(payload)
                events = self._read_events(payload)
            elif chunk_id == 0x7F7F:
                break
        return RuntimeFrame(
            index=index,
            name=name,
            width=width,
            height=height,
            background_color=background,
            flags=flags,
            instances=instances,
            events=events,
            event_bytes=event_bytes,
            subchunks=subchunks,
        )

    @staticmethod
    def _read_instances(data: bytes) -> list[RuntimeInstance]:
        if len(data) < 8:
            return []
        count = struct.unpack_from("<I", data, 0)[0]
        if 8 + count * 20 > len(data):
            raise RuntimeFormatError(
                f"Instancias truncadas: {count} registros no caben en {len(data)} bytes"
            )
        out: list[RuntimeInstance] = []
        for i in range(count):
            at = 8 + i * 20
            words = struct.unpack_from("<10H", data, at)
            x, y = struct.unpack_from("<ii", data, at)
            out.append(
                RuntimeInstance(
                    x=x,
                    y=y,
                    object_index=words[9],
                    parent_type=words[4],
                    parent_object=words[5],
                    field_6=words[6],
                    field_7=words[7],
                    order=words[8],
                    raw_words=list(words),
                )
            )
        return out

    def _read_events(self, data: bytes) -> list[mfa_reader.EventEntry]:
        events_raw = self._event_stream(data)
        if not events_raw:
            return []
        evob: dict[int, mfa_reader.EventObject] = {}
        for index, obj in self.objects.items():
            evob[index] = mfa_reader.EventObject(
                handle=index,
                event_type=1,
                object_type=obj.type_id if obj.type_id <= 9 else 2,
                name=obj.name,
                type_name=obj.type_name,
                item_handle=index,
            )
        events = mfa_reader.decode_evts_block(events_raw, evob, [], {})
        _fix_sample_names(events)
        return events

    @staticmethod
    def _event_stream(data: bytes) -> bytes:
        """Return the Evts payload inside the ER>> wrapper (without the <<ER trailer)."""
        marker = data.find(b"ERev")
        if marker < 0 or marker + 8 > len(data):
            return b""
        size = struct.unpack_from("<I", data, marker + 4)[0]
        start = marker + 8
        end = min(len(data), start + size)
        return data[start:end]

    # -- queries -------------------------------------------------------
    def get_frame(self, index: int) -> RuntimeFrame:
        if index < 0 or index >= len(self.frames):
            raise IndexError(f"Frame {index} fuera de rango (0..{len(self.frames) - 1})")
        return self.frames[index]

    def find_frame(self, name: str, occurrence: int = 0) -> RuntimeFrame:
        seen = 0
        for frame in self.frames:
            if frame.name == name:
                if seen == occurrence:
                    return frame
                seen += 1
        raise KeyError(f"No hay frame {name!r} (ocurrencia {occurrence})")

    def find_frame_with_objects(self, names: list[str]) -> RuntimeFrame:
        wanted = set(names)
        for frame in self.frames:
            present = {self.objects[i].name for i in frame.object_indices() if i in self.objects}
            if wanted <= present:
                return frame
        raise KeyError(f"Ningun frame contiene los objetos {sorted(wanted)}")

    def get_image_info(self, handle: int) -> mfa_reader.ImageEntry:
        if handle not in self.images:
            raise KeyError(f"Imagen {handle} fuera del banco")
        return self.images[handle]

    # -- images --------------------------------------------------------
    def decode_image(self, handle: int) -> Image.Image:
        """Decode one 16-bit runtime image to RGBA."""
        entry = self.get_image_info(handle)
        data = zlib.decompress(self._image_payloads[handle])
        pixels = data[IMAGE_HEADER_SIZE:]
        if entry.graphic_mode != GRAPHIC_MODE_16BIT:
            raise NotImplementedError(
                f"Modo grafico {entry.graphic_mode} no soportado (imagen {handle})"
            )
        return decode_rgb565_image(entry, pixels)


def _fix_sample_names(events: list[mfa_reader.EventEntry]) -> None:
    """Re-decode sample names as cp1252: the runtime stores them as ANSI, not UTF-16."""
    def walk_clauses(clauses: list[mfa_reader.EventClause]) -> None:
        for clause in clauses:
            for param in clause.params:
                if param.kind == "sample" and isinstance(param.value, dict):
                    name = str(param.value.get("name", ""))
                    if not name:
                        continue
                    raw = name.encode("utf-16le", errors="replace")
                    ansi = raw.split(b"\x00", 1)[0]
                    text = ansi.decode("cp1252", errors="replace")
                    if text.isprintable():
                        param.value["name"] = text

    for event in events:
        walk_clauses(event.conditions)
        walk_clauses(event.actions)


def _expand_5bit(value: int) -> int:
    return (value << 3) | (value >> 2)


def _expand_6bit(value: int) -> int:
    return (value << 2) | (value >> 4)


def decode_rgb565_image(entry: mfa_reader.ImageEntry, pixels: bytes) -> Image.Image:
    """Convert a 16-bit RGB565 pixel block to a PIL RGBA image.

    ``mfa_reader.decode_image_payload`` only handles 24/32-bit MFA images; the
    MMF2 runtime stores 16-bit ones, so the conversion lives here.
    """
    width, height = entry.width, entry.height
    expected = width * height * 2
    if len(pixels) < expected:
        raise ValueError(
            f"Imagen {entry.handle}: {len(pixels)} bytes de pixeles, esperados {expected}"
        )
    img = Image.new("RGBA", (width, height))
    out = bytearray(width * height * 4)
    tr, tg, tb = entry.transparent_color[:3]
    key = bool(entry.transparent_color[3] or tr or tg or tb)
    for i in range(width * height):
        value = pixels[2 * i] | (pixels[2 * i + 1] << 8)
        r = _expand_5bit((value >> 11) & 0x1F)
        g = _expand_6bit((value >> 5) & 0x3F)
        b = _expand_5bit(value & 0x1F)
        alpha = 255
        if key and (r, g, b) == (tr, tg, tb):
            alpha = 0
        out[4 * i : 4 * i + 4] = bytes((r, g, b, alpha))
    return Image.frombytes("RGBA", (width, height), bytes(out))


def _parse_frame_selector(text: str) -> int | str:
    try:
        return int(text)
    except ValueError:
        return text


def _cmd_resumen(args: argparse.Namespace) -> int:
    with DemoReader(args.exe) as demo:
        h = demo.header
        print(f"File: {demo.path.name}")
        print(f"PAME offset: 0x{h['pame_offset']:X} ({h['pame_offset']})")
        print(f"Runtime: {h['runtime_version']}.{h['runtime_subversion']} build {h['product_build']}")
        print(f"Frames: {len(demo.frames)} | objetos: {len(demo.objects)} | imagenes: {len(demo.images)} | sonidos: {demo.sound_count}")
        for chunk in demo.chunks:
            if chunk.chunk_id != 0x3333:
                print(f"  Chunk 0x{chunk.chunk_id:04X} ({chunk.name}) modo={chunk.mode} tamano={chunk.size:,}")
    return 0


def _cmd_frames(args: argparse.Namespace) -> int:
    with DemoReader(args.exe) as demo:
        for frame in demo.frames:
            print(f"[{frame.index:02d}] {frame.name!r} {frame.width}x{frame.height} instancias={len(frame.instances)} eventos={len(frame.events)}")
    return 0


def _cmd_frame(args: argparse.Namespace) -> int:
    with DemoReader(args.exe) as demo:
        frame = demo.get_frame(args.frame)
        doc = {
            "nombre": frame.name,
            "tamano": {"ancho": frame.width, "alto": frame.height},
            "color_fondo": frame.background_color,
            "flags": frame.flags,
            "subchunks": frame.subchunks,
            "instancias": [inst.to_dict() for inst in frame.instances],
            "eventos": [
                {
                    "indice": event.index,
                    "condiciones": len(event.conditions),
                    "acciones": len(event.actions),
                }
                for event in frame.events
            ],
        }
        text = json.dumps(doc, ensure_ascii=False, indent=2)
        if args.out:
            Path(args.out).write_text(text + "\n", encoding="utf-8")
        else:
            print(text)
    return 0


def _cmd_eventos(args: argparse.Namespace) -> int:
    with DemoReader(args.exe) as demo:
        frame = demo.get_frame(args.frame)
        for event in frame.events:
            print(f"EventEntry(index={event.index}, conditions={len(event.conditions)}, actions={len(event.actions)})")
            for clause in event.conditions:
                print(f"  SI {clause.object_name} ot={clause.object_type} code={clause.code} oi={clause.object_info}")
            for clause in event.actions:
                print(f"  HAZ {clause.object_name} ot={clause.object_type} code={clause.code} oi={clause.object_info}")
    return 0


def _cmd_imagen(args: argparse.Namespace) -> int:
    with DemoReader(args.exe) as demo:
        entry = demo.get_image_info(args.handle)
        image = demo.decode_image(args.handle)
        out = Path(args.out)
        out.parent.mkdir(parents=True, exist_ok=True)
        image.save(out, format="PNG")
        print(
            f"Exported handle={args.handle} ({entry.width}x{entry.height}) "
            f"to {out}"
        )
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("resumen", help="cabecera PAME y trozos de nivel superior")
    p.add_argument("exe", type=Path)
    p.set_defaults(func=_cmd_resumen)

    p = sub.add_parser("frames", help="lista de frames")
    p.add_argument("exe", type=Path)
    p.set_defaults(func=_cmd_frames)

    p = sub.add_parser("frame", help="un frame en JSON")
    p.add_argument("exe", type=Path)
    p.add_argument("frame", type=int)
    p.add_argument("--out", type=Path)
    p.set_defaults(func=_cmd_frame)

    p = sub.add_parser("eventos", help="eventos de un frame")
    p.add_argument("exe", type=Path)
    p.add_argument("frame", type=int)
    p.set_defaults(func=_cmd_eventos)

    p = sub.add_parser("imagen", help="exporta una imagen del banco a PNG")
    p.add_argument("exe", type=Path)
    p.add_argument("handle", type=int)
    p.add_argument("out", type=Path)
    p.set_defaults(func=_cmd_imagen)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    return int(args.func(args))


if __name__ == "__main__":
    raise SystemExit(main())
