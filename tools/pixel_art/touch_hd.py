#!/usr/bin/env python3
"""Genera los controles tactiles en alta definicion (A208).

Rehace las piezas de port/assets/ui/tactil con las formulas lisas del boceto
.scratch/controles_hd/controles_v2.py, sin numpy: solo Pillow y la biblioteca
estandar. Cada pieza se dibuja a SUPERMUESTREO px por unidad logica y se
duplica con LANCZOS (alfa premultiplicado) hasta ESCALA, con MARGEN px logicos
(MARGEN * ESCALA reales) de margen transparente por lado.

Salida en el directorio indicado (por defecto port/assets/ui/tactil_hd):
  palanca_base.png, palanca_perilla.png, las cuatro palanca_flecha_*.png,
  salto[_pulsado].png, super[_pulsado].png, cambio[_pulsado].png,
  vacio[_pulsado].png, pausa.png y piezas.json con nombre, medida logica,
  escala y margen de cada pieza.

Uso:
  python -I -B tools/pixel_art/touch_hd.py [carpeta-salida]
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

from PIL import Image, ImageChops, ImageDraw, ImageMath

RGB = Tuple[int, int, int]

ESCALA = 8
MARGEN = 4
SUPERMUESTREO = 4

REPO_ROOT = Path(__file__).resolve().parents[2]
SALIDA_POR_DEFECTO = REPO_ROOT / "port" / "assets" / "ui" / "tactil_hd"

# nombre, medida logica del contenido (la misma que port/assets/ui/tactil).
PIEZAS: Tuple[Tuple[str, Tuple[int, int]], ...] = (
    ("palanca_base", (64, 64)),
    ("palanca_perilla", (40, 40)),
    ("palanca_flecha_arriba", (64, 64)),
    ("palanca_flecha_abajo", (64, 64)),
    ("palanca_flecha_izquierda", (64, 64)),
    ("palanca_flecha_derecha", (64, 64)),
    ("salto", (48, 48)),
    ("salto_pulsado", (48, 48)),
    ("super", (32, 32)),
    ("super_pulsado", (32, 32)),
    ("cambio", (32, 32)),
    ("cambio_pulsado", (32, 32)),
    ("vacio", (32, 32)),
    ("vacio_pulsado", (32, 32)),
    ("pausa", (14, 15)),
)

_LADOS_FLECHA: Dict[str, int] = {"arriba": 0, "derecha": 1, "abajo": 2, "izquierda": 3}

# icono, pulsado
_BOTONES: Dict[str, Tuple[Optional[str], bool]] = {
    "salto": ("A", False),
    "salto_pulsado": ("A", True),
    "super": ("S", False),
    "super_pulsado": ("S", True),
    "cambio": ("O", False),
    "cambio_pulsado": ("O", True),
    "vacio": (None, False),
    "vacio_pulsado": (None, True),
}


# --- utilidades escalares (equivalentes a las de controles_v2.py) --------------


def _rgb(valor: str) -> RGB:
    return (int(valor[0:2], 16), int(valor[2:4], 16), int(valor[4:6], 16))


def _paradas(*pares: Tuple[float, str]) -> Tuple[Tuple[float, RGB], ...]:
    return tuple((valor, _rgb(color)) for valor, color in pares)


def _limitar(valor: float, minimo: float, maximo: float) -> float:
    if valor < minimo:
        return minimo
    if valor > maximo:
        return maximo
    return valor


def _suave(a: float, b: float, x: float) -> float:
    t = _limitar((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _mezcla(a: RGB, b: RGB, t: float) -> RGB:
    return (
        a[0] * (1.0 - t) + b[0] * t,
        a[1] * (1.0 - t) + b[1] * t,
        a[2] * (1.0 - t) + b[2] * t,
    )


def _lumb(valor: float, paradas: Sequence[Tuple[float, RGB]]) -> RGB:
    r, g, b = paradas[0][1]
    for (a, color_a), (siguiente, color_b) in zip(paradas, paradas[1:]):
        if valor >= a:
            t = _suave(a, siguiente, valor)
            r = color_a[0] * (1.0 - t) + color_b[0] * t
            g = color_a[1] * (1.0 - t) + color_b[1] * t
            b = color_a[2] * (1.0 - t) + color_b[2] * t
    return (r, g, b)


def _escala_color(color: RGB, factor: float) -> RGB:
    return (color[0] * factor, color[1] * factor, color[2] * factor)


def _cuadrado(valor: float) -> float:
    return valor * valor


def _cob(distancia: float, k: int) -> float:
    return _limitar(0.5 - distancia * k, 0.0, 1.0)


def _byte(valor: float) -> int:
    n = int(round(valor))
    if n < 0:
        return 0
    if n > 255:
        return 255
    return n


# --- paletas fijas del boceto ------------------------------------------------


PARADAS_BASE_EXTERIOR = _paradas(
    (-1.0, "1c1c1c"), (-0.15, "242424"), (0.15, "505050"), (0.55, "707070"), (1.0, "8c8c8c")
)
PARADAS_BASE_INTERIOR = _paradas((-1.0, "000000"), (-0.1, "060606"), (0.35, "303030"), (1.0, "484848"))
PARADAS_BASE_PLANO = _paradas((-1.0, "1b1b1b"), (1.0, "101010"))
PARADAS_FLECHA = _paradas((-1.0, "f0a000"), (0.0, "f8d000"), (1.0, "f8f020"))

PARADAS_PERILLA = _paradas(
    (-1.0, "1a1a1a"), (-0.1, "262626"), (0.25, "4a4a4a"), (0.6, "808080"), (1.0, "a8a8a8")
)
PARADAS_PERILLA_CARA = _paradas((-1.0, "484848"), (0.2, "404040"), (1.0, "3a3a3a"))

PARADAS_BOTON = _paradas(
    (-1.0, "241c24"),
    (-0.05, "2a222b"),
    (0.2, "484868"),
    (0.5, "5c76a0"),
    (0.72, "9098bc"),
    (1.0, "b4b4d2"),
)
PARADAS_BOTON_CARA = _paradas((-1.0, "403749"), (0.1, "383040"), (1.0, "332b3b"))
PARADAS_BOTON_PULSADO = _paradas((-1.0, "3c3444"), (0.4, "342c3c"), (1.0, "221b24"))
PARADAS_AMARILLO = _paradas((-1.0, "f0a000"), (0.0, "f8d000"), (1.0, "f8f020"))

PARADAS_PAUSA = _paradas(
    (-1.0, "241c24"), (-0.72, "484868"), (-0.6, "383040"), (0.4, "484868"), (0.75, "587090"), (1.0, "b4b4d2")
)
PARADAS_PAUSA_BOTON = _paradas((-1.0, "e89008"), (-0.1, "f8c800"), (0.6, "f8f020"), (1.0, "ffffff"))


# --- lienzo de flotantes -----------------------------------------------------


class _Lienzo:
    """Imita la clase C del boceto: acumula color y alfa como flotantes."""

    def __init__(self, ancho_logico: float, alto_logico: float, k: int) -> None:
        self.k = k
        self.mx = ancho_logico / 2.0 + MARGEN
        self.my = alto_logico / 2.0 + MARGEN
        self.w = int(round(2.0 * self.mx * k))
        self.h = int(round(2.0 * self.my * k))
        columnas = [((x + 0.5) / k) - self.mx for x in range(self.w)]
        X: List[float] = []
        Y: List[float] = []
        for y in range(self.h):
            Y.extend([((y + 0.5) / k) - self.my] * self.w)
            X.extend(columnas)
        self.X = X
        self.Y = Y
        self.d = [math.hypot(x, y) for x, y in zip(X, Y)]
        n = self.w * self.h
        self.r = [0.0] * n
        self.g = [0.0] * n
        self.b = [0.0] * n
        self.a = [0.0] * n

    def pon(self, color, mascara: Sequence[float]) -> None:
        """Compone ``color`` (RGB o lista por pixel) con la cobertura ``mascara``."""
        r, g, b, a = self.r, self.g, self.b, self.a
        if isinstance(color, tuple):
            cr, cg, cb = color
            for i, m in enumerate(mascara):
                if m <= 0.0:
                    continue
                ai = a[i]
                inv = ai * (1.0 - m)
                na = m + inv
                if na < 1e-6:
                    na = 1e-6
                r[i] = (cr * m + r[i] * inv) / na
                g[i] = (cg * m + g[i] * inv) / na
                b[i] = (cb * m + b[i] * inv) / na
                a[i] = na
        else:
            for i, m in enumerate(mascara):
                if m <= 0.0:
                    continue
                ai = a[i]
                inv = ai * (1.0 - m)
                na = m + inv
                if na < 1e-6:
                    na = 1e-6
                cr, cg, cb = color[i]
                r[i] = (cr * m + r[i] * inv) / na
                g[i] = (cg * m + g[i] * inv) / na
                b[i] = (cb * m + b[i] * inv) / na
                a[i] = na

    def imagen(self) -> Image.Image:
        datos = bytearray(self.w * self.h * 4)
        for i in range(len(self.a)):
            j = i * 4
            datos[j] = _byte(self.r[i])
            datos[j + 1] = _byte(self.g[i])
            datos[j + 2] = _byte(self.b[i])
            datos[j + 3] = _byte(self.a[i] * 255.0)
        return Image.frombytes("RGBA", (self.w, self.h), bytes(datos))


# --- dibujo de las piezas ----------------------------------------------------


def _flecha(L: _Lienzo, encendida: bool = False) -> None:
    """Flecha que mira hacia arriba (i = 0 del boceto) centrada en el aro."""
    u = [-y - 29.35 for y in L.Y]
    v = [abs(x) for x in L.X]
    d = [max((uu - 1.75) * 0.72 + vv * 0.69, -uu - 1.65) for uu, vv in zip(u, v)]
    k = L.k
    if encendida:
        brillo = [_cuadrado(_limitar(1.0 - max(dd, 0.0) / 3.0, 0.0, 1.0)) * 0.5 for dd in d]
        L.pon((0xF8, 0xC0, 0x10), brillo)
    L.pon((0x10, 0x10, 0x14), [_cob(dd - 0.75, k) for dd in d])
    if encendida:
        color = [_lumb(uu / 1.7, PARADAS_FLECHA) for uu in u]
    else:
        color = (0xB4, 0xB4, 0xD2)
    L.pon(color, [_cob(dd, k) for dd in d])


def _flecha_imagen(i: int, encendida: bool, k: int, medida: int = 64) -> Image.Image:
    """Pieza de la flecha del lado ``i`` (0 arriba, 1 derecha, 2 abajo, 3 izquierda)."""
    L = _Lienzo(medida, medida, k)
    _flecha(L, encendida)
    img = L.imagen()
    if i % 4:
        img = img.rotate(-90 * (i % 4))
    return img


def _base(k: int, radio: int = 32) -> Image.Image:
    L = _Lienzo(radio * 2, radio * 2, k)
    kk = L.k
    lz = [-y / max(dd, 0.01) for y, dd in zip(L.Y, L.d)]
    exterior = [_lumb(valor, PARADAS_BASE_EXTERIOR) for valor in lz]
    interior = [_lumb(valor, PARADAS_BASE_INTERIOR) for valor in lz]
    t = [radio - dd for dd in L.d]
    col = [_mezcla(e, i, _suave(2.6, 3.6, tt)) for e, i, tt in zip(exterior, interior, t)]
    col = [_mezcla((0x0A, 0x0A, 0x0A), c, _suave(0.0, 0.9, tt)) for c, tt in zip(col, t)]
    L.pon(col, [_cob(dd - radio, kk) for dd in L.d])
    plano = [_lumb(-y / 27.0, PARADAS_BASE_PLANO) for y in L.Y]
    plano = [
        _escala_color(ff, 1.0 - 0.55 * _suave(-6.0, 0.0, dd - 26.8) * _suave(-0.2, 0.9, zz))
        for ff, dd, zz in zip(plano, L.d, lz)
    ]
    L.pon(plano, [_cob(dd - 26.8, kk) for dd in L.d])
    img = L.imagen()
    capa = _flecha_imagen(0, False, k, radio * 2)
    for i in range(4):
        img.alpha_composite(capa if i == 0 else capa.rotate(-90 * i))
    return img


def _perilla(k: int, radio: int = 20) -> Image.Image:
    L = _Lienzo(radio * 2, radio * 2, k)
    kk = L.k
    lz = [-y / max(dd, 0.01) for y, dd in zip(L.Y, L.d)]
    t = [radio - dd for dd in L.d]
    col = [_lumb(valor, PARADAS_PERILLA) for valor in lz]
    col = [_mezcla((0x10, 0x10, 0x10), c, _suave(0.0, 0.8, tt)) for c, tt in zip(col, t)]
    L.pon(col, [_cob(dd - radio, kk) for dd in L.d])
    r = [math.hypot(x, y + 0.3) - 16.1 for x, y in zip(L.X, L.Y)]
    cara = [_lumb(-y / 16.0, PARADAS_PERILLA_CARA) for y in L.Y]
    L.pon((0x30, 0x30, 0x30), [_cob(rr - 0.5, kk) for rr in r])
    L.pon(cara, [_cob(rr, kk) for rr in r])
    return L.imagen()


def _icono(L: _Lienzo, nombre: str, esc: float, oy: float = 0.0) -> None:
    """Letra A/S/O dibujada a 4x y bajada al lienzo, como en el boceto."""
    S = 4
    ancho, alto = L.w * S, L.h * S
    k = L.k * S
    mascara_im = Image.new("L", (ancho, alto), 0)
    dibujo = ImageDraw.Draw(mascara_im)

    def T(x: float, y: float) -> Tuple[float, float]:
        return ((x * esc + L.mx) * k, (y * esc + oy + L.my) * k)

    if nombre == "A":
        dibujo.polygon(
            [T(*p) for p in ((-7, 3.2), (-2.4, -3.9), (2.4, -3.9), (7, 3.2), (3.3, 3.2), (2.4, 1.7), (-2.4, 1.7), (-3.3, 3.2))],
            fill=255,
        )
        dibujo.polygon([T(*p) for p in ((-1.6, 0.1), (0, -2.2), (1.6, 0.1))], fill=0)
    elif nombre == "S":
        dibujo.polygon(
            [
                T(*p)
                for p in (
                    (-3.6, -4.6), (4.7, -4.6), (4.7, -2.3), (-1.9, -2.3), (-1.9, -1.1), (3.6, -1.1),
                    (4.7, 0), (4.7, 3.5), (3.6, 4.6), (-4.7, 4.6), (-4.7, 2.3), (2, 2.3), (2, 1.1),
                    (-3.6, 1.1), (-4.7, 0), (-4.7, -3.5),
                )
            ],
            fill=255,
        )
    elif nombre == "O":
        for giro in (0, 180):
            r = 4.7
            x0, y0 = T(-r, -r)
            x1, y1 = T(r, r)
            dibujo.arc((x0, y0, x1, y1), giro + 200, giro + 318, fill=255, width=int(2.1 * esc * k))
            a = math.radians(giro + 318)
            cx, cy = (r - 1.05) * math.cos(a), (r - 1.05) * math.sin(a)
            tx, ty = -math.sin(a), math.cos(a)
            nx, ny = math.cos(a), math.sin(a)
            dibujo.polygon(
                [T(cx + nx * 2.7, cy + ny * 2.7), T(cx - nx * 2.7, cy - ny * 2.7), T(cx + tx * 3.6, cy + ty * 3.6)],
                fill=255,
            )

    mascara = mascara_im.resize((L.w, L.h), Image.Resampling.LANCZOS)
    q = max(1, int(round(0.75 * L.k)))
    abajo = Image.new("L", mascara.size, 0)
    abajo.paste(mascara, (0, q))
    arriba = Image.new("L", mascara.size, 0)
    arriba.paste(mascara, (0, -q))
    m = [valor / 255.0 for valor in mascara.tobytes()]
    ab = [valor / 255.0 for valor in abajo.tobytes()]
    ar = [valor / 255.0 for valor in arriba.tobytes()]
    L.pon((0x24, 0x1C, 0x28), m)
    L.pon((0x1C, 0x15, 0x1D), [_limitar(mm - aa, 0.0, 1.0) * 0.95 for mm, aa in zip(m, ab)])
    L.pon((0x6C, 0x86, 0xAC), [_limitar(mm - aa, 0.0, 1.0) * 0.95 for mm, aa in zip(m, ar)])


def _boton(k: int, radio: int, ico: Optional[str] = None, pulsado: bool = False) -> Image.Image:
    L = _Lienzo(radio * 2, radio * 2, k)
    kk = L.k
    lz = [-y / max(dd, 0.01) for y, dd in zip(L.Y, L.d)]
    t = [radio - dd for dd in L.d]
    e = radio / 24.0
    col = [_lumb(valor, PARADAS_BOTON) for valor in lz]
    col = [_mezcla((0x1A, 0x14, 0x1B), c, _suave(0.0, 0.9 * e, tt)) for c, tt in zip(col, t)]
    L.pon(col, [_cob(dd - radio, kk) for dd in L.d])
    if not pulsado:
        r = [math.hypot(x, y + 0.3 * e) - radio * 0.82 for x, y in zip(L.X, L.Y)]
        L.pon(
            (0x3C, 0x3A, 0x55),
            [_cob(rr - 0.55 * e, kk) * _suave(-0.5, 0.4, zz) for rr, zz in zip(r, lz)],
        )
        cara = [_lumb(-y / (radio * 0.8), PARADAS_BOTON_CARA) for y in L.Y]
        L.pon(cara, [_cob(rr, kk) for rr in r])
        if ico:
            _icono(L, ico, e if ico == "A" else e * 1.45)
    else:
        y0 = 1.1 * e
        r0 = [math.hypot(x, y - y0) for x, y in zip(L.X, L.Y)]
        anillo = radio * 0.60
        L.pon((0x2A, 0x22, 0x2B), [1.0 - _suave(anillo, radio * 0.80, rr) for rr in r0])
        brillo = [_cuadrado(_limitar(1.0 - abs(rr - anillo) / (3.2 * e), 0.0, 1.0)) * 0.4 for rr in r0]
        L.pon((0xF8, 0xC0, 0x10), brillo)
        cara = [_lumb(-(y - y0) / anillo, PARADAS_BOTON_PULSADO) for y in L.Y]
        L.pon(cara, [_cob(rr - anillo, kk) for rr in r0])
        rl = [-(y - y0) / max(rr, 0.01) for y, rr in zip(L.Y, r0)]
        L.pon(
            [_lumb(valor, PARADAS_AMARILLO) for valor in rl],
            [_cob(abs(rr - anillo) - 0.75 * e, kk) for rr in r0],
        )
        if ico:
            _icono(L, ico, (e if ico == "A" else e * 1.45) * 0.76, y0)
    return L.imagen()


def _pausa(k: int, ancho: int = 14, alto: int = 15) -> Image.Image:
    L = _Lienzo(ancho, alto, k)
    kk = L.k

    def caja(x: float, y: float, w: float, hh: float, r: float) -> List[float]:
        salida: List[float] = []
        for xx, yy in zip(L.X, L.Y):
            ex = abs(xx - x) - w + r
            ey = abs(yy - y) - hh + r
            px = ex if ex > 0.0 else 0.0
            py = ey if ey > 0.0 else 0.0
            mn = ex if ex > ey else ey
            if mn > 0.0:
                mn = 0.0
            salida.append(math.hypot(px, py) + mn - r)
        return salida

    v = [-y / 7.5 for y in L.Y]
    L.pon([_lumb(valor, PARADAS_PAUSA) for valor in v], [_cob(dd, kk) for dd in caja(0, 0, ancho / 2, alto / 2, 1.3)])
    L.pon((0x38, 0x30, 0x40), [_cob(dd, kk) for dd in caja(0, 0.1, 5.9, 6.2, 0.8)])
    for x in (-2.1, 2.1):
        L.pon((0x0C, 0x08, 0x0C), [_cob(dd, kk) for dd in caja(x + 0.7, 0.7, 1.1, 4, 0.3)])
        L.pon(
            [_lumb(-yy / 4.0, PARADAS_PAUSA_BOTON) for yy in L.Y],
            [_cob(dd, kk) for dd in caja(x, 0, 1.15, 4, 0.3)],
        )
    return L.imagen()


# --- escalado final ----------------------------------------------------------


def _desmultiplicar(premul: Image.Image, alfa: Image.Image) -> Image.Image:
    def expresion(args):
        return args["convert"](args["min"](args["c"] * 255 / args["max"](args["a"], 1), 255), "L")

    try:
        desmultiplicado = ImageMath.lambda_eval(expresion, c=premul, a=alfa)
    except AttributeError:  # Pillow viejo sin lambda_eval
        desmultiplicado = ImageMath.eval("convert(min(c*255/max(a,1),255), 'L')", c=premul, a=alfa)
    # Donde no hay alfa el color no se ve: a cero, no a 255.
    visible = alfa.point(lambda valor: 255 if valor else 0)
    return ImageChops.multiply(desmultiplicado, visible)


def _escalar(img: Image.Image, factor: int) -> Image.Image:
    """Amplia con LANCZOS en alfa premultiplicado para no oscurecer los bordes."""
    if factor == 1:
        return img
    destino = (img.width * factor, img.height * factor)
    rojo, verde, azul, alfa = img.split()
    alfa_grande = alfa.resize(destino, Image.Resampling.LANCZOS)
    canales = []
    for canal in (rojo, verde, azul):
        premultiplicado = ImageChops.multiply(canal, alfa)
        grande = premultiplicado.resize(destino, Image.Resampling.LANCZOS)
        canales.append(_desmultiplicar(grande, alfa_grande))
    return Image.merge("RGBA", (*canales, alfa_grande))


# --- piezas ------------------------------------------------------------------


def _render(nombre: str, medida: Tuple[int, int]) -> Image.Image:
    k = SUPERMUESTREO
    ancho, alto = medida
    if nombre == "palanca_base":
        return _base(k, ancho // 2)
    if nombre == "palanca_perilla":
        return _perilla(k, ancho // 2)
    if nombre.startswith("palanca_flecha_"):
        lado = nombre[len("palanca_flecha_"):]
        return _flecha_imagen(_LADOS_FLECHA[lado], True, k, ancho)
    if nombre == "pausa":
        return _pausa(k, ancho, alto)
    ico, pulsado = _BOTONES[nombre]
    return _boton(k, ancho // 2, ico, pulsado)


def render_all() -> Dict[str, Image.Image]:
    """Devuelve todas las piezas HD en memoria, sin escribir nada."""
    return {
        nombre: _escalar(_render(nombre, medida), ESCALA // SUPERMUESTREO)
        for nombre, medida in PIEZAS
    }


def generate_all(out_dir: Path = SALIDA_POR_DEFECTO) -> Dict[str, Image.Image]:
    """Genera los PNG y piezas.json en ``out_dir``; devuelve las imagenes."""
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    piezas = render_all()
    metadatos: Dict[str, Dict[str, object]] = {}
    for nombre, medida in PIEZAS:
        img = piezas[nombre]
        img.save(out_dir / f"{nombre}.png", format="PNG", optimize=False, compress_level=9)
        metadatos[nombre] = {
            "nombre": nombre,
            "archivo": f"{nombre}.png",
            "medida": [medida[0], medida[1]],
            "escala": ESCALA,
            "margen": MARGEN,
        }
    datos = {"schema_version": 1, "piezas": metadatos}
    (out_dir / "piezas.json").write_bytes(
        (json.dumps(datos, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    )
    return piezas


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Genera los controles tactiles HD (A208).")
    parser.add_argument(
        "out_dir",
        nargs="?",
        type=Path,
        default=SALIDA_POR_DEFECTO,
        help="Directorio de salida (por defecto port/assets/ui/tactil_hd).",
    )
    args = parser.parse_args(argv)

    piezas = generate_all(args.out_dir)
    for nombre, img in piezas.items():
        print(f"{nombre:24s} {img.width}x{img.height}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
