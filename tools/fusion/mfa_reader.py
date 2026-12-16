"""Read-only parser for Clickteam Fusion 2.5 (.mfa / MFU2) project files.

Exposes importable classes/functions and CLI subcommands to inspect MFA headers,
frames, layers, frame objects (items), instances, and image bank entries, and to
decode individual image handles to RGBA PNG without loading the full image bank
into memory.

Usage:
    python -I tools/fusion/mfa_reader.py resumen "<path-to-mfa>"
    python -I tools/fusion/mfa_reader.py frames "<path-to-mfa>"
    python -I tools/fusion/mfa_reader.py frame "<path-to-mfa>" <frame_index> [--out layout.json]
    python -I tools/fusion/mfa_reader.py imagen "<path-to-mfa>" <handle> <output.png>
    python -I tools/fusion/mfa_reader.py eventos "<path-to-mfa>" <frame_index> [--objeto <nombre>]
"""

from __future__ import annotations

import argparse
import io
import json
import struct
import sys
import warnings
import zlib
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, BinaryIO

from PIL import Image

OBJECT_TYPE_NAMES: dict[int, str] = {
    0: "Quick Backdrop",
    1: "Backdrop",
    2: "Active",
    3: "String",
    4: "Question & Answer",
    5: "Score",
    6: "Lives",
    7: "Counter",
    8: "Formatted Text",
    9: "Sub-Application",
}

OBSTACLE_TYPE_NAMES: dict[int, str] = {
    0: "none",
    1: "solid",
    2: "platform",
    3: "ladder",
    4: "transparent",
}

COLLISION_TYPE_NAMES: dict[int, str] = {
    0: "fine",
    1: "box",
}

KNOWN_MFA_APP_CHUNKS: dict[int, str] = {
    0x3C: "MFAExtraFlags",
    0x9A: "MFAAppIcon",
    0xF5: "MFAModulePath",
}

KNOWN_MFA_FRAME_CHUNKS: dict[int, str] = {
    0x21: "FrameRect",
    0x22: "FrameDemoPath",
    0x23: "FrameSeed",
    0x25: "FrameLayerEffects",
    0x27: "FrameMoveTimer",
    0x28: "FrameEffects",
    0x31: "FrameInclude",
}

KNOWN_MFA_OBJECT_CHUNKS: dict[int, str] = {
    0x16: "MFACounterFlags",
    0x17: "MFACounterAltFlags",
    0x2D: "MFAObjectEffects",
    0x39: "MFAAltFlags",
    0x3A: "MFAAltValueIndex",
    0x3B: "MFAAltStringIndex",
    0x3C: "MFAAltFlagIndex",
}

# Image flag bits (matching NebulaFD Image.cs BitDict)
IMG_FLAG_RLE = 1 << 0
IMG_FLAG_RLEW = 1 << 1
IMG_FLAG_RLET = 1 << 2
IMG_FLAG_LZX = 1 << 3
IMG_FLAG_ALPHA = 1 << 4
IMG_FLAG_ACE = 1 << 5
IMG_FLAG_MAC = 1 << 6
IMG_FLAG_RGBA = 1 << 7

SYSTEM_OBJECT_NAMES: dict[int, str] = {
    -1: "Special",
    -2: "Sound",
    -3: "Storyboard",
    -4: "Timer",
    -5: "Create",
    -6: "Keyboard/Mouse",
    -7: "Player",
}

COMPARISON_NAMES: dict[int, str] = {
    0: "==",
    1: "!=",
    2: "<=",
    3: "<",
    4: ">=",
    5: ">",
}

EXPR_OPERATOR_NAMES: dict[int, str] = {
    2: "+",
    4: "-",
    6: "*",
    8: "/",
    10: "mod",
    14: "pow",
    16: "and",
    18: "or",
    20: "xor",
}

SPECIAL_EXPR_NAMES: dict[int, str] = {
    1: "Random",
    4: "Str$",
    8: "Hex$",
    10: "Sin",
    11: "Cos",
    28: "Val",
    29: "Int",
    30: "Abs",
    31: "Ceil",
    34: "Floor",
    40: "Min",
    41: "Max",
    42: "GetRGB",
    46: "LoopIndex",
    65: "FloatToString$",
}

OBJECT_EXPR_NAMES: dict[int, str] = {
    1: "Y",
    2: "Speed",
    3: "Dir",
    6: "ActionX",
    7: "ActionY",
    8: "XLeft",
    9: "XRight",
    10: "YTop",
    11: "X",
    14: "AnimFrame",
    15: "AnimNum",
    16: "AltVal",
    17: "YBottom",
    19: "AltStr",
    23: "Fixed",
}

EXPR_PARAM_CODES: frozenset[int] = frozenset({15, 22, 23, 27, 45, 46})

KNOWN_PARAM_CODES: frozenset[int] = frozenset(
    {
        1, 2, 3, 5, 6, 9, 10, 13, 14, 15, 16, 17, 18, 19,
        22, 23, 25, 26, 27, 29, 32, 35, 38, 39, 45, 46,
        49, 50, 58, 61,
    }
)


class BinaryStreamReader:
    """Little-endian binary reader over a seekable BinaryIO stream."""

    def __init__(self, stream: BinaryIO, unicode_default: bool = True) -> None:
        self._stream = stream
        self.unicode_default = unicode_default
        cur = stream.tell()
        stream.seek(0, io.SEEK_END)
        self._size = stream.tell()
        stream.seek(cur, io.SEEK_SET)

    def tell(self) -> int:
        return self._stream.tell()

    def size(self) -> int:
        return self._size

    def remaining(self) -> int:
        return self._size - self._stream.tell()

    def seek(self, offset: int) -> None:
        self._stream.seek(offset, io.SEEK_SET)

    def skip(self, count: int) -> None:
        self._stream.seek(count, io.SEEK_CUR)

    def read_bytes(self, count: int) -> bytes:
        if count < 0:
            raise ValueError(f"Negative read length {count} at offset 0x{self.tell():X}")
        if count == 0:
            return b""
        data = self._stream.read(count)
        if len(data) != count:
            raise EOFError(
                f"Expected {count} bytes at offset 0x{self.tell() - len(data):X}, got {len(data)}"
            )
        return data

    def read_u8(self) -> int:
        return struct.unpack("<B", self.read_bytes(1))[0]

    def read_i16(self) -> int:
        return struct.unpack("<h", self.read_bytes(2))[0]

    def read_u16(self) -> int:
        return struct.unpack("<H", self.read_bytes(2))[0]

    def read_i32(self) -> int:
        return struct.unpack("<i", self.read_bytes(4))[0]

    def read_u32(self) -> int:
        return struct.unpack("<I", self.read_bytes(4))[0]

    def read_f32(self) -> float:
        return struct.unpack("<f", self.read_bytes(4))[0]

    def peek_i32(self) -> int:
        pos = self.tell()
        val = self.read_i32()
        self.seek(pos)
        return val

    def read_ascii(self, length: int) -> str:
        return self.read_bytes(length).decode("ascii", errors="replace")

    def read_color(self) -> list[int]:
        r, g, b, a = struct.unpack("<BBBB", self.read_bytes(4))
        return [r, g, b, a]

    def read_auto_string(self) -> str:
        """Read Clickteam MFA auto-length string (u16 len + i16 flag/u32 with bit 31)."""
        raw = self.read_u32()
        is_unicode = bool(raw & 0x80000000)
        length = raw & 0x7FFFFFFF
        if length == 0:
            return ""
        if is_unicode or self.unicode_default:
            # In MFU2, NebulaFD always sets bit 31 (0x80000000) for UTF-16LE.
            if is_unicode:
                return self.read_bytes(length * 2).decode("utf-16le", errors="replace")
            return self.read_bytes(length).decode("cp1252", errors="replace")
        return self.read_bytes(length).decode("cp1252", errors="replace")


@dataclass
class ImageEntry:
    handle: int
    checksum: int
    references: int
    width: int
    height: int
    graphic_mode: int
    flags: int
    hotspot_x: int
    hotspot_y: int
    action_x: int
    action_y: int
    transparent_color: list[int]
    payload_offset: int
    payload_size: int

    def to_metadata_dict(self) -> dict[str, Any]:
        return {
            "handle": self.handle,
            "width": self.width,
            "height": self.height,
            "hotspot": [self.hotspot_x, self.hotspot_y],
            "action_point": [self.action_x, self.action_y],
            "graphic_mode": self.graphic_mode,
            "flags": self.flags,
            "transparent_color": self.transparent_color,
        }


@dataclass
class ExtensionEntry:
    handle: int
    filename: str
    name: str
    magic: int
    subtype: str

    def to_dict(self) -> dict[str, Any]:
        return {
            "handle": self.handle,
            "filename": self.filename,
            "name": self.name,
            "magic": self.magic,
            "subtype": self.subtype,
        }


@dataclass
class LayerInfo:
    index: int
    name: str
    flags: int
    scroll_x: float
    scroll_y: float

    def to_dict(self) -> dict[str, Any]:
        return {
            "index": self.index,
            "name": self.name,
            "flags": self.flags,
            "scroll_x": self.scroll_x,
            "scroll_y": self.scroll_y,
        }


@dataclass
class ObjectItem:
    handle: int
    name: str
    type_id: int
    type_name: str
    obstacle_type: str | None = None
    collision_type: str | None = None
    images: list[int] = field(default_factory=list)
    animations: dict[int, dict[str, Any]] | None = None
    qualifiers: list[int] = field(default_factory=list)
    object_flags: int = 0
    new_object_flags: int = 0
    ink_effect: int = 0
    ink_effect_param: int = 0
    transparent: bool = False
    fade_in: dict[str, Any] | None = None
    fade_out: dict[str, Any] | None = None
    extra: dict[str, Any] = field(default_factory=dict)

    def to_layout_dict(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "type": self.type_name,
            "obstacle_type": self.obstacle_type,
            "collision_type": self.collision_type,
            "images": list(self.images),
        }


@dataclass
class InstanceInfo:
    x: int
    y: int
    handle: int
    layer: int
    instance_handle: int = 0
    flags: int = 0
    instance_value: int = 0
    parent_type: int = 0
    parent_handle: int = 0

    def to_layout_dict(self) -> dict[str, Any]:
        return {
            "x": self.x,
            "y": self.y,
            "handle": self.handle,
            "layer": self.layer,
        }


@dataclass
class FrameData:
    index: int
    handle: int
    name: str
    width: int
    height: int
    background_color: list[int]
    flags: int
    layers: list[LayerInfo]
    objects: dict[int, ObjectItem]
    instances: list[InstanceInfo]
    events_info: dict[str, Any] = field(default_factory=dict)
    unknown_chunks: list[dict[str, Any]] = field(default_factory=list)


@dataclass
class EventObject:
    handle: int
    event_type: int
    object_type: int
    name: str
    type_name: str
    flags: int = 0
    item_handle: int | None = None
    instance_handle: int | None = None
    system_qualifier: int | None = None

    @property
    def display_name(self) -> str:
        if self.name:
            return self.name
        if self.event_type == 3 and self.system_qualifier is not None:
            return f"Qualifier:{self.system_qualifier}({self.type_name})"
        return f"Obj#{self.handle}({self.type_name})"


@dataclass
class EventParameter:
    code: int
    kind: str
    value: Any


@dataclass
class EventClause:
    is_condition: bool
    object_type: int
    code: int
    object_info: int
    object_info_list: int
    object_name: str
    flags: int = 0
    other_flags: int = 0
    def_type: int = 0
    identifier: int | None = None
    params: list[EventParameter] = field(default_factory=list)


@dataclass
class EventEntry:
    index: int
    flags: int
    group_id: int | None
    group_name: str | None
    conditions: list[EventClause] = field(default_factory=list)
    actions: list[EventClause] = field(default_factory=list)


@dataclass
class FrameEventsData:
    frame_index: int
    frame_name: str
    version: int
    frame_type: int
    evob: dict[int, EventObject]
    events: list[EventEntry]
    warnings: list[dict[str, Any]] = field(default_factory=list)


def _alt_value_label(index: int) -> str:
    if index < 0:
        return str(index)
    chars: list[str] = []
    n = index
    while True:
        chars.append(chr(ord("A") + (n % 26)))
        n = n // 26 - 1
        if n < 0:
            break
    return "".join(reversed(chars))


def _decode_utf16le_z(raw: bytes) -> str:
    even_len = len(raw) - (len(raw) % 2)
    text = raw[:even_len].decode("utf-16le", errors="replace")
    nul = text.find("\x00")
    return text[:nul] if nul >= 0 else text


def _resolve_event_object_name(
    object_type: int,
    object_info: int,
    evob_map: dict[int, EventObject] | None,
    frame_objects: dict[int, ObjectItem] | None = None,
) -> str:
    if object_type < 0:
        return SYSTEM_OBJECT_NAMES.get(object_type, f"System({object_type})")
    if evob_map is not None and object_info in evob_map:
        return evob_map[object_info].display_name
    if frame_objects is not None and object_info in frame_objects:
        return frame_objects[object_info].name
    return f"Object({object_type}:{object_info})"


def _eval_constant_tokens(tokens: list[dict[str, Any]]) -> int | float | str | None:
    """Evaluate a pure-constant expression token stream, returning int/float/str or None."""
    if not tokens:
        return None
    if len(tokens) == 1:
        t0 = tokens[0]
        if t0["kind"] in ("int", "double", "string"):
            return t0["value"]
        return None

    # Only attempt arithmetic evaluation if every token is numeric literal, op, or parens.
    allowed_ops = {"+", "-", "*", "/"}
    for tok in tokens:
        k = tok["kind"]
        if k in ("int", "double", "lparen", "rparen"):
            continue
        if k == "op" and tok["op"] in allowed_ops:
            continue
        return None

    pos = 0
    n = len(tokens)

    def parse_expr() -> int | float:
        nonlocal pos
        val = parse_term()
        while pos < n and tokens[pos]["kind"] == "op" and tokens[pos]["op"] in ("+", "-"):
            op = tokens[pos]["op"]
            pos += 1
            rhs = parse_term()
            val = val + rhs if op == "+" else val - rhs
        return val

    def parse_term() -> int | float:
        nonlocal pos
        val = parse_unary()
        while pos < n and tokens[pos]["kind"] == "op" and tokens[pos]["op"] in ("*", "/"):
            op = tokens[pos]["op"]
            pos += 1
            rhs = parse_unary()
            if op == "*":
                val = val * rhs
            else:
                if rhs == 0:
                    raise ZeroDivisionError("division by zero in expression")
                if isinstance(val, int) and isinstance(rhs, int) and val % rhs == 0:
                    val = val // rhs
                else:
                    val = val / rhs
        return val

    def parse_unary() -> int | float:
        nonlocal pos
        if pos < n and tokens[pos]["kind"] == "op" and tokens[pos]["op"] in ("+", "-"):
            op = tokens[pos]["op"]
            pos += 1
            val = parse_unary()
            return -val if op == "-" else val
        return parse_primary()

    def parse_primary() -> int | float:
        nonlocal pos
        if pos >= n:
            raise ValueError("unexpected end of expression")
        tok = tokens[pos]
        if tok["kind"] in ("int", "double"):
            pos += 1
            return tok["value"]
        if tok["kind"] == "lparen":
            pos += 1
            val = parse_expr()
            if pos >= n or tokens[pos]["kind"] != "rparen":
                raise ValueError("unclosed paren")
            pos += 1
            return val
        raise ValueError(f"unexpected token {tok}")

    try:
        res = parse_expr()
        if pos != n:
            return None
        return res
    except (ValueError, ZeroDivisionError):
        return None


def _format_expr_tokens(tokens: list[dict[str, Any]]) -> str:
    parts: list[str] = []
    for tok in tokens:
        k = tok["kind"]
        if k == "int":
            parts.append(str(tok["value"]))
        elif k == "double":
            parts.append(repr(tok["value"]))
        elif k == "string":
            parts.append(repr(tok["value"]))
        elif k == "op":
            parts.append(f" {tok['op']} ")
        elif k == "lparen":
            parts.append("(")
        elif k == "rparen":
            parts.append(")")
        elif k == "comma":
            parts.append(", ")
        elif k == "global_value":
            label = tok.get("name") or _alt_value_label(tok["index"])
            parts.append(f"GlobalVal({tok['index']}:{label})")
        elif k == "global_string":
            label = tok.get("name") or _alt_value_label(tok["index"])
            parts.append(f"GlobalStr({tok['index']}:{label})")
        elif k == "alterable_value":
            parts.append(f"AltVal({tok['object_name']!r}, {tok['index']}:{tok['label']})")
        elif k == "alterable_string":
            parts.append(f"AltStr({tok['object_name']!r}, {tok['index']}:{tok['label']})")
        elif k == "obj_expr":
            parts.append(f"{tok['expr_name']}({tok['object_name']!r})")
        elif k == "special_func":
            parts.append(f"{tok['name']}(")
        elif k == "sys_expr":
            parts.append(f"{tok['object_name']}.expr_{tok['code']}")
        else:
            parts.append(f"Tok({tok.get('object_type')},{tok.get('code')})")
    return "".join(parts)


def decode_expression_payload(
    payload: bytes,
    evob_map: dict[int, EventObject] | None = None,
    global_values: list[dict[str, Any]] | None = None,
    frame_objects: dict[int, ObjectItem] | None = None,
    warn_list: list[dict[str, Any]] | None = None,
    base_offset: int = 0,
) -> dict[str, Any]:
    """Decode an MFA expression parameter payload (i16 comparison + token stream)."""
    if len(payload) < 2:
        return {"comparison": 0, "comparison_op": "==", "tokens": [], "constant_value": None, "text": ""}
    comparison = struct.unpack_from("<h", payload, 0)[0]
    pos = 2
    end = len(payload)
    tokens: list[dict[str, Any]] = []

    while pos + 4 <= end:
        eot, ecode = struct.unpack_from("<hh", payload, pos)
        if eot == 0 and ecode == 0:
            break
        if pos + 6 > end:
            msg = f"Truncated expression token at offset=0x{base_offset + pos:X}"
            warnings.warn(msg, stacklevel=2)
            if warn_list is not None:
                warn_list.append({"scope": "Expression", "offset": base_offset + pos, "reason": "truncated"})
            break
        esz = struct.unpack_from("<H", payload, pos + 4)[0]
        if esz < 6 or pos + esz > end:
            msg = f"Invalid expression token size={esz} (ot={eot}, code={ecode}) at offset=0x{base_offset + pos:X}"
            warnings.warn(msg, stacklevel=2)
            if warn_list is not None:
                warn_list.append({"scope": "Expression", "offset": base_offset + pos, "size": esz, "ot": eot, "code": ecode})
            break
        tdata = payload[pos + 6 : pos + esz]

        if eot == 0:
            op = EXPR_OPERATOR_NAMES.get(ecode, f"op_{ecode}")
            tokens.append({"kind": "op", "op": op, "code": ecode})
        elif eot == -1:
            if ecode == -1:
                tokens.append({"kind": "lparen"})
            elif ecode == -2:
                tokens.append({"kind": "rparen"})
            elif ecode == -3:
                tokens.append({"kind": "comma"})
            elif ecode == 0 and len(tdata) >= 4:
                val = struct.unpack_from("<i", tdata, 0)[0]
                tokens.append({"kind": "int", "value": val})
            elif ecode == 3:
                tokens.append({"kind": "string", "value": _decode_utf16le_z(tdata)})
            elif ecode == 23 and len(tdata) >= 8:
                dval = struct.unpack_from("<d", tdata, 0)[0]
                tokens.append({"kind": "double", "value": dval})
            elif ecode == 24 and len(tdata) >= 6:
                gv_idx = struct.unpack_from("<H", tdata, 4)[0]
                gv_name = ""
                if global_values and 0 <= gv_idx < len(global_values):
                    gv_name = global_values[gv_idx].get("name", "")
                tokens.append({"kind": "global_value", "index": gv_idx, "name": gv_name})
            elif ecode == 50 and len(tdata) >= 6:
                gs_idx = struct.unpack_from("<H", tdata, 4)[0]
                tokens.append({"kind": "global_string", "index": gs_idx, "name": ""})
            elif len(tdata) == 0:
                tokens.append(
                    {
                        "kind": "special_func",
                        "code": ecode,
                        "name": SPECIAL_EXPR_NAMES.get(ecode, f"SpecialExpr_{ecode}"),
                    }
                )
            else:
                msg = (
                    f"Unknown special expression token code={ecode} size={esz} "
                    f"at offset=0x{base_offset + pos:X}, skipped"
                )
                warnings.warn(msg, stacklevel=2)
                if warn_list is not None:
                    warn_list.append({"scope": "Expression", "ot": eot, "code": ecode, "size": esz, "offset": base_offset + pos})
                tokens.append({"kind": "unknown_token", "object_type": eot, "code": ecode, "raw_size": len(tdata)})
        elif eot < -1:
            sys_name = SYSTEM_OBJECT_NAMES.get(eot, f"System({eot})")
            if len(tdata) == 0:
                tokens.append({"kind": "sys_expr", "object_type": eot, "object_name": sys_name, "code": ecode})
            elif len(tdata) == 4:
                oi, oil = struct.unpack_from("<HH", tdata, 0)
                tokens.append(
                    {
                        "kind": "sys_expr",
                        "object_type": eot,
                        "object_name": sys_name,
                        "code": ecode,
                        "object_info": oi,
                        "object_info_list": oil,
                    }
                )
            else:
                msg = (
                    f"Unknown system expression token ot={eot} code={ecode} size={esz} "
                    f"at offset=0x{base_offset + pos:X}, skipped"
                )
                warnings.warn(msg, stacklevel=2)
                if warn_list is not None:
                    warn_list.append({"scope": "Expression", "ot": eot, "code": ecode, "size": esz, "offset": base_offset + pos})
                tokens.append({"kind": "unknown_token", "object_type": eot, "code": ecode, "raw_size": len(tdata)})
        else:  # eot >= 2 (object expression)
            if len(tdata) >= 4:
                oi, oil = struct.unpack_from("<HH", tdata, 0)
                obj_name = _resolve_event_object_name(eot, oi, evob_map, frame_objects)
                if ecode == 16 and len(tdata) >= 6:
                    idx = struct.unpack_from("<h", tdata, 4)[0]
                    tokens.append(
                        {
                            "kind": "alterable_value",
                            "object_type": eot,
                            "object_info": oi,
                            "object_name": obj_name,
                            "index": idx,
                            "label": _alt_value_label(idx),
                        }
                    )
                elif ecode == 19 and len(tdata) >= 6:
                    idx = struct.unpack_from("<h", tdata, 4)[0]
                    tokens.append(
                        {
                            "kind": "alterable_string",
                            "object_type": eot,
                            "object_info": oi,
                            "object_name": obj_name,
                            "index": idx,
                            "label": _alt_value_label(idx),
                        }
                    )
                else:
                    if eot == 7 and ecode == 80:
                        ename = "CounterValue"
                    else:
                        ename = OBJECT_EXPR_NAMES.get(ecode, f"expr_{ecode}")
                    tok_dict: dict[str, Any] = {
                        "kind": "obj_expr",
                        "object_type": eot,
                        "object_info": oi,
                        "object_info_list": oil,
                        "object_name": obj_name,
                        "code": ecode,
                        "expr_name": ename,
                    }
                    if len(tdata) >= 6:
                        tok_dict["extra_i16"] = struct.unpack_from("<h", tdata, 4)[0]
                    tokens.append(tok_dict)
            else:
                msg = (
                    f"Unknown object expression token ot={eot} code={ecode} size={esz} "
                    f"at offset=0x{base_offset + pos:X}, skipped"
                )
                warnings.warn(msg, stacklevel=2)
                if warn_list is not None:
                    warn_list.append({"scope": "Expression", "ot": eot, "code": ecode, "size": esz, "offset": base_offset + pos})
                tokens.append({"kind": "unknown_token", "object_type": eot, "code": ecode, "raw_size": len(tdata)})

        pos += esz

    const_val = _eval_constant_tokens(tokens)
    return {
        "comparison": comparison,
        "comparison_op": COMPARISON_NAMES.get(comparison, f"cmp_{comparison}"),
        "tokens": tokens,
        "constant_value": const_val,
        "text": _format_expr_tokens(tokens),
    }


def _decode_position_struct(data: bytes) -> dict[str, Any]:
    oi_parent, flags, x, y, slope, angle, direction, type_parent, oi_list, layer = struct.unpack_from(
        "<HHhhhhihhh", data, 0
    )
    return {
        "object_info_parent": oi_parent,
        "flags": flags,
        "x": x,
        "y": y,
        "slope": slope,
        "angle": angle,
        "dir": direction,
        "type_parent": type_parent,
        "object_info_list": oi_list,
        "layer": layer,
    }


def decode_event_parameter(
    pcode: int,
    payload: bytes,
    evob_map: dict[int, EventObject] | None = None,
    global_values: list[dict[str, Any]] | None = None,
    frame_objects: dict[int, ObjectItem] | None = None,
    warn_list: list[dict[str, Any]] | None = None,
    offset: int = 0,
) -> EventParameter:
    """Decode a single MFA event parameter by code; unknown codes warn and skip safely."""
    if pcode in EXPR_PARAM_CODES:
        expr = decode_expression_payload(
            payload, evob_map, global_values, frame_objects, warn_list, base_offset=offset + 4
        )
        kind = "comparison" if pcode in (23, 46) else "expression"
        return EventParameter(code=pcode, kind=kind, value=expr)

    if pcode == 1 and len(payload) >= 6:  # Object
        oil, oi, ot = struct.unpack_from("<HHh", payload, 0)
        return EventParameter(
            code=pcode,
            kind="object",
            value={
                "object_info_list": oil,
                "object_info": oi,
                "object_type": ot,
                "object_name": _resolve_event_object_name(ot, oi, evob_map, frame_objects),
            },
        )
    if pcode == 2 and len(payload) >= 10:  # Time
        timer, loops, comp = struct.unpack_from("<iih", payload, 0)
        return EventParameter(
            code=pcode,
            kind="time",
            value={"timer": timer, "loops": loops, "comparison": comp},
        )
    if pcode in (3, 10, 14, 17, 26, 32) and len(payload) >= 2:  # i16 values (Short/Anim/Key/Joy/Frame/Click)
        val = struct.unpack_from("<h", payload, 0)[0]
        kind_map = {3: "short", 10: "animation", 14: "key", 17: "joystick", 26: "frame", 32: "click"}
        return EventParameter(code=pcode, kind=kind_map[pcode], value=val)
    if pcode in (5, 25) and len(payload) >= 4:  # i32
        val = struct.unpack_from("<i", payload, 0)[0]
        return EventParameter(code=pcode, kind="int", value=val)
    if pcode in (6, 35) and len(payload) >= 4:  # Sample
        shandle, sflags = struct.unpack_from("<hH", payload, 0)
        sname = _decode_utf16le_z(payload[4:])
        return EventParameter(
            code=pcode,
            kind="sample",
            value={"handle": shandle, "flags": sflags, "name": sname},
        )
    if pcode == 9 and len(payload) >= 26:  # Create
        pos_d = _decode_position_struct(payload[:22])
        oil, oi = struct.unpack_from("<HH", payload, 22)
        pos_d["create_object_info_list"] = oil
        pos_d["create_object_info"] = oi
        pos_d["create_object_name"] = _resolve_event_object_name(2, oi, evob_map, frame_objects)
        return EventParameter(code=pcode, kind="create", value=pos_d)
    if pcode == 13 and len(payload) >= 8:  # Every
        delay, compt = struct.unpack_from("<ii", payload, 0)
        return EventParameter(code=pcode, kind="every", value={"delay": delay, "compt": compt})
    if pcode == 16 and len(payload) >= 22:  # Position
        return EventParameter(code=pcode, kind="position", value=_decode_position_struct(payload[:22]))
    if pcode == 18 and len(payload) >= 32:  # Shoot
        pos_d = _decode_position_struct(payload[:22])
        oil, oi, _unk, speed = struct.unpack_from("<HHhi", payload, 22)
        pos_d["shoot_object_info_list"] = oil
        pos_d["shoot_object_info"] = oi
        pos_d["shoot_object_name"] = _resolve_event_object_name(2, oi, evob_map, frame_objects)
        pos_d["speed"] = speed
        return EventParameter(code=pcode, kind="shoot", value=pos_d)
    if pcode == 19 and len(payload) >= 8:  # Zone
        x1, y1, x2, y2 = struct.unpack_from("<hhhh", payload, 0)
        return EventParameter(code=pcode, kind="zone", value={"x1": x1, "y1": y1, "x2": x2, "y2": y2})
    if pcode == 29 and len(payload) >= 4:  # NewDirection
        dirs = struct.unpack_from("<I", payload, 0)[0]
        return EventParameter(code=pcode, kind="direction", value=dirs)
    if pcode == 38 and len(payload) >= 4:  # Group header
        gflags, gid = struct.unpack_from("<HH", payload, 0)
        gname = _decode_utf16le_z(payload[4:196])
        return EventParameter(code=pcode, kind="group", value={"flags": gflags, "id": gid, "name": gname})
    if pcode == 39 and len(payload) >= 8:  # GroupPointer
        ptr, gid, _unk = struct.unpack_from("<ihh", payload, 0)
        return EventParameter(code=pcode, kind="group_pointer", value={"pointer": ptr, "id": gid})
    if pcode == 49 and len(payload) >= 2:  # GlobalValue
        gv_idx = struct.unpack_from("<H", payload, 0)[0]
        gv_name = ""
        if global_values and 0 <= gv_idx < len(global_values):
            gv_name = global_values[gv_idx].get("name", "")
        return EventParameter(
            code=pcode,
            kind="global_value",
            value={"index": gv_idx, "label": _alt_value_label(gv_idx), "name": gv_name},
        )
    if pcode == 50 and len(payload) >= 2:  # AlterableValue
        av_idx = struct.unpack_from("<h", payload, 0)[0]
        return EventParameter(
            code=pcode,
            kind="alterable_value",
            value={"index": av_idx, "label": _alt_value_label(av_idx)},
        )
    if pcode == 58 and len(payload) >= 2:  # GlobalString
        gs_idx = struct.unpack_from("<h", payload, 0)[0]
        return EventParameter(
            code=pcode,
            kind="global_string",
            value={"index": gs_idx, "label": _alt_value_label(gs_idx)},
        )
    if pcode == 61 and len(payload) >= 2:  # AlterableString
        as_idx = struct.unpack_from("<h", payload, 0)[0]
        return EventParameter(
            code=pcode,
            kind="alterable_string",
            value={"index": as_idx, "label": _alt_value_label(as_idx)},
        )

    msg = f"Unknown event parameter code={pcode} (size={len(payload) + 4}) at offset=0x{offset:X}, skipped"
    warnings.warn(msg, stacklevel=2)
    if warn_list is not None:
        warn_list.append({"scope": "EventParameter", "code": pcode, "size": len(payload) + 4, "offset": offset})
    return EventParameter(code=pcode, kind="unknown", value={"raw_size": len(payload)})


def decode_evts_block(
    data: bytes,
    evob_map: dict[int, EventObject] | None = None,
    global_values: list[dict[str, Any]] | None = None,
    frame_objects: dict[int, ObjectItem] | None = None,
    warn_list: list[dict[str, Any]] | None = None,
) -> list[EventEntry]:
    """Decode a raw MFA Evts payload into a list of EventEntry objects."""
    events: list[EventEntry] = []
    pos = 0
    total = len(data)
    group_stack: list[tuple[int, str]] = []
    event_seq = 0

    while pos + 2 <= total:
        raw_sz = struct.unpack_from("<h", data, pos)[0]
        if raw_sz == 0:
            break
        gsz = -raw_sz if raw_sz < 0 else raw_sz
        if gsz < 14 or pos + gsz > total:
            msg = f"Invalid EventGroup size={raw_sz} at offset=0x{pos:X} (len={total}), stopping"
            warnings.warn(msg, stacklevel=2)
            if warn_list is not None:
                warn_list.append({"scope": "EventGroup", "size": raw_sz, "offset": pos})
            break

        n_cond = data[pos + 2]
        n_act = data[pos + 3]
        gflags = struct.unpack_from("<H", data, pos + 4)[0]
        group_end = pos + gsz
        cur = pos + 14

        conditions: list[EventClause] = []
        actions: list[EventClause] = []
        malformed = False

        for is_cond, count, hdr_sz, target_list in (
            (True, n_cond, 16, conditions),
            (False, n_act, 14, actions),
        ):
            for _ in range(count):
                if cur + hdr_sz > group_end:
                    msg = f"Truncated {'condition' if is_cond else 'action'} at offset=0x{cur:X}"
                    warnings.warn(msg, stacklevel=2)
                    if warn_list is not None:
                        warn_list.append({"scope": "EventClause", "offset": cur, "reason": "truncated"})
                    malformed = True
                    break
                csz, otype, code, oi, oil = struct.unpack_from("<HhhHH", data, cur)
                if csz < hdr_sz or cur + csz > group_end:
                    msg = f"Invalid clause size={csz} at offset=0x{cur:X}"
                    warnings.warn(msg, stacklevel=2)
                    if warn_list is not None:
                        warn_list.append({"scope": "EventClause", "offset": cur, "size": csz})
                    malformed = True
                    break
                cflags = data[cur + 10]
                other_flags = data[cur + 11]
                n_params = data[cur + 12]
                def_type = data[cur + 13]
                ident = struct.unpack_from("<H", data, cur + 14)[0] if is_cond else None
                obj_name = _resolve_event_object_name(otype, oi, evob_map, frame_objects)

                params: list[EventParameter] = []
                pcur = cur + hdr_sz
                clause_end = cur + csz
                for _ in range(n_params):
                    if pcur + 4 > clause_end:
                        msg = f"Truncated parameter header at offset=0x{pcur:X}"
                        warnings.warn(msg, stacklevel=2)
                        if warn_list is not None:
                            warn_list.append({"scope": "EventParameter", "offset": pcur, "reason": "truncated"})
                        break
                    psz, pcode = struct.unpack_from("<Hh", data, pcur)
                    if psz < 4 or pcur + psz > clause_end:
                        msg = f"Invalid parameter size={psz} code={pcode} at offset=0x{pcur:X}"
                        warnings.warn(msg, stacklevel=2)
                        if warn_list is not None:
                            warn_list.append({"scope": "EventParameter", "code": pcode, "size": psz, "offset": pcur})
                        break
                    payload = data[pcur + 4 : pcur + psz]
                    params.append(
                        decode_event_parameter(
                            pcode, payload, evob_map, global_values, frame_objects, warn_list, offset=pcur
                        )
                    )
                    pcur += psz

                target_list.append(
                    EventClause(
                        is_condition=is_cond,
                        object_type=otype,
                        code=code,
                        object_info=oi,
                        object_info_list=oil,
                        object_name=obj_name,
                        flags=cflags,
                        other_flags=other_flags,
                        def_type=def_type,
                        identifier=ident,
                        params=params,
                    )
                )
                cur += csz
            if malformed:
                break

        # Track Fusion Event Editor group start (-10) and end (-11)
        is_group_start = (
            len(conditions) == 1
            and conditions[0].object_type == -1
            and conditions[0].code == -10
            and len(conditions[0].params) >= 1
            and conditions[0].params[0].kind == "group"
        )
        is_group_end = (
            len(conditions) == 1
            and conditions[0].object_type == -1
            and conditions[0].code == -11
        )
        if is_group_start:
            gval = conditions[0].params[0].value
            group_stack.append((gval["id"], gval["name"]))

        cur_gid = group_stack[-1][0] if group_stack else None
        cur_gname = group_stack[-1][1] if group_stack else None
        event_seq += 1
        events.append(
            EventEntry(
                index=event_seq,
                flags=gflags,
                group_id=cur_gid,
                group_name=cur_gname,
                conditions=conditions,
                actions=actions,
            )
        )

        if is_group_end and group_stack:
            group_stack.pop()

        pos = group_end

    return events


def _read_transition(reader: BinaryStreamReader) -> dict[str, Any]:
    filename = reader.read_auto_string()
    module_name = reader.read_auto_string()
    module = reader.read_i32()
    trans_id = reader.read_ascii(4)
    duration = reader.read_i32()
    use_color = reader.read_i32() != 0
    color = reader.read_color()
    param_len = reader.read_i32()
    reader.skip(param_len)
    return {
        "filename": filename,
        "module_name": module_name,
        "module": module,
        "id": trans_id,
        "duration": duration,
        "use_color": use_color,
        "color": color,
    }


def _read_chunk_loop(
    reader: BinaryStreamReader,
    known_chunks: dict[int, str],
    scope: str,
    warn_list: list[dict[str, Any]] | None = None,
    max_offset: int | None = None,
) -> dict[int, bytes]:
    """Read MFA byte-ID + i32-size chunks until ID == 0."""
    chunks: dict[int, bytes] = {}
    while True:
        if max_offset is not None and reader.tell() >= max_offset:
            break
        if reader.remaining() < 1:
            break
        offset = reader.tell()
        cid = reader.read_u8()
        if cid == 0:
            break
        csize = reader.read_i32()
        if csize < 0 or (max_offset is not None and reader.tell() + csize > max_offset):
            msg = f"Invalid chunk size {csize} for {scope} chunk 0x{cid:02X} at offset 0x{offset:X}"
            warnings.warn(msg, stacklevel=2)
            if warn_list is not None:
                warn_list.append({"scope": scope, "id": f"0x{cid:02X}", "offset": offset, "size": csize})
            break
        data = reader.read_bytes(csize)
        if cid not in known_chunks:
            msg = f"Unknown {scope} chunk id=0x{cid:02X} at offset=0x{offset:X} (size={csize}), skipped"
            warnings.warn(msg, stacklevel=2)
            if warn_list is not None:
                warn_list.append({"scope": scope, "id": f"0x{cid:02X}", "offset": offset, "size": csize})
        chunks[cid] = data
    return chunks


def _skip_font_bank(reader: BinaryStreamReader, is_unicode: bool) -> int:
    count = reader.read_i32()
    name_bytes = 64 if is_unicode else 32
    entry_size = 44 + name_bytes
    reader.skip(count * entry_size)
    return count


def _skip_sound_bank(reader: BinaryStreamReader) -> int:
    count = reader.read_i32()
    for _ in range(count):
        _handle, _checksum, _refs, data_size, _flags, _freq, _name_len = struct.unpack(
            "<IiIiIii", reader.read_bytes(28)
        )
        reader.skip(data_size)
    return count


def _skip_music_bank(reader: BinaryStreamReader) -> int:
    count = reader.read_i32()
    for _ in range(count):
        _handle, _checksum, _refs, data_size, _flags, _freq, _name_len = struct.unpack(
            "<IiIiIii", reader.read_bytes(28)
        )
        reader.skip(data_size)
    return count


def _index_image_bank(reader: BinaryStreamReader, store_entries: bool = True) -> tuple[int, list[list[int]], dict[int, ImageEntry]]:
    graphic_mode = reader.read_i32()
    _palette_version = reader.read_i16()
    palette_entries = reader.read_i16()
    palette: list[list[int]] = []
    if palette_entries > 0:
        pal_raw = reader.read_bytes(palette_entries * 4)
        if store_entries:
            for i in range(0, len(pal_raw), 4):
                palette.append([pal_raw[i], pal_raw[i + 1], pal_raw[i + 2], pal_raw[i + 3]])

    image_count = reader.read_i32()
    entries: dict[int, ImageEntry] = {}
    for _ in range(image_count):
        handle, checksum, refs, data_size = struct.unpack("<Iiii", reader.read_bytes(16))
        if store_entries:
            width, height, gmode, flags, _unk, hx, hy, ax, ay, tr, tg, tb, ta = struct.unpack(
                "<hhBBhhhhhBBBB", reader.read_bytes(20)
            )
            payload_offset = reader.tell()
            reader.skip(data_size)
            entries[handle] = ImageEntry(
                handle=handle,
                checksum=checksum,
                references=refs,
                width=width,
                height=height,
                graphic_mode=gmode,
                flags=flags,
                hotspot_x=hx,
                hotspot_y=hy,
                action_x=ax,
                action_y=ay,
                transparent_color=[tr, tg, tb, ta],
                payload_offset=payload_offset,
                payload_size=data_size,
            )
        else:
            reader.skip(20 + data_size)
    return graphic_mode, palette, entries


def decode_image_payload(
    entry: ImageEntry,
    payload: bytes,
    palette: list[list[int]] | None = None,
) -> Image.Image:
    """Decode an MFA ImageBank entry payload into a PIL RGBA Image."""
    w, h = entry.width, entry.height
    if w <= 0 or h <= 0:
        return Image.new("RGBA", (max(1, w), max(1, h)), (0, 0, 0, 0))

    if entry.flags & IMG_FLAG_LZX:
        if len(payload) < 4:
            raise ValueError(f"Truncated compressed payload for image handle {entry.handle}")
        _decomp_size = struct.unpack_from("<I", payload, 0)[0]
        comp = payload[4:]
        try:
            raw = zlib.decompress(comp)
        except zlib.error:
            raw = zlib.decompress(comp, -zlib.MAX_WBITS)
    else:
        raw = payload

    has_alpha = bool(entry.flags & IMG_FLAG_ALPHA)
    has_rle = bool(entry.flags & (IMG_FLAG_RLE | IMG_FLAG_RLEW | IMG_FLAG_RLET))
    tr, tg, tb = entry.transparent_color[0], entry.transparent_color[1], entry.transparent_color[2]

    if entry.graphic_mode == 4 and not has_rle:
        # 24-bit BGR + optional 8-bit alpha plane (4-byte aligned rows).
        # Determine exact color row stride from decompressed payload size:
        # Fusion 2.5+ / NebulaFD MFA writes packed BGR (stride = w*3), while
        # older Fusion builds may use 2-byte, 4-byte, or pad*3 row padding.
        alpha_pad = (4 - (w % 4)) % 4
        alpha_stride = w + alpha_pad
        alpha_plane_size = alpha_stride * h if has_alpha else 0
        color_avail = len(raw) - alpha_plane_size if has_alpha and len(raw) >= alpha_plane_size else len(raw)

        candidate_strides = [
            w * 3,
            w * 3 + ((w * 3) % 2),
            w * 3 + ((w * 3) % 2) * 3,
            ((w * 3 + 3) // 4) * 4,
        ]
        row_stride = None
        for cand in candidate_strides:
            if cand * h == color_avail:
                row_stride = cand
                break
        if row_stride is None:
            for cand in candidate_strides:
                if cand * h <= color_avail:
                    row_stride = cand
                    break
        if row_stride is None:
            raise ValueError(
                f"Image {entry.handle} ({w}x{h}) raw size {len(raw)} too small for BGR plane"
            )
        color_plane_size = row_stride * h

        if row_stride == w * 3:
            rgb_img = Image.frombytes("RGB", (w, h), raw[:color_plane_size], "raw", "BGR")
        else:
            rgb_img = Image.frombytes("RGB", (w, h), raw[:color_plane_size], "raw", "BGR", row_stride, 1)

        if has_alpha:
            alpha_end = color_plane_size + alpha_plane_size
            if alpha_end <= len(raw):
                if alpha_stride == w:
                    alpha_img = Image.frombytes("L", (w, h), raw[color_plane_size:alpha_end])
                else:
                    alpha_img = Image.frombytes(
                        "L", (w, h), raw[color_plane_size:alpha_end], "raw", "L", alpha_stride, 1
                    )
                rgba_img = rgb_img.convert("RGBA")
                rgba_img.putalpha(alpha_img)
                return rgba_img

        # No explicit alpha channel: apply transparent color key
        rgba_img = rgb_img.convert("RGBA")
        px = bytearray(rgba_img.tobytes())
        for i in range(0, len(px), 4):
            if px[i] == tr and px[i + 1] == tg and px[i + 2] == tb:
                px[i + 3] = 0
        return Image.frombytes("RGBA", (w, h), bytes(px))

    if entry.graphic_mode == 8:
        # 32-bit BGRA (Fusion 2.5+)
        stride = w * 4
        if len(raw) < stride * h:
            raise ValueError(f"Image {entry.handle} mode 8 truncated: {len(raw)} < {stride * h}")
        rgba_img = Image.frombytes("RGBA", (w, h), raw[: stride * h], "raw", "BGRA")
        if not has_alpha and not (entry.flags & IMG_FLAG_RGBA):
            px = bytearray(rgba_img.tobytes())
            for i in range(0, len(px), 4):
                if px[i] == tr and px[i + 1] == tg and px[i + 2] == tb:
                    px[i + 3] = 0
                else:
                    px[i + 3] = 255
            return Image.frombytes("RGBA", (w, h), bytes(px))
        return rgba_img

    raise NotImplementedError(
        f"Unsupported MFA image encoding: handle={entry.handle}, mode={entry.graphic_mode}, flags=0x{entry.flags:02X}"
    )


class MFAReader:
    """Reader for Clickteam Fusion 2.5 .mfa files (MFU2 / MFA2)."""

    def __init__(self, path: str | Path) -> None:
        self.path = Path(path)
        self._fp: BinaryIO | None = None
        self.header: dict[str, Any] = {}
        self.extensions: list[ExtensionEntry] = []
        self.extensions_by_handle: dict[int, ExtensionEntry] = {}
        self.frame_offsets: list[int] = []
        self.return_offset: int = 0
        self.image_bank_graphic_mode: int = 0
        self.image_palette: list[list[int]] = []
        self.images: dict[int, ImageEntry] = {}
        self.global_values: list[dict[str, Any]] = []
        self.global_strings: list[dict[str, Any]] = []
        self.unknown_chunks: list[dict[str, Any]] = []
        self._is_unicode: bool = True
        self._parse_header_and_index()

    def close(self) -> None:
        if self._fp is not None:
            self._fp.close()
            self._fp = None

    def __enter__(self) -> "MFAReader":
        return self

    def __exit__(self, exc_type: Any, exc: Any, tb: Any) -> None:
        self.close()

    def _get_reader(self) -> BinaryStreamReader:
        if self._fp is None:
            self._fp = self.path.open("rb")
        return BinaryStreamReader(self._fp, unicode_default=self._is_unicode)

    def _parse_header_and_index(self) -> None:
        r = self._get_reader()
        r.seek(0)
        magic = r.read_ascii(4)
        if magic not in ("MFU2", "MFA2"):
            raise ValueError(f"Unsupported MFA magic: {magic!r}")
        self._is_unicode = magic == "MFU2"
        r.unicode_default = self._is_unicode

        runtime_ver = r.read_u16()
        runtime_subver = r.read_u16()
        product_ver = r.read_i32()
        product_build = r.read_i32()
        _stamp_unk = r.read_i32()

        app_name_pre = r.read_auto_string()
        _unused_pre = r.read_auto_string()
        editor_filename = r.read_auto_string()

        stamp_len = r.read_i32()
        r.skip(stamp_len)

        # Banks: ATNF (Font), APMS (Sound), ASUM (Music), AGMI (Icon), AGMI (Image)
        font_tag = r.read_ascii(4)
        if font_tag != "ATNF":
            raise ValueError(f"Expected ATNF bank tag at 0x{r.tell() - 4:X}, got {font_tag!r}")
        font_count = _skip_font_bank(r, self._is_unicode)

        sound_tag = r.read_ascii(4)
        if sound_tag != "APMS":
            raise ValueError(f"Expected APMS bank tag at 0x{r.tell() - 4:X}, got {sound_tag!r}")
        sound_count = _skip_sound_bank(r)

        music_tag = r.read_ascii(4)
        if music_tag != "ASUM":
            raise ValueError(f"Expected ASUM bank tag at 0x{r.tell() - 4:X}, got {music_tag!r}")
        music_count = _skip_music_bank(r)

        icon_tag = r.read_ascii(4)
        if icon_tag != "AGMI":
            raise ValueError(f"Expected AGMI icon bank tag at 0x{r.tell() - 4:X}, got {icon_tag!r}")
        _, _, icon_entries = _index_image_bank(r, store_entries=False)

        img_tag = r.read_ascii(4)
        if img_tag != "AGMI":
            raise ValueError(f"Expected AGMI image bank tag at 0x{r.tell() - 4:X}, got {img_tag!r}")
        self.image_bank_graphic_mode, self.image_palette, self.images = _index_image_bank(
            r, store_entries=True
        )

        app_name = r.read_auto_string()
        author = r.read_auto_string()
        description = r.read_auto_string()
        copyright_str = r.read_auto_string()
        company = r.read_auto_string()
        version = r.read_auto_string()

        window_width = r.read_i32()
        window_height = r.read_i32()
        border_color = r.read_color()
        display_flags = r.read_u32()
        graphic_flags = r.read_u32()

        help_file = r.read_auto_string()
        _unused2 = r.read_auto_string()
        init_score = (r.read_i32() + 1) * -1
        init_lives = (r.read_i32() + 1) * -1
        framerate = r.read_i32()
        build_type = r.read_i32()

        target_filename = r.read_auto_string()
        _unused3 = r.read_auto_string()
        _unused4 = r.read_auto_string()
        about = r.read_auto_string()
        _unk_after_about = r.read_i32()

        binary_file_count = r.read_i32()
        binary_files = [r.read_auto_string() for _ in range(binary_file_count)]

        control_count = r.read_i32()
        for _ in range(control_count):
            _ctrl_type = r.read_i32()
            key_count = r.read_i32()
            r.skip(key_count * 4)

        # MenuBar: u32 mainSize + mainSize bytes
        menu_size = r.read_u32()
        r.skip(menu_size)
        _window_menu = r.read_i32()

        # Menu images: count * 8 bytes
        menu_img_count = r.read_i32()
        r.skip(menu_img_count * 8)

        # Global values
        gv_count = r.read_i32()
        global_values: list[dict[str, Any]] = []
        for _ in range(gv_count):
            gname = r.read_auto_string()
            _gtype = r.read_i32()
            gval = r.read_i32()
            global_values.append({"name": gname, "value": gval})
        self.global_values = global_values

        # Global strings
        gs_count = r.read_i32()
        global_strings: list[dict[str, Any]] = []
        for _ in range(gs_count):
            gname = r.read_auto_string()
            _gtype = r.read_i32()
            gval = r.read_auto_string()
            global_strings.append({"name": gname, "value": gval})
        self.global_strings = global_strings

        # Global events
        global_events_size = r.read_u32()
        if global_events_size > 0:
            r.skip(global_events_size)

        graphic_mode = r.read_i32()
        icon_img_count = r.read_i32()
        r.skip(icon_img_count * 4)

        # Qualifiers
        qual_count = r.read_i32()
        qualifiers = []
        for _ in range(qual_count):
            qname = r.read_auto_string()
            qhandle = r.read_i32()
            qualifiers.append({"name": qname, "handle": qhandle})

        # Extensions
        ext_count = r.read_u32()
        self.extensions = []
        self.extensions_by_handle = {}
        for _ in range(ext_count):
            ehandle = r.read_i32()
            efilename = r.read_auto_string()
            ename = r.read_auto_string()
            emagic = r.read_i32()
            esubtype = r.read_auto_string()
            _is_ext_uni = r.read_i32()
            ext = ExtensionEntry(
                handle=ehandle,
                filename=efilename,
                name=ename,
                magic=emagic,
                subtype=esubtype,
            )
            self.extensions.append(ext)
            self.extensions_by_handle[ehandle] = ext

        if r.peek_i32() > 900:
            r.skip(2)

        frame_count = r.read_i32()
        self.frame_offsets = [r.read_u32() for _ in range(frame_count)]
        self.return_offset = r.read_u32()

        # Read MFA app tail chunks
        if self.return_offset < r.size():
            r.seek(self.return_offset)
            _read_chunk_loop(r, KNOWN_MFA_APP_CHUNKS, "MFAApp", self.unknown_chunks)

        self.header = {
            "magic": magic,
            "runtime_version": runtime_ver,
            "runtime_subversion": runtime_subver,
            "product_version": product_ver,
            "product_build": product_build,
            "name": app_name or app_name_pre,
            "author": author,
            "description": description,
            "copyright": copyright_str,
            "company": company,
            "version": version,
            "window_width": window_width,
            "window_height": window_height,
            "border_color": border_color[:3],
            "display_flags": display_flags,
            "graphic_flags": graphic_flags,
            "framerate": framerate,
            "build_type": build_type,
            "graphic_mode": graphic_mode,
            "init_score": init_score,
            "init_lives": init_lives,
            "help_file": help_file,
            "editor_filename": editor_filename,
            "target_filename": target_filename,
            "about": about,
            "frame_count": frame_count,
            "font_count": font_count,
            "sound_count": sound_count,
            "music_count": music_count,
            "image_count": len(self.images),
            "binary_files": binary_files,
            "global_values_count": len(global_values),
            "global_strings_count": len(global_strings),
            "global_events_size": global_events_size,
            "qualifiers": qualifiers,
            "extensions": [e.to_dict() for e in self.extensions],
        }

    def get_frame_summaries(self) -> list[dict[str, Any]]:
        """Read lightweight summary (index, handle, name, width, height, bg, layers) for all frames."""
        r = self._get_reader()
        summaries: list[dict[str, Any]] = []
        for idx, offset in enumerate(self.frame_offsets):
            r.seek(offset)
            handle = r.read_i32()
            name = r.read_auto_string()
            width = r.read_i32()
            height = r.read_i32()
            bg_color = r.read_color()[:3]
            flags = r.read_u32()
            _max_objects = r.read_i32()
            _password = r.read_auto_string()
            ibs_len = r.read_i32()
            r.skip(ibs_len)
            _ed_x = r.read_i32()
            _ed_y = r.read_i32()
            pal_entries = r.read_i32()
            r.skip(pal_entries * 4)
            _icon_handle = r.read_i32()
            _ed_layer = r.read_i32()
            layer_count = r.read_i32()
            layers: list[dict[str, Any]] = []
            for li in range(layer_count):
                lname = r.read_auto_string()
                lflags = r.read_u32()
                sx = r.read_f32()
                sy = r.read_f32()
                layers.append(
                    {
                        "index": li,
                        "name": lname,
                        "flags": lflags,
                        "scroll_x": sx,
                        "scroll_y": sy,
                    }
                )
            summaries.append(
                {
                    "index": idx,
                    "handle": handle,
                    "name": name,
                    "width": width,
                    "height": height,
                    "background_color": bg_color,
                    "flags": flags,
                    "layers": layers,
                }
            )
        return summaries

    def _resolve_object_type_name(self, type_id: int) -> str:
        if type_id in OBJECT_TYPE_NAMES:
            return OBJECT_TYPE_NAMES[type_id]
        ext = self.extensions_by_handle.get(type_id - 32)
        if ext is not None:
            return f"Extension:{ext.name}"
        return f"Extension:{type_id}"

    def _read_active_animations(self, r: BinaryStreamReader) -> tuple[dict[int, dict[str, Any]], list[int]]:
        has_anims = r.read_u8()
        if has_anims == 0:
            return {}, []
        anim_count = r.read_u32()
        anims: dict[int, dict[str, Any]] = {}
        seen: set[int] = set()
        images: list[int] = []
        for ai in range(anim_count):
            anim_name = r.read_auto_string()
            dir_count = r.read_i32()
            dirs: list[dict[str, Any]] = []
            for _ in range(dir_count):
                dir_idx = r.read_i32()
                min_spd = r.read_i32()
                max_spd = r.read_i32()
                repeat = r.read_i32()
                repeat_frame = r.read_i32()
                frame_cnt = r.read_i32()
                frames = list(struct.unpack(f"<{frame_cnt}I", r.read_bytes(frame_cnt * 4))) if frame_cnt else []
                for h in frames:
                    if h not in seen:
                        seen.add(h)
                        images.append(h)
                dirs.append(
                    {
                        "direction": dir_idx,
                        "min_speed": min_spd,
                        "max_speed": max_spd,
                        "repeat": repeat,
                        "repeat_frame": repeat_frame,
                        "frames": frames,
                    }
                )
            if dirs or anim_name:
                anims[ai] = {"name": anim_name, "directions": dirs}
        return anims, images

    def _read_common_loader_header(self, r: BinaryStreamReader) -> dict[str, Any]:
        obj_flags = r.read_u32()
        new_obj_flags = r.read_u32()
        bg_color = r.read_color()
        qualifiers_raw = list(struct.unpack("<8h", r.read_bytes(16)))
        qualifiers = [q for q in qualifiers_raw if q != -1]
        _end_qual = r.read_i16()

        alt_val_count = r.read_i32()
        alt_values: list[dict[str, Any]] = []
        for _ in range(alt_val_count):
            vname = r.read_auto_string()
            _vtype = r.read_i32()
            vval = r.read_i32()
            alt_values.append({"name": vname, "value": vval})

        alt_str_count = r.read_i32()
        alt_strings: list[dict[str, Any]] = []
        for _ in range(alt_str_count):
            sname = r.read_auto_string()
            _stype = r.read_i32()
            sval = r.read_auto_string()
            alt_strings.append({"name": sname, "value": sval})

        mov_count = r.read_i32()
        movements: list[dict[str, Any]] = []
        for _ in range(mov_count):
            mname = r.read_auto_string()
            mext = r.read_auto_string()
            mid = r.read_i32()
            mdata_size = r.read_i32()
            r.skip(mdata_size)
            movements.append({"name": mname, "extension": mext, "id": mid, "data_size": mdata_size})

        beh_count = r.read_i32()
        behaviors: list[dict[str, Any]] = []
        for _ in range(beh_count):
            bname = r.read_auto_string()
            bdata_size = r.read_i32()
            r.skip(bdata_size)
            behaviors.append({"name": bname, "data_size": bdata_size})

        fade_in: dict[str, Any] | None = None
        if r.read_u8() == 1:
            fade_in = _read_transition(r)
        fade_out: dict[str, Any] | None = None
        if r.read_u8() == 1:
            fade_out = _read_transition(r)

        return {
            "object_flags": obj_flags,
            "new_object_flags": new_obj_flags,
            "background": bg_color,
            "qualifiers": qualifiers,
            "alterable_values": alt_values,
            "alterable_strings": alt_strings,
            "movements": movements,
            "behaviors": behaviors,
            "fade_in": fade_in,
            "fade_out": fade_out,
        }

    def _read_frame_object(
        self, r: BinaryStreamReader, frame_warnings: list[dict[str, Any]], max_offset: int
    ) -> ObjectItem:
        obj_type = r.read_i32()
        handle = r.read_i32()
        name = r.read_auto_string()
        transparent = r.read_i32() == 1
        ink_effect = r.read_i32()
        ink_effect_param = r.read_u32()
        _antialiasing = r.read_i32() == 1
        _oi_flags = r.read_u32()
        _icon_type = r.read_i32()
        _icon_handle = r.read_u32()

        _obj_chunks = _read_chunk_loop(
            r, KNOWN_MFA_OBJECT_CHUNKS, f"MFAObject({handle})", frame_warnings, max_offset
        )

        type_name = self._resolve_object_type_name(obj_type)
        obstacle_type: str | None = None
        collision_type: str | None = None
        images: list[int] = []
        animations: dict[int, dict[str, Any]] | None = None
        qualifiers: list[int] = []
        obj_flags = 0
        new_obj_flags = 0
        fade_in: dict[str, Any] | None = None
        fade_out: dict[str, Any] | None = None
        extra: dict[str, Any] = {}

        if obj_type == 0:  # Quick Backdrop
            obs = r.read_u32()
            col = r.read_u32()
            qb_w = r.read_i32()
            qb_h = r.read_i32()
            shape = r.read_i32()
            border_size = r.read_i32()
            border_color = r.read_color()
            fill_type = r.read_i32()
            color1 = r.read_color()
            color2 = r.read_color()
            qb_flags = r.read_u32()
            img_handle = r.read_u32()
            obstacle_type = OBSTACLE_TYPE_NAMES.get(obs, f"unknown_{obs}")
            collision_type = COLLISION_TYPE_NAMES.get(col, f"unknown_{col}")
            # FillType == 3 in CCN or 0 in MFA? Wait: let's record img_handle if present in ImageBank.
            if img_handle in self.images:
                images.append(img_handle)
            extra = {
                "width": qb_w,
                "height": qb_h,
                "shape": shape,
                "border_size": border_size,
                "border_color": border_color,
                "fill_type": fill_type,
                "color1": color1,
                "color2": color2,
                "quick_bkd_flags": qb_flags,
                "raw_image_handle": img_handle,
            }
        elif obj_type == 1:  # Backdrop
            obs = r.read_u32()
            col = r.read_u32()
            img_handle = r.read_u32()
            obstacle_type = OBSTACLE_TYPE_NAMES.get(obs, f"unknown_{obs}")
            collision_type = COLLISION_TYPE_NAMES.get(col, f"unknown_{col}")
            if img_handle in self.images:
                images.append(img_handle)
            extra = {"raw_image_handle": img_handle}
        else:
            common = self._read_common_loader_header(r)
            qualifiers = common["qualifiers"]
            obj_flags = common["object_flags"]
            new_obj_flags = common["new_object_flags"]
            fade_in = common["fade_in"]
            fade_out = common["fade_out"]
            extra["alterable_values"] = common["alterable_values"]
            extra["alterable_strings"] = common["alterable_strings"]
            extra["movements"] = common["movements"]
            extra["behaviors"] = common["behaviors"]

            if obj_type == 2:  # Active
                animations, images = self._read_active_animations(r)
            elif obj_type == 3:  # String
                sw = r.read_i32()
                sh = r.read_i32()
                sfont = r.read_i32()
                scolor = r.read_color()
                sflags = r.read_u32()
                srelief = r.read_i32() == 1
                para_count = r.read_u32()
                paragraphs: list[str] = []
                for _ in range(para_count):
                    ptext = r.read_auto_string()
                    _pflags = r.read_u32()
                    paragraphs.append(ptext)
                extra.update(
                    {
                        "width": sw,
                        "height": sh,
                        "font": sfont,
                        "color": scolor,
                        "string_flags": sflags,
                        "relief": srelief,
                        "paragraphs": paragraphs,
                    }
                )
            elif obj_type == 4:  # Question & Answer
                qw = r.read_i32()
                qh = r.read_i32()
                _qfont = r.read_i32()
                _qcolor = r.read_color()
                r.skip(4)
                _qrelief = r.read_i32()
                r.skip(4)
                qtext = r.read_auto_string()
                _qflags = r.read_u32()
                _afont = r.read_i32()
                _acolor = r.read_color()
                r.skip(4)
                _arelief = r.read_i32()
                acount = r.read_i32()
                answers = []
                for _ in range(acount):
                    atext = r.read_auto_string()
                    _aflags = r.read_u32()
                    answers.append(atext)
                extra.update({"width": qw, "height": qh, "question": qtext, "answers": answers})
            elif obj_type in (5, 6):  # Score / Lives
                player = r.read_i32()
                icnt = r.read_i32()
                imgs = list(struct.unpack(f"<{icnt}I", r.read_bytes(icnt * 4))) if icnt else []
                use_text = r.read_i32() != 0
                color = r.read_color()
                font = r.read_i32()
                cw = r.read_i32()
                ch = r.read_i32()
                images = [h for h in imgs if h in self.images]
                extra.update(
                    {
                        "player": player,
                        "use_text": use_text,
                        "color": color,
                        "font": font,
                        "width": cw,
                        "height": ch,
                    }
                )
            elif obj_type == 7:  # Counter
                val = r.read_i32()
                vmin = r.read_i32()
                vmax = r.read_i32()
                disp_type = r.read_u32()
                fill_type = r.read_i32()
                c1 = r.read_color()
                c2 = r.read_color()
                vgrad = r.read_i32() != 0
                bdir = r.read_i32()
                cw = r.read_i32()
                ch = r.read_i32()
                icnt = r.read_u32()
                imgs = list(struct.unpack(f"<{icnt}I", r.read_bytes(icnt * 4))) if icnt else []
                font = r.read_u32()
                images = [h for h in imgs if h in self.images]
                extra.update(
                    {
                        "value": val,
                        "min": vmin,
                        "max": vmax,
                        "display_type": disp_type,
                        "fill_type": fill_type,
                        "color1": c1,
                        "color2": c2,
                        "vertical_gradient": vgrad,
                        "bar_direction": bdir,
                        "width": cw,
                        "height": ch,
                        "font": font,
                    }
                )
            elif obj_type == 8:  # Formatted Text
                fw = r.read_i32()
                fh = r.read_i32()
                fflags = r.read_u32()
                fcolor = r.read_color()
                flen = r.read_i32()
                fdata = r.read_ascii(flen)
                extra.update(
                    {
                        "width": fw,
                        "height": fh,
                        "ft_flags": fflags,
                        "color": fcolor,
                        "text": fdata,
                    }
                )
            elif obj_type == 9:  # Sub-Application
                sname = r.read_auto_string()
                sw = r.read_i32()
                sh = r.read_i32()
                sflags = r.read_u32()
                start_frame = None
                if sflags & (1 << 14):  # Internal
                    start_frame = r.read_i32()
                r.skip(4)
                extra.update(
                    {
                        "subapp_name": sname,
                        "width": sw,
                        "height": sh,
                        "subapp_flags": sflags,
                        "start_frame": start_frame,
                    }
                )
            else:  # Extension (inherits MFAActive!)
                animations, images = self._read_active_animations(r)
                ext_type = r.read_i32()
                ext_name = ""
                ext_file = ""
                ext_magic = 0
                ext_subtype = ""
                if ext_type == -1:
                    ext_name = r.read_auto_string()
                    ext_file = r.read_auto_string()
                    ext_magic = r.read_u32()
                    ext_subtype = r.read_auto_string()
                real_size = r.read_u32()
                end_pos = r.tell() + real_size
                ext_data = b""
                if real_size >= 20:
                    data_size = r.read_i32()
                    r.skip(4)
                    ext_ver = r.read_i32()
                    ext_id = r.read_i32()
                    ext_priv = r.read_i32()
                    ext_data = r.read_bytes(max(0, min(data_size - 20, end_pos - r.tell())))
                    extra.update(
                        {
                            "extension_name": ext_name,
                            "extension_file": ext_file,
                            "extension_magic": ext_magic,
                            "extension_subtype": ext_subtype,
                            "extension_version": ext_ver,
                            "extension_id": ext_id,
                            "extension_private": ext_priv,
                            "extension_data_size": len(ext_data),
                            "extension_data_raw": ext_data,
                        }
                    )
                r.seek(end_pos)

        return ObjectItem(
            handle=handle,
            name=name,
            type_id=obj_type,
            type_name=type_name,
            obstacle_type=obstacle_type,
            collision_type=collision_type,
            images=images,
            animations=animations,
            qualifiers=qualifiers,
            object_flags=obj_flags,
            new_object_flags=new_obj_flags,
            ink_effect=ink_effect,
            ink_effect_param=ink_effect_param,
            transparent=transparent,
            fade_in=fade_in,
            fade_out=fade_out,
            extra=extra,
        )

    def _inspect_frame_events(self, r: BinaryStreamReader, max_offset: int) -> dict[str, Any]:
        """Inspect FrameEvents section header and sub-blocks without full event decoding."""
        start_offset = r.tell()
        if start_offset + 4 > max_offset:
            return {"present": False, "offset": start_offset}
        header_val = r.read_u32()
        version = header_val & 0xFFFF
        frame_type = (header_val >> 16) & 0xFFFF
        subchunks: list[dict[str, Any]] = []
        evts_bytes = 0
        evts_offset = None
        evob_count = 0
        rems_count = 0
        complete = False

        while r.tell() + 4 <= max_offset:
            tag_off = r.tell()
            tag = r.read_ascii(4)
            if tag == "!DNE":
                subchunks.append({"tag": tag, "offset": tag_off, "size": 0})
                complete = True
                break
            elif tag in ("Evts", "STVE"):
                sz = r.read_i32()
                evts_offset = tag_off
                evts_bytes = sz
                subchunks.append({"tag": tag, "offset": tag_off, "size": sz})
                r.skip(sz)
            elif tag in ("EvOb", "SJBO"):
                # Count + variable-size EventObject structs; we can scan for next known tag if not parsing full EventObject
                evob_count = r.read_i32()
                subchunks.append({"tag": tag, "offset": tag_off, "count": evob_count})
                # Stop structured scan here because EventObject entries are variable-length;
                # caller will still locate tail chunks if needed or know events exist.
                break
            elif tag in ("E2Ts", "TYAL"):
                sz = r.read_i32()
                subchunks.append({"tag": tag, "offset": tag_off, "size": sz})
                r.skip(sz)
            elif tag == "EvCs":
                subchunks.append({"tag": tag, "offset": tag_off, "size": 20})
                r.skip(20)
            elif tag == "EvTs":
                subchunks.append({"tag": tag, "offset": tag_off, "size": 22})
                r.skip(22)
            elif tag == "EvLs":
                subchunks.append({"tag": tag, "offset": tag_off, "size": 18})
                r.skip(18)
            else:
                subchunks.append({"tag": tag, "offset": tag_off, "unparsed": True})
                break

        return {
            "present": evts_bytes > 0 or bool(subchunks),
            "offset": start_offset,
            "header_raw": header_val,
            "version": version,
            "frame_type": frame_type,
            "evts_offset": evts_offset,
            "evts_bytes": evts_bytes,
            "evob_count": evob_count,
            "rems_count": rems_count,
            "subchunks": subchunks,
            "complete_scan": complete,
            "max_bytes_available": max_offset - start_offset,
        }

    def read_frame(self, frame_index: int) -> FrameData:
        """Parse a single frame by 0-based sequential index."""
        if frame_index < 0 or frame_index >= len(self.frame_offsets):
            raise IndexError(f"Frame index {frame_index} out of range (0..{len(self.frame_offsets) - 1})")

        r = self._get_reader()
        start_offset = self.frame_offsets[frame_index]
        max_offset = (
            self.frame_offsets[frame_index + 1]
            if frame_index + 1 < len(self.frame_offsets)
            else self.return_offset
        )
        r.seek(start_offset)

        handle = r.read_i32()
        name = r.read_auto_string()
        width = r.read_i32()
        height = r.read_i32()
        bg_color = r.read_color()[:3]
        flags = r.read_u32()
        _max_objects = r.read_i32()
        _password = r.read_auto_string()
        ibs_len = r.read_i32()
        r.skip(ibs_len)
        _ed_x = r.read_i32()
        _ed_y = r.read_i32()

        pal_entries = r.read_i32()
        r.skip(pal_entries * 4)
        _icon_handle = r.read_i32()
        _ed_layer = r.read_i32()

        layer_count = r.read_i32()
        layers: list[LayerInfo] = []
        for li in range(layer_count):
            lname = r.read_auto_string()
            lflags = r.read_u32()
            sx = r.read_f32()
            sy = r.read_f32()
            layers.append(LayerInfo(index=li, name=lname, flags=lflags, scroll_x=sx, scroll_y=sy))

        if r.read_u8() == 1:
            _read_transition(r)
        if r.read_u8() == 1:
            _read_transition(r)

        frame_warnings: list[dict[str, Any]] = []
        obj_count = r.read_i32()
        objects: dict[int, ObjectItem] = {}
        for _ in range(obj_count):
            obj = self._read_frame_object(r, frame_warnings, max_offset)
            objects[obj.handle] = obj

        # Folders
        folder_count = r.read_i32()
        for _ in range(folder_count):
            hdr = r.read_u8()
            r.skip(1)
            if hdr == 112:
                r.skip(1)
                hdr = r.read_u8()
            else:
                r.skip(2)
            if hdr == 4:
                _fname = r.read_auto_string()
                child_cnt = r.read_i32()
                r.skip(child_cnt * 4)
            else:
                r.skip(4)

        # Instances
        inst_count = r.read_i32()
        instances: list[InstanceInfo] = []
        for _ in range(inst_count):
            px, py, layer, ihandle, iflags, ival, ptype, oi_handle, phandle = struct.unpack(
                "<iiIIHhIII", r.read_bytes(32)
            )
            instances.append(
                InstanceInfo(
                    x=px,
                    y=py,
                    handle=oi_handle,
                    layer=layer,
                    instance_handle=ihandle,
                    flags=iflags,
                    instance_value=ival,
                    parent_type=ptype,
                    parent_handle=phandle,
                )
            )

        events_info = self._inspect_frame_events(r, max_offset)

        return FrameData(
            index=frame_index,
            handle=handle,
            name=name,
            width=width,
            height=height,
            background_color=bg_color,
            flags=flags,
            layers=layers,
            objects=objects,
            instances=instances,
            events_info=events_info,
            unknown_chunks=frame_warnings,
        )

    def read_frame_events(self, frame_index: int) -> FrameEventsData:
        """Decode FrameEvents (Evts + EvOb) for a single frame by 0-based index."""
        frame = self.read_frame(frame_index)
        ei = frame.events_info
        r = self._get_reader()
        max_offset = (
            self.frame_offsets[frame_index + 1]
            if frame_index + 1 < len(self.frame_offsets)
            else self.return_offset
        )
        warn_list: list[dict[str, Any]] = []
        evob: dict[int, EventObject] = {}
        evts_raw = b""
        version = 0
        frame_type = 0

        if ei.get("present") and ei.get("offset") is not None:
            r.seek(ei["offset"])
            if r.tell() + 4 <= max_offset:
                header_val = r.read_u32()
                version = header_val & 0xFFFF
                frame_type = (header_val >> 16) & 0xFFFF

            while r.tell() + 4 <= max_offset:
                tag_off = r.tell()
                tag = r.read_ascii(4)
                if tag == "!DNE":
                    break
                elif tag in ("Evts", "STVE"):
                    sz = r.read_i32()
                    if sz < 0 or r.tell() + sz > max_offset:
                        msg = f"Invalid Evts size={sz} in frame {frame_index} at offset=0x{tag_off:X}"
                        warnings.warn(msg, stacklevel=2)
                        warn_list.append({"scope": "FrameEvents", "tag": tag, "offset": tag_off, "size": sz})
                        break
                    evts_raw = r.read_bytes(sz)
                elif tag in ("EvOb", "SJBO"):
                    cnt = r.read_i32()
                    for _ in range(cnt):
                        ehandle = r.read_u32()
                        etype = r.read_u16()
                        otype = r.read_i16()
                        ename = r.read_auto_string()
                        etname = r.read_auto_string()
                        eflags = r.read_u16()
                        if etype == 1:
                            item_h = r.read_i32()
                            inst_h = r.read_i32()
                            evob[ehandle] = EventObject(
                                handle=ehandle,
                                event_type=etype,
                                object_type=otype,
                                name=ename,
                                type_name=etname,
                                flags=eflags,
                                item_handle=item_h,
                                instance_handle=inst_h,
                            )
                        elif etype in (2, 3):
                            sys_q = r.read_u16()
                            evob[ehandle] = EventObject(
                                handle=ehandle,
                                event_type=etype,
                                object_type=otype,
                                name=ename,
                                type_name=etname,
                                flags=eflags,
                                system_qualifier=sys_q,
                            )
                        else:
                            msg = (
                                f"Unknown EvOb event_type={etype} in frame {frame_index} "
                                f"at offset=0x{r.tell():X}, stopping EvOb"
                            )
                            warnings.warn(msg, stacklevel=2)
                            warn_list.append({"scope": "EvOb", "event_type": etype, "offset": r.tell()})
                            break
                elif tag == "EvEd":
                    r.skip(6)
                elif tag == "EvTs":
                    r.skip(22)
                elif tag == "EvLs":
                    r.skip(18)
                elif tag == "EvCs":
                    r.skip(20)
                elif tag in ("E2Ts", "TYAL"):
                    sz = r.read_i32()
                    r.skip(sz)
                else:
                    msg = f"Unknown FrameEvents tag={tag!r} in frame {frame_index} at offset=0x{tag_off:X}, skipped"
                    warnings.warn(msg, stacklevel=2)
                    warn_list.append({"scope": "FrameEvents", "tag": tag, "offset": tag_off})
                    break

        events = (
            decode_evts_block(evts_raw, evob, self.global_values, frame.objects, warn_list)
            if evts_raw
            else []
        )
        return FrameEventsData(
            frame_index=frame.index,
            frame_name=frame.name,
            version=version,
            frame_type=frame_type,
            evob=evob,
            events=events,
            warnings=warn_list,
        )

    def get_image_info(self, handle: int) -> ImageEntry:
        if handle not in self.images:
            raise KeyError(f"Image handle {handle} not found in ImageBank")
        return self.images[handle]

    def decode_image(self, handle: int) -> Image.Image:
        """Decode a single image handle from the MFA ImageBank to a PIL RGBA Image."""
        entry = self.get_image_info(handle)
        r = self._get_reader()
        r.seek(entry.payload_offset)
        payload = r.read_bytes(entry.payload_size)
        return decode_image_payload(entry, payload, self.image_palette)

    def build_frame_layout(self, frame_index: int) -> dict[str, Any]:
        """Build the Task 4 JSON-serializable layout dictionary for a frame."""
        frame = self.read_frame(frame_index)
        objects_dict: dict[str, Any] = {}
        for h in sorted(frame.objects.keys()):
            objects_dict[str(h)] = frame.objects[h].to_layout_dict()
        return {
            "source": {
                "mfa": self.path.name,
                "frame_index": frame.index,
                "reader": "tools/fusion/mfa_reader.py",
            },
            "frame": {
                "name": frame.name,
                "width": frame.width,
                "height": frame.height,
                "background_color": frame.background_color,
            },
            "layers": [layer.to_dict() for layer in frame.layers],
            "objects": objects_dict,
            "instances": [inst.to_layout_dict() for inst in frame.instances],
        }


def open_mfa(path: str | Path) -> MFAReader:
    return MFAReader(path)


def read_app_header(path: str | Path) -> dict[str, Any]:
    with MFAReader(path) as mfa:
        return dict(mfa.header)


def list_frames(path: str | Path) -> list[dict[str, Any]]:
    with MFAReader(path) as mfa:
        return mfa.get_frame_summaries()


def read_frame_layout(path: str | Path, frame_index: int) -> dict[str, Any]:
    with MFAReader(path) as mfa:
        return mfa.build_frame_layout(frame_index)


def export_image(path: str | Path, handle: int, out_path: str | Path) -> ImageEntry:
    with MFAReader(path) as mfa:
        entry = mfa.get_image_info(handle)
        img = mfa.decode_image(handle)
        out = Path(out_path)
        out.parent.mkdir(parents=True, exist_ok=True)
        img.save(out, format="PNG")
        return entry


def _cmd_resumen(args: argparse.Namespace) -> int:
    with MFAReader(args.mfa) as mfa:
        h = mfa.header
        print(f"File: {mfa.path.name}")
        print(f"Magic: {h['magic']} | Product: {h['product_version']} | Build: {h['product_build']}")
        print(f"App Name: {h['name']}")
        print(f"Author: {h['author']!r}")
        print(f"Copyright: {h['copyright']!r}")
        print(f"Version: {h['version']!r}")
        print(f"Window: {h['window_width']}x{h['window_height']}")
        print(f"Framerate: {h['framerate']} fps")
        print(f"Frames: {h['frame_count']}")
        print(
            f"Banks: images={h['image_count']}, fonts={h['font_count']}, "
            f"sounds={h['sound_count']}, music={h['music_count']}"
        )
        print(f"Extensions ({len(h['extensions'])}):")
        for ext in h["extensions"]:
            print(f"  [{ext['handle']:02d}] {ext['filename']} (name={ext['name']!r}, subtype={ext['subtype']!r})")
    return 0


def _cmd_frames(args: argparse.Namespace) -> int:
    with MFAReader(args.mfa) as mfa:
        for f in mfa.get_frame_summaries():
            print(
                f"[{f['index']:02d}] (handle={f['handle']:02d}) {f['name']!r} "
                f"{f['width']}x{f['height']} bg={f['background_color']} layers={len(f['layers'])}"
            )
    return 0


def _cmd_frame(args: argparse.Namespace) -> int:
    with MFAReader(args.mfa) as mfa:
        layout = mfa.build_frame_layout(args.frame_index)
    text = json.dumps(layout, ensure_ascii=False, indent=2) + "\n"
    if args.out:
        out = Path(args.out)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8", newline="\n")
    else:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        sys.stdout.write(text)
    return 0


def _cmd_imagen(args: argparse.Namespace) -> int:
    entry = export_image(args.mfa, args.handle, args.output)
    print(
        f"Exported handle={entry.handle} ({entry.width}x{entry.height}, "
        f"hotspot=({entry.hotspot_x},{entry.hotspot_y}), "
        f"action=({entry.action_x},{entry.action_y})) -> {args.output}"
    )
    return 0


def _format_event_param(p: EventParameter) -> str:
    if p.kind in ("expression", "comparison"):
        v = p.value
        prefix = f"{v['comparison_op']} " if p.kind == "comparison" else ""
        if v["constant_value"] is not None:
            return f"{prefix}{v['constant_value']!r}"
        return f"{prefix}{v['text']}"
    if p.kind == "global_value":
        return f"GlobalVal({p.value['index']}:{p.value['label']})"
    if p.kind == "alterable_value":
        return f"AltVal({p.value['index']}:{p.value['label']})"
    if p.kind == "object":
        return f"Obj({p.value['object_name']!r})"
    if p.kind == "position":
        return f"Pos(x={p.value['x']}, y={p.value['y']})"
    if p.kind == "create":
        return f"Create({p.value['create_object_name']!r} at {p.value['x']},{p.value['y']})"
    if p.kind == "group":
        return f"Group({p.value['id']}: {p.value['name']!r})"
    if p.kind == "sample":
        return f"Sample({p.value['name']!r})"
    return f"{p.kind}({p.value!r})"


def _event_touches_object(ev: EventEntry, target_lower: str) -> bool:
    for clause in (*ev.conditions, *ev.actions):
        if target_lower in clause.object_name.lower():
            return True
        for p in clause.params:
            if p.kind == "object" and target_lower in str(p.value.get("object_name", "")).lower():
                return True
            if p.kind == "create" and target_lower in str(p.value.get("create_object_name", "")).lower():
                return True
            if p.kind == "shoot" and target_lower in str(p.value.get("shoot_object_name", "")).lower():
                return True
            if p.kind in ("expression", "comparison"):
                for tok in p.value.get("tokens", ()):
                    if target_lower in str(tok.get("object_name", "")).lower():
                        return True
    return False


def _cmd_eventos(args: argparse.Namespace) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    with MFAReader(args.mfa) as mfa:
        fe = mfa.read_frame_events(args.frame_index)
    target = args.objeto.lower() if args.objeto else None
    matched = [ev for ev in fe.events if target is None or _event_touches_object(ev, target)]
    print(
        f"Frame [{fe.frame_index:02d}] {fe.frame_name!r}: "
        f"{len(matched)}/{len(fe.events)} events (evob={len(fe.evob)}, warnings={len(fe.warnings)})"
    )
    for ev in matched:
        grp = f"G{ev.group_id}" if ev.group_id is not None else "G-"
        if ev.group_name:
            grp += f"({ev.group_name})"
        print(f"Event #{ev.index} [{grp}]")
        for c in ev.conditions:
            pstr = ", ".join(_format_event_param(p) for p in c.params)
            neg = "!" if (c.other_flags & 0x01) else ""  # EVFLAG2_NOT vive en otherFlags (AUD-A17)
            print(f"  C: {neg}{c.object_name} (ot={c.object_type}, code={c.code}) [{pstr}]")
        for a in ev.actions:
            pstr = ", ".join(_format_event_param(p) for p in a.params)
            print(f"  A: {a.object_name} (ot={a.object_type}, code={a.code}) [{pstr}]")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Clickteam Fusion 2.5 (.mfa) read-only inspector")
    sub = parser.add_subparsers(dest="command", required=True)

    p_res = sub.add_parser("resumen", help="Show application header summary")
    p_res.add_argument("mfa", type=Path, help="Path to .mfa file")
    p_res.set_defaults(func=_cmd_resumen)

    p_frs = sub.add_parser("frames", help="List all frames")
    p_frs.add_argument("mfa", type=Path, help="Path to .mfa file")
    p_frs.set_defaults(func=_cmd_frames)

    p_fr = sub.add_parser("frame", help="Dump frame layout JSON")
    p_fr.add_argument("mfa", type=Path, help="Path to .mfa file")
    p_fr.add_argument("frame_index", type=int, help="0-based frame index")
    p_fr.add_argument("--out", type=Path, default=None, help="Output JSON path (default: stdout)")
    p_fr.set_defaults(func=_cmd_frame)

    p_img = sub.add_parser("imagen", help="Decode an image handle to RGBA PNG")
    p_img.add_argument("mfa", type=Path, help="Path to .mfa file")
    p_img.add_argument("handle", type=int, help="Image handle in ImageBank")
    p_img.add_argument("output", type=Path, help="Output PNG path")
    p_img.set_defaults(func=_cmd_imagen)

    p_evt = sub.add_parser("eventos", help="Decode and list FrameEvents for a frame")
    p_evt.add_argument("mfa", type=Path, help="Path to .mfa file")
    p_evt.add_argument("frame_index", type=int, help="0-based frame index")
    p_evt.add_argument("--objeto", type=str, default=None, help="Filter events touching this object name")
    p_evt.set_defaults(func=_cmd_eventos)

    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
