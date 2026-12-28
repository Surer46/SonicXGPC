#!/usr/bin/env python3
"""Piezas de los estilos de controles tactiles Sonic CD y Sonic 1 y 2 (A506).

Sonic 1 y 2: dibujo propio en alta definicion (8 px por px logico, margen 4), a
partir de los ports moviles oficiales; los iconos de los botones salen de las
piezas de port/assets/ui/tactil_hd y el boton con Tails en bola, de tails_ball.
Su version a 1x es la HD sin margen, reducida.
Sonic CD: pixel art a 1x; la cruceta se recorta de Refined MTC y sus botones son
los de port/assets/ui/tactil, sin copiarlos.
La pausa de los dos sale de Better Touch Controls, sin retocar (64x65: pixel art
ampliado 4 veces).

Escribe en port/assets/ui/tactil/estilos/<estilo>/ y en
port/assets/ui/tactil_hd/estilos/sonic_12/ (con piezas.json y, si faltan, los
.import con mipmaps que luego completa Godot).

Uso (las carpetas de controls/ no van en git):
  python -I -B tools/pixel_art/touch_styles.py <carpeta controls>
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from multiprocessing import Pool
from pathlib import Path

from PIL import Image

sys.path.append(str(Path(__file__).resolve().parent))

import tails_ball  # noqa: E402

UI_DIR = tails_ball.ASSETS_DIR / "ui"
# De aqui salen los iconos de los botones de Sonic 1 y 2.
ICONOS_HD = UI_DIR / "tactil_hd"

BTC = Path("better_touch_controls/Better Touch Controls/Data/Game/Menu/VirtualDpad.png")
MTC = Path("refined_mtc_3f59c/Refined MTC/Data/Sprites/Global/TouchControls.gif")
RECORTE_PAUSA = (160, 258, 224, 323)

Z = 8
M = 4

LIGHT = ((0.98, 0.98, 0.94), (0.72, 0.74, 0.70))
GOLD = ((1, 0.93, 0.35), (0.93, 0.66, 0.05))
W1 = (1, 1, 1)
BK = (0, 0, 0)
R = 30.6
W = 2.6
GAP = 3.3
DIR = {"arriba": (0, -1), "abajo": (0, 1), "izquierda": (-1, 0), "derecha": (1, 0)}


def cl(v, a=0.0, b=1.0):
    return a if v < a else b if v > b else v


def aa(d):
    return cl(d * Z + 0.5)


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


class P:
    """Pixel que se va componiendo capa a capa."""

    def __init__(self):
        self.r = self.g = self.b = self.a = 0.0

    def over(self, c, a):
        a = cl(a)
        if a <= 0:
            return
        total = a + self.a * (1 - a)
        k = self.a * (1 - a)
        self.r = (c[0] * a + self.r * k) / total
        self.g = (c[1] * a + self.g * k) / total
        self.b = (c[2] * a + self.b * k) / total
        self.a = total


def ring(p, x, y, radio, ancho, m, cols, al=0.66, kind="palanca"):
    r = math.hypot(x, y)
    an = math.atan2(y, x)
    p.over(BK, aa(radio + 0.6 - r) * aa(r - (radio - ancho - 0.6)) * m * 0.10)
    t = (r - (radio - ancho)) / ancho
    body = aa(radio - r) * aa(r - (radio - ancho)) * m
    if kind == "palanca":
        dim = abs(math.sin(2 * an)) ** 2.2  # claro en los ejes, apagado en las diagonales
    else:
        dim = abs(math.cos(an)) ** 5  # salto: apagado a los lados
    p.over(mix(cols[0], cols[1], dim), body * (al - (al * 0.42 if cols is LIGHT else 0) * dim))
    # veta oscura en el centro del aro donde se apaga, y filos claros
    p.over(BK if cols is LIGHT else (0.55, 0.30, 0),
           body * dim ** 2 * math.exp(-((t - 0.5) / 0.24) ** 2) * (0.42 if cols is LIGHT else 0.26))
    p.over(W1, body * (math.exp(-((t - 0.95) / 0.10) ** 2) + math.exp(-((t - 0.05) / 0.10) ** 2)) * 0.06)


def shade(p, x, y, radio, rb=0):
    # Sombra fija que llena el aro (26 %, medida en las capturas); crece junto al boton.
    d = math.hypot(x, y)
    p.over(BK, aa(radio - d) * 0.26)
    if rb and d > rb - 1:
        p.over(BK, aa(radio - d) * 0.30 * math.exp(-max(d - rb, 0) / (radio * 0.10)))


def tri(p, x, y, d, cols):
    dx, dy = d
    u = x * dx + y * dy
    v = x * dy - y * dx
    b = R - 3
    tip = R + 0.1
    # esquinas redondeadas: triangulo metido ro hacia dentro y engordado otra vez ro
    ro = 0.27
    tip += 0.30
    b -= 0.10
    b2 = b + ro
    t2 = tip - ro / (0.62 * 0.85)
    w = (t2 - b2) * 0.62
    av = abs(v)
    ins = min(u - b2, ((t2 - u) * 0.62 - av) * 0.85)
    if ins < 0:
        k = cl(((u - t2) * (b2 - t2) + av * w) / ((b2 - t2) ** 2 + w * w))
        ins = -min(math.hypot(u - t2 - k * (b2 - t2), av - k * w), math.hypot(u - b2, max(av - w, 0)))

    def capa(o):
        return aa(ro + ins + o)

    m = capa(0)
    p.over(BK, capa(0.35) * 0.22)
    p.over(cols[0], m * (0.70 if cols is LIGHT else 0.90))
    if dx:  # tira oscura difusa por el centro
        p.over(BK if cols is LIGHT else (0.62, 0.36, 0),
               m * math.exp(-(v / 0.52) ** 2 - ((u - (b + 1.15)) / 1.05) ** 2) * (0.66 if cols is LIGHT else 0.42))
    else:
        p.over(cols[1], m * cl((v + 1.2) / 2.4) * 0.45)


def glass(p, x, y, radio, solid=False):
    r = math.hypot(x, y)
    m = aa(radio - r)
    v = cl((y / radio + 1) / 2)
    if solid:
        p.over(BK, aa(radio + 0.4 - r) * (1 - m) * 0.10)
        s = v * v * (3 - 2 * v)
        p.over(mix((0.80, 0.77, 0.74), (0.22, 0.19, 0.18), s), m * 0.92)
        p.over(W1, math.exp(-((r - (radio - 0.7)) / 0.50) ** 2) * m * (0.24 - 0.06 * v))
        return
    q = radio * 0.935
    rq = math.hypot(x, y + radio * 0.028)
    n = aa(q - rq)  # vidrio algo subido: borde fino arriba, mas grueso abajo
    p.over(BK, aa(radio + 0.4 - r) * (1 - m) * 0.06)
    p.over(mix((0.50, 0.51, 0.50), (0.13, 0.13, 0.14), v), m * (1 - n) * 0.40)  # borde gris de fuera
    s = v * v * (3 - 2 * v)
    p.over(mix((0.86, 0.90, 0.87), (0.09, 0.09, 0.11), s), n * (0.64 - 0.12 * s))  # vidrio: claro arriba
    p.over(W1, math.exp(-((rq - (q - 0.35)) / 0.50) ** 2) * m * (0.27 - 0.05 * v))  # filo de luz
    p.over(W1, math.exp(-((rq - (q - 1.2)) / 1.0) ** 2) * n * (0.07 * (1 - v) + 0.03))  # resplandor


def gapmask(x, y):
    return aa(min(abs(x), abs(y)) - GAP)


def mask_icon(name):
    """Lo que la pieza HD tiene de mas respecto al boton vacio: su icono."""
    a = Image.open(ICONOS_HD / f"{name}.png").convert("RGB")
    b = Image.open(ICONOS_HD / "vacio.png").convert("RGB")
    o = Image.new("L", a.size)
    pares = zip(a.getdata(), b.getdata())
    o.putdata([int(255 * cl((sum(abs(i - j) for i, j in zip(p, q)) / 255 - 0.03) * 7)) for p, q in pares])
    return o.load()


def job(tarea):
    name, n, kind, arg = tarea
    lado = (n + 2 * M) * Z
    im = Image.new("RGBA", (lado, lado))
    px = im.load()
    ic = mask_icon(arg[1]) if kind == "boton" and arg[1] else None
    for j in range(lado):
        y = (j + 0.5) / Z - M - n / 2
        for i in range(lado):
            x = (i + 0.5) / Z - M - n / 2
            if math.hypot(x, y) > n / 2 + 2.2:
                continue
            p = P()
            if kind == "base":
                shade(p, x, y, R - W * 0.5)
                ring(p, x, y, R, W, gapmask(x, y), LIGHT)
                for d in DIR.values():
                    tri(p, x, y, d, LIGHT)
            elif kind == "flecha":
                d = DIR[arg]
                if x * d[0] + y * d[1] > 0:
                    ring(p, x, y, R, W, gapmask(x, y), GOLD, 1.0)
                tri(p, x, y, d, GOLD)
            elif kind == "diagonal":  # solo el arco de la esquina y sus dos flechas
                v, h = DIR[arg[0]], DIR[arg[1]]
                if y * v[1] > 0 and x * h[0] > 0:
                    ring(p, x, y, R, W, gapmask(x, y), GOLD, 1.0)
                tri(p, x, y, v, GOLD)
                tri(p, x, y, h, GOLD)
            elif kind == "perilla":
                glass(p, x, y, 19.8)
            else:
                vidrio = n / 2 * (0.615 if arg[0] else 0.755)
                shade(p, x, y, n / 2 - 0.6 - n * 0.021, vidrio)
                ring(p, x, y, n / 2 - 0.6, n * 0.043, 1.0, LIGHT, 0.70, "boton")
                glass(p, x, y, vidrio, arg[0])
                if ic:
                    p.over(W1, ic[i, j] / 255 * 0.88)
            if p.a > 0:
                px[i, j] = (round(p.r * 255), round(p.g * 255), round(p.b * 255), round(p.a * 255))
    return name, n, im


def tareas_sonic_12():
    tareas = [("palanca_base", 64, "base", 0), ("palanca_perilla", 40, "perilla", 0)]
    tareas += [(f"palanca_flecha_{k}", 64, "flecha", k) for k in DIR]
    tareas += [(f"palanca_diagonal_{a}_{b}", 64, "diagonal", (a, b))
               for a in ("arriba", "abajo") for b in ("izquierda", "derecha")]
    for nombre, n, icono in (("salto", 48, None), ("super", 32, "super"), ("cambio", 32, "cambio"),
                             ("vacio", 32, None)):
        tareas += [(nombre, n, "boton", (False, icono)), (f"{nombre}_pulsado", n, "boton", (True, icono))]
    return tareas


def piezas_sonic_12():
    """{nombre: (medida logica, imagen HD)}."""
    with Pool(5) as pool:
        piezas = {nombre: (n, imagen) for nombre, n, imagen in pool.map(job, tareas_sonic_12(), 1)}
    tails = tails_ball.tails_en_bola()
    for pulsado, sufijo in ((False, ""), (True, "_pulsado")):
        aumento = tails_ball.AUMENTO_HD[pulsado]
        grande = tails.resize((tails.width * aumento, tails.height * aumento), Image.Resampling.NEAREST)
        n, vacio = piezas[f"vacio{sufijo}"]
        baja = tails_ball.BAJADA_PULSADO * Z if pulsado else 0
        piezas[tails_ball.NOMBRE + sufijo] = (n, tails_ball._centrar(vacio.copy(), grande, baja))
    return piezas


def a_1x(n, imagen):
    margen = M * Z
    sin_margen = imagen.crop((margen, margen, imagen.width - margen, imagen.height - margen))
    return sin_margen.resize((n, n), Image.Resampling.BOX)


def piezas_sonic_cd(controls):
    """{nombre: imagen 1x} de la cruceta; no tiene perilla."""
    hoja = Image.open(controls / MTC).convert("RGBA")

    def celda(x, y, w, h):
        c = hoja.crop((x, y, x + w, y + h))
        c.putdata([(0, 0, 0, 0) if p[:3] == (255, 0, 255) else p for p in c.getdata()])
        return c

    def marco(c, en=(3, 3)):
        o = Image.new("RGBA", (64, 64))
        o.paste(c, en)
        return o

    base = celda(1, 1, 58, 58)
    encendida = celda(1, 60, 58, 58).load()
    piezas = {"palanca_base": marco(base), "palanca_perilla": Image.new("RGBA", (40, 40))}
    brazos = {"izquierda": (175, 1, 29, 14), "derecha": (205, 1, 29, 14),
              "arriba": (175, 16, 12, 29), "abajo": (175, 46, 12, 29)}
    for nombre, (x, y, w, h) in brazos.items():
        c = celda(x, y, w, h)
        px = c.load()
        mejor = None
        # El brazo encendido se coloca donde mejor coincide con la cruceta encendida.
        for oy in range(59 - h):
            for ox in range(59 - w):
                e = sum(px[i, j] != encendida[ox + i, oy + j]
                        for j in range(h) for i in range(w) if px[i, j][3])
                if mejor is None or e < mejor[0]:
                    mejor = (e, ox, oy)
        piezas[f"palanca_flecha_{nombre}"] = marco(c, (3 + mejor[1], 3 + mejor[2]))
    return piezas


def guardar(imagen, ruta):
    ruta.parent.mkdir(parents=True, exist_ok=True)
    imagen.save(ruta, format="PNG")


def import_con_mipmaps(ruta):
    destino = ruta.with_name(ruta.name + ".import")
    if not destino.exists():
        destino.write_bytes(
            b'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\nmipmaps/generate=true\n')


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("controls", type=Path, help="carpeta controls/ con los dos mods")
    controls = parser.parse_args().controls

    pausa = Image.open(controls / BTC).convert("RGBA").crop(RECORTE_PAUSA)
    cd = UI_DIR / "tactil" / "estilos" / "sonic_cd"
    for nombre, imagen in piezas_sonic_cd(controls).items():
        guardar(imagen, cd / f"{nombre}.png")

    bajo = UI_DIR / "tactil" / "estilos" / "sonic_12"
    alto = UI_DIR / "tactil_hd" / "estilos" / "sonic_12"
    datos = {}
    for nombre, (n, imagen) in piezas_sonic_12().items():
        guardar(imagen, alto / f"{nombre}.png")
        import_con_mipmaps(alto / f"{nombre}.png")
        guardar(a_1x(n, imagen), bajo / f"{nombre}.png")
        datos[nombre] = {"nombre": nombre, "archivo": f"{nombre}.png", "medida": [n, n],
                         "escala": Z, "margen": M}
    (alto / "piezas.json").write_bytes(
        (json.dumps({"schema_version": 1, "piezas": datos}, indent=2) + "\n").encode("utf-8"))

    for carpeta in (cd, bajo):
        guardar(pausa, carpeta / "pausa.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
