# Giros de 360: método del original contra el actual (A531)

## Conclusión

**Ninguna variante del método del original mejora al nuestro.** En total fallan más recorridos y más giros. No conviene reemplazarlo ni usarlo solo en giros.

**Recomendación: corregir la colisión de los giros de una sola vez**, empezando por los 16 sitios anchos de la lista (★). Esta salida queda por descarte y con una reserva: el estudio **no midió cuánto mejora una colisión corregida**. El indicio de colisión mal hecha cubre como mucho una cuarta parte de los fallos.

## Qué se comparó

- **Nuestro:** `Player.step()` de hoy (ángulo por celda, cuatro modos y TrackFollow).
- **Original:** eventos 489 a 539 de Peak Panic 1 sobre nuestra colisión, con nuestras velocidades y constantes (`tools/giros/seguidor_original.gd`).
  - Cada fotograma avanza el paso entero por la tangente y retrocede 1 px mientras toque un sensor lateral (a ±11 px, 15 px sobre los pies).
  - Después se ajusta hasta 15 px hacia el suelo (solo si hay suelo cerca) y hasta 15 px hacia fuera.
  - El ángulo sale de los dos sensores de ±7 px, solo si tocan los dos de borde.
  - No hay modos de pared o techo: los sensores giran con Sonic.
  - `General_AngleChanger_*` (#526) no se porta: en estos seis actos no está colocado.
  - **HIPÓTESIS:** el tamaño de las imágenes de los sensores no está exportado. El resultado depende mucho del medio alto de los sensores de suelo, así que se midió con 2 px y con 6 px (el mejor de 0, 2, 4 y 6).
- **Mejorado:** el mismo método, sin objetos que fuercen el ángulo ni casos por coordenada:

| Cambio | Por qué |
|---|---|
| Subpasos de 4 px como máximo, con ajuste y ángulo en cada uno | A mucha velocidad, el paso entero salta paredes y curvas |
| El ajuste busca suelo hasta 10 px bajo los pies; si el centro no lo ve, usa los puntos de ±7 px | El original solo mira 1 px y se suelta en los cambios de pendiente |
| Sensores de un punto | No depende de la hipótesis del tamaño |
| El ángulo solo cambia si las dos sondas tocan desde fuera y el giro no pasa de 45° | Evita ángulos falsos en esquinas |
| En pared y techo no cuenta el terreno de un solo sentido | Una plataforma no es una pared |
| El sensor lateral solo mira hacia el avance, con el ángulo ya actualizado | El fondo de un valle contaba como pared |

## Cómo se midió

Se recorren las curvas empinadas (al menos tres ángulos distintos) y los giros con cambiador, en los dos sentidos, corriendo y rodando, a 6, 8, 10, 12, 14 y 16 px por tick. Los tres métodos parten del mismo estado.

- **Fallos:** soltarse (con velocidad para no caerse, desde 0x2D0), clavarse, atravesar el suelo y perder velocidad de golpe.
- **No cuentan:** soltarse donde ya no hay suelo delante ni pararse contra una cara vertical lisa.
- **Sin objetos:** solo se carga el mapa de colisión (sin muelles, impulsores ni sólidos).
- La colisión de Peak Panic 2 incluye la corrección de A524.

## Resultado por acto

Recorridos con fallo, y entre paréntesis los giros afectados.

| Acto | Giros medidos | Nuestro | Original (2 px) | Original (6 px) | Mejorado |
|---|---|---|---|---|---|
| Final Fall 1 | 16 | 21 (2) | 322 (13) | 50 (4) | 39 (3) |
| Final Fall 2 | 15 | 69 (4) | 377 (14) | 125 (11) | 112 (5) |
| Peak Panic 1 | 50 | 206 (16) | 642 (34) | 260 (21) | 185 (10) |
| Peak Panic 2 | 49 | 150 (11) | 404 (14) | 128 (9) | 124 (6) |
| Wood Works 1 | 73 | 276 (21) | 947 (44) | 540 (32) | 549 (29) |
| Wood Works 2 | 50 | 240 (13) | 786 (33) | 470 (28) | 468 (23) |
| **Total** | **253** | **962 (67)** | **3478 (152)** | **1573 (105)** | **1477 (76)** |

Son unos 14 750 recorridos por método.

| Tipo de fallo | Nuestro | Original (6 px) | Mejorado |
|---|---|---|---|
| Se clava | 733 | 1018 | 1034 |
| Se suelta | 229 | 364 | 438 |
| Atraviesa el suelo | 0 | 191 | 5 |
| Pierde velocidad de golpe | 0 | 0 | 0 |

- El mejorado gana en Peak Panic (309 fallos contra 356) y pierde en Final Fall y Wood Works.
- Arregla 213 recorridos que hoy fallan y rompe 728 que hoy pasan.

## Giros que fallan hoy

Las coordenadas son el punto de fallo más repetido (píxeles) y el número es la cantidad de recorridos que fallan.

- **★** caja de 80 px de ancho o más. Las demás son restos curvos de 16 a 64 px.
- **M:** otro método (original de 6 px o mejorado) pasa todos esos recorridos con la misma colisión.
- **P:** otro método pasa solo una parte.
- **N:** no pasa ninguno de los dos.
- **E:** indicio de escalera en la colisión en todos los fallos. **e:** solo en algunos.

| Acto | Giros |
|---|---|
| FF1 | ★(9136,624) 19 P E · ★(9296,656) 2 N |
| FF2 | ★(4080,1392) 15 P E · ★(4336,1392) 32 P · ★(7536,336) 14 P · ★(8880,1008) 8 N |
| PP1 | (3248,784) 12 N E · (3376,496) 2 M · (3632,976) 12 M e · (3696,720) 1 M · (3984,880) 12 M · ★(4464,1520) 48 N E · ★(4432,1040) 19 P e · (5232,336) 24 N · ★(7664,1264) 14 M · (8976,1360) 12 M · (10288,1328) 12 M · (11664,720) 12 N E · (11760,464) 1 M · ★(12016,720) 4 M E · (13040,1456) 12 N · (13136,1168) 9 M |
| PP2 | ★(16272,5904) 24 N E · (17040,4176) 12 M · ★(17712,4560) 13 P e · ★(17776,5200) 34 N E · (20304,4944) 12 M · (21840,4464) 12 N · (21968,4176) 14 P · (22320,4432) 4 M e · (26096,4528) 12 M · (26320,4496) 12 N · (26448,4208) 1 M |
| WW1 | (3248,1744) 12 M · (3568,528) 12 P · (3568,912) 24 P · (3856,848) 24 N · (4048,848) 1 M E · (4368,1744) 2 M · (4752,528) 4 M · ★(5232,784) 1 M · (5168,1712) 24 N · (6448,464) 28 P · (6800,1392) 24 N · (6928,944) 2 M · (9776,1904) 12 N · (10032,1040) 12 N · (10096,1552) 24 N · (10288,1520) 2 M · (11056,1840) 24 N · (11312,912) 2 M · (12336,432) 12 M · (13296,368) 18 P E · (13552,1680) 12 N |
| WW2 | (1296,1616) 12 N · (1328,1328) 24 N · (1520,1328) 24 N · (2384,1776) 12 M · (4176,1872) 24 P · (5136,2160) 3 M · (5360,2160) 24 N · ★(6960,1744) 16 P · ★(9040,432) 14 P e · (9104,1776) 35 N e · (11728,1200) 4 M · (11920,624) 24 N · (12208,1200) 24 N |

## Colisión o método

| Grupo (giros que fallan hoy) | Giros |
|---|---|
| Otro método los pasa todos (M) | 27 |
| Otro método pasa una parte (P) | 14 |
| No pasa ninguno (N) | 26 |

- **Que otro método pase no prueba que la colisión esté bien:** un sensor distinto puede salvar un escalón.
- **Que no pase ninguno no prueba que la colisión esté mal:** algunos son lomas o muros redondeados donde pararse es correcto.
- **Indicio de colisión (escalera, como en A524):** 238 de los 962 recorridos; 10 giros en todos sus fallos y 6 en parte.
- **El indicio es débil:** marca (17776,5200), que en la colisión es un muro vertical sobre suelo llano, probablemente un falso fallo.
- No se comparó con el dibujo, así que no se puede dar una cifra firme de «escalones donde el dibujo es un arco».
- La medida no se ajustó para quitar los casos dudosos: afectan a los tres métodos.

## Si se reemplaza el método

Salidas cada 160 px fuera de los giros, 11 676 recorridos de 60 ticks (original con 2 px).

| Trayectoria frente a la nuestra | Original | Mejorado |
|---|---|---|
| Idéntica | 11 % | 5 % |
| Distinta (más de 2 px o con otro final) | 43 % | 63 % |

| Fallos en suelo normal | Nuestro | Original | Mejorado |
|---|---|---|---|
| Se suelta | 26 | 15 | 15 |
| Se clava | 765 | 955 | 721 |
| Atraviesa el suelo | 0 | 18 | 13 |

Los «se clava» de esta tabla incluyen obstáculos reales y sirven solo para comparar métodos.

- **Cuestas:** cambiaría la sensación en casi todas, porque el ángulo pasa a ser continuo.
- **Bordes:** con sensores distintos, el punto donde Sonic deja la cornisa se mueve. El equilibrio y los objetos sólidos habría que revisarlos.
- **Replays:** es previsible que cambien todos los hashes (`test_replay_a2`, `test_a3_modos`, `test_a12_estados_anim`, `ff1-ejemplo.sxr`) y que haya que regrabarlos. No se probó, porque el estudio no toca `port/`.

## Siguiente paso propuesto

1. Comparar con el dibujo los 16 sitios ★ y separar muros reales de curvas mal hechas.
2. Corregir las curvas mal hechas con una sola regla en la generación de la colisión, no giro por giro.
3. Repetir esta comparación: los fallos deben bajar sin que aparezcan otros nuevos.

No se midió usar el mejorado solo como respaldo en el tick en que falla el nuestro.

## Repetir la medida

```
godot --headless --path port --script <ruta>/tools/giros/comparar_giros.gd -- giros <acto> <parte> <partes> <salida.jsonl> [borde=6]
godot --headless --path port --script <ruta>/tools/giros/comparar_giros.gd -- suelo <acto> <parte> <partes> <salida.jsonl>
godot --headless --path port --script <ruta>/tools/giros/comparar_giros.gd -- resumen <carpeta>
godot --headless --path port --script <ruta>/tools/giros/comparar_giros.gd -- ver <acto> <x> <y> <capa>
```

Actos: `ff1 ff2 pp1 pp2 ww1 ww2`. Los giros se reparten en 2 partes (Final Fall) o 3 (los demás); cada una tarda de 15 a 95 segundos.
