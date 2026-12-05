# Celdas de colisión para revisión

Generado automáticamente por `tools/fusion/build_collision.py` (regla 3.1 de `docs/PLAN.md`).

## Celdas vacías (no representables)

Celdas con al menos un motivo `columna_*` (alturas no representables sin aproximar). Quedan vacías (`-1`) en su capa correspondiente.

**Total de entradas (acto × capa):** 64

### Resumen por motivo

| Motivo | Conteo total |
|---|---:|
| `columna_arriba_y_abajo` | 54 |
| `columna_arriba_y_abajo + fila_izquierda_y_derecha` | 4 |
| `columna_arriba_y_abajo + fila_hueco_interno` | 2 |
| `columna_flotante + fila_flotante` | 2 |
| `columna_flotante + fila_izquierda_y_derecha` | 2 |

### Desglose por acto y capa

| Acto | Capa | Motivo | Conteo |
|---|---|---|---:|
| Final Fall Act 1 | A | `columna_arriba_y_abajo` | 15 |
| Final Fall Act 1 | B | `columna_arriba_y_abajo` | 18 |
| Final Fall Act 1 | B | `columna_arriba_y_abajo + fila_izquierda_y_derecha` | 2 |
| Final Fall Act 2 | A | `columna_arriba_y_abajo` | 8 |
| Final Fall Act 2 | A | `columna_arriba_y_abajo + fila_hueco_interno` | 1 |
| Final Fall Act 2 | A | `columna_arriba_y_abajo + fila_izquierda_y_derecha` | 1 |
| Final Fall Act 2 | A | `columna_flotante + fila_flotante` | 1 |
| Final Fall Act 2 | A | `columna_flotante + fila_izquierda_y_derecha` | 1 |
| Final Fall Act 2 | B | `columna_arriba_y_abajo` | 13 |
| Final Fall Act 2 | B | `columna_arriba_y_abajo + fila_hueco_interno` | 1 |
| Final Fall Act 2 | B | `columna_arriba_y_abajo + fila_izquierda_y_derecha` | 1 |
| Final Fall Act 2 | B | `columna_flotante + fila_flotante` | 1 |
| Final Fall Act 2 | B | `columna_flotante + fila_izquierda_y_derecha` | 1 |

### Lista de celdas

| Acto | Capa | cx | cy | x (px) | y (px) | Motivo |
|---|---|---:|---:|---:|---:|---|
| Final Fall Act 1 | A | 566 | 42 | 9056 | 672 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 563 | 45 | 9008 | 720 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 582 | 45 | 9312 | 720 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 581 | 49 | 9296 | 784 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 582 | 49 | 9312 | 784 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 329 | 75 | 5264 | 1200 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 330 | 75 | 5280 | 1200 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 349 | 75 | 5584 | 1200 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 348 | 79 | 5568 | 1264 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 349 | 79 | 5584 | 1264 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 200 | 97 | 3200 | 1552 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 220 | 130 | 3520 | 2080 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 239 | 130 | 3824 | 2080 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 239 | 133 | 3824 | 2128 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | A | 233 | 141 | 3728 | 2256 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 566 | 42 | 9056 | 672 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 563 | 45 | 9008 | 720 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 582 | 45 | 9312 | 720 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 563 | 49 | 9008 | 784 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 564 | 49 | 9024 | 784 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 567 | 57 | 9072 | 912 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 568 | 57 | 9088 | 912 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 329 | 75 | 5264 | 1200 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 330 | 75 | 5280 | 1200 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 349 | 75 | 5584 | 1200 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 330 | 79 | 5280 | 1264 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 334 | 87 | 5344 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 335 | 87 | 5360 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 200 | 97 | 3200 | 1552 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 337 | 102 | 5392 | 1632 | `columna_arriba_y_abajo + fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 339 | 102 | 5424 | 1632 | `columna_arriba_y_abajo + fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 220 | 130 | 3520 | 2080 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 239 | 130 | 3824 | 2080 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 220 | 133 | 3520 | 2128 | `columna_arriba_y_abajo` |
| Final Fall Act 1 | B | 221 | 133 | 3536 | 2128 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 127 | 21 | 2032 | 336 | `columna_flotante + fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 128 | 21 | 2048 | 336 | `columna_flotante + fila_flotante` |
| Final Fall Act 2 | A | 203 | 83 | 3248 | 1328 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 204 | 83 | 3264 | 1328 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 203 | 87 | 3248 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 255 | 87 | 4080 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 252 | 90 | 4032 | 1440 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 271 | 90 | 4336 | 1440 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 272 | 90 | 4352 | 1440 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 631 | 91 | 10096 | 1456 | `columna_arriba_y_abajo + fila_hueco_interno` |
| Final Fall Act 2 | A | 271 | 94 | 4336 | 1504 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | A | 356 | 97 | 5696 | 1552 | `columna_arriba_y_abajo + fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 127 | 21 | 2032 | 336 | `columna_flotante + fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 128 | 21 | 2048 | 336 | `columna_flotante + fila_flotante` |
| Final Fall Act 2 | B | 203 | 83 | 3248 | 1328 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 204 | 83 | 3264 | 1328 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 184 | 87 | 2944 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 185 | 87 | 2960 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 255 | 87 | 4080 | 1392 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 252 | 90 | 4032 | 1440 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 271 | 90 | 4336 | 1440 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 272 | 90 | 4352 | 1440 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 631 | 91 | 10096 | 1456 | `columna_arriba_y_abajo + fila_hueco_interno` |
| Final Fall Act 2 | B | 252 | 94 | 4032 | 1504 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 253 | 94 | 4048 | 1504 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 188 | 95 | 3008 | 1520 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 189 | 95 | 3024 | 1520 | `columna_arriba_y_abajo` |
| Final Fall Act 2 | B | 356 | 97 | 5696 | 1552 | `columna_arriba_y_abajo + fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 257 | 102 | 4112 | 1632 | `columna_arriba_y_abajo` |

## Celdas con anchos aproximados

Celdas con `heights` exactos pero con algún motivo `fila_*`. Sí se escriben en `collision.json` con `widths_exact = false` y `widths` aproximados por tramos contiguos desde los bordes izquierdo y derecho.

**Total de entradas (acto × capa):** 941

### Resumen por motivo

| Motivo | Conteo total |
|---|---:|
| `fila_izquierda_y_derecha` | 278 |
| `fila_flotante` | 181 |
| `fila_flotante + fila_hueco_interno` | 154 |
| `fila_hueco_interno` | 146 |
| `fila_izquierda_y_derecha + fila_hueco_interno` | 92 |
| `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` | 64 |
| `fila_izquierda_y_derecha + fila_flotante` | 26 |

### Desglose por acto y capa

| Acto | Capa | Motivo | Conteo |
|---|---|---|---:|
| Final Fall Act 1 | A | `fila_izquierda_y_derecha` | 85 |
| Final Fall Act 1 | A | `fila_flotante` | 67 |
| Final Fall Act 1 | A | `fila_flotante + fila_hueco_interno` | 64 |
| Final Fall Act 1 | A | `fila_hueco_interno` | 52 |
| Final Fall Act 1 | A | `fila_izquierda_y_derecha + fila_hueco_interno` | 41 |
| Final Fall Act 1 | A | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` | 29 |
| Final Fall Act 1 | A | `fila_izquierda_y_derecha + fila_flotante` | 13 |
| Final Fall Act 1 | B | `fila_izquierda_y_derecha` | 81 |
| Final Fall Act 1 | B | `fila_flotante` | 64 |
| Final Fall Act 1 | B | `fila_flotante + fila_hueco_interno` | 64 |
| Final Fall Act 1 | B | `fila_hueco_interno` | 54 |
| Final Fall Act 1 | B | `fila_izquierda_y_derecha + fila_hueco_interno` | 41 |
| Final Fall Act 1 | B | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` | 29 |
| Final Fall Act 1 | B | `fila_izquierda_y_derecha + fila_flotante` | 13 |
| Final Fall Act 2 | A | `fila_izquierda_y_derecha` | 54 |
| Final Fall Act 2 | A | `fila_flotante` | 27 |
| Final Fall Act 2 | A | `fila_hueco_interno` | 19 |
| Final Fall Act 2 | A | `fila_flotante + fila_hueco_interno` | 13 |
| Final Fall Act 2 | A | `fila_izquierda_y_derecha + fila_hueco_interno` | 5 |
| Final Fall Act 2 | A | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` | 3 |
| Final Fall Act 2 | B | `fila_izquierda_y_derecha` | 58 |
| Final Fall Act 2 | B | `fila_flotante` | 23 |
| Final Fall Act 2 | B | `fila_hueco_interno` | 21 |
| Final Fall Act 2 | B | `fila_flotante + fila_hueco_interno` | 13 |
| Final Fall Act 2 | B | `fila_izquierda_y_derecha + fila_hueco_interno` | 5 |
| Final Fall Act 2 | B | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` | 3 |

### Lista de celdas

| Acto | Capa | cx | cy | x (px) | y (px) | Motivo |
|---|---|---:|---:|---:|---:|---|
| Final Fall Act 1 | A | 568 | 39 | 9088 | 624 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 568 | 40 | 9088 | 640 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 575 | 40 | 9200 | 640 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 575 | 41 | 9200 | 656 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 578 | 55 | 9248 | 880 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 576 | 56 | 9216 | 896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 578 | 56 | 9248 | 896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 582 | 60 | 9312 | 960 | `fila_flotante` |
| Final Fall Act 1 | A | 582 | 61 | 9312 | 976 | `fila_flotante` |
| Final Fall Act 1 | A | 572 | 66 | 9152 | 1056 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 343 | 86 | 5488 | 1376 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 313 | 88 | 5008 | 1408 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 264 | 89 | 4224 | 1424 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 349 | 90 | 5584 | 1440 | `fila_flotante` |
| Final Fall Act 1 | A | 337 | 97 | 5392 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 503 | 118 | 8048 | 1888 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 346 | 119 | 5536 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 347 | 119 | 5552 | 1904 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 348 | 119 | 5568 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 351 | 119 | 5616 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 352 | 119 | 5632 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 353 | 119 | 5648 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 363 | 119 | 5808 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 364 | 119 | 5824 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 367 | 119 | 5872 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 368 | 119 | 5888 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 371 | 119 | 5936 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 372 | 119 | 5952 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 375 | 119 | 6000 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 376 | 119 | 6016 | 1904 | `fila_flotante` |
| Final Fall Act 1 | A | 377 | 119 | 6032 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 385 | 119 | 6160 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 386 | 119 | 6176 | 1904 | `fila_flotante` |
| Final Fall Act 1 | A | 392 | 119 | 6272 | 1904 | `fila_flotante` |
| Final Fall Act 1 | A | 393 | 119 | 6288 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 394 | 119 | 6304 | 1904 | `fila_flotante` |
| Final Fall Act 1 | A | 395 | 119 | 6320 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 398 | 119 | 6368 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 399 | 119 | 6384 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 402 | 119 | 6432 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 403 | 119 | 6448 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 406 | 119 | 6496 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 407 | 119 | 6512 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 410 | 119 | 6560 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 411 | 119 | 6576 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 414 | 119 | 6624 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 415 | 119 | 6640 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 418 | 119 | 6688 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 419 | 119 | 6704 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 422 | 119 | 6752 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 423 | 119 | 6768 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 426 | 119 | 6816 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 427 | 119 | 6832 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 430 | 119 | 6880 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 431 | 119 | 6896 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 432 | 119 | 6912 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 347 | 120 | 5552 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 348 | 120 | 5568 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 349 | 120 | 5584 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 350 | 120 | 5600 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 351 | 120 | 5616 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 352 | 120 | 5632 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 364 | 120 | 5824 | 1920 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 365 | 120 | 5840 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 366 | 120 | 5856 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 367 | 120 | 5872 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 368 | 120 | 5888 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 370 | 120 | 5920 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 372 | 120 | 5952 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 373 | 120 | 5968 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 374 | 120 | 5984 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 375 | 120 | 6000 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 376 | 120 | 6016 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 386 | 120 | 6176 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 388 | 120 | 6208 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 390 | 120 | 6240 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 392 | 120 | 6272 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 394 | 120 | 6304 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 395 | 120 | 6320 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 396 | 120 | 6336 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 397 | 120 | 6352 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 398 | 120 | 6368 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 400 | 120 | 6400 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 402 | 120 | 6432 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 403 | 120 | 6448 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 404 | 120 | 6464 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 405 | 120 | 6480 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 406 | 120 | 6496 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 407 | 120 | 6512 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 410 | 120 | 6560 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 411 | 120 | 6576 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 412 | 120 | 6592 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 413 | 120 | 6608 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 414 | 120 | 6624 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 418 | 120 | 6688 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 419 | 120 | 6704 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 420 | 120 | 6720 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 421 | 120 | 6736 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 422 | 120 | 6752 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 426 | 120 | 6816 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 427 | 120 | 6832 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 428 | 120 | 6848 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 429 | 120 | 6864 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 430 | 120 | 6880 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 431 | 120 | 6896 | 1920 | `fila_flotante` |
| Final Fall Act 1 | A | 533 | 120 | 8528 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 349 | 121 | 5584 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 350 | 121 | 5600 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 365 | 121 | 5840 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 366 | 121 | 5856 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 373 | 121 | 5968 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 374 | 121 | 5984 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 396 | 121 | 6336 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 397 | 121 | 6352 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 404 | 121 | 6464 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 405 | 121 | 6480 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 412 | 121 | 6592 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 413 | 121 | 6608 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 420 | 121 | 6720 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 421 | 121 | 6736 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 428 | 121 | 6848 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 429 | 121 | 6864 | 1936 | `fila_flotante` |
| Final Fall Act 1 | A | 363 | 128 | 5808 | 2048 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 364 | 128 | 5824 | 2048 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 367 | 128 | 5872 | 2048 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 368 | 128 | 5888 | 2048 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 364 | 129 | 5824 | 2064 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 365 | 129 | 5840 | 2064 | `fila_flotante` |
| Final Fall Act 1 | A | 366 | 129 | 5856 | 2064 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 181 | 133 | 2896 | 2128 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 233 | 140 | 3728 | 2240 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 234 | 140 | 3744 | 2240 | `fila_flotante` |
| Final Fall Act 1 | A | 235 | 140 | 3760 | 2240 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 0 | 142 | 0 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 2 | 142 | 32 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 4 | 142 | 64 | 2272 | `fila_flotante` |
| Final Fall Act 1 | A | 5 | 142 | 80 | 2272 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 6 | 142 | 96 | 2272 | `fila_flotante` |
| Final Fall Act 1 | A | 8 | 142 | 128 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 10 | 142 | 160 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 12 | 142 | 192 | 2272 | `fila_flotante` |
| Final Fall Act 1 | A | 13 | 142 | 208 | 2272 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 14 | 142 | 224 | 2272 | `fila_flotante` |
| Final Fall Act 1 | A | 16 | 142 | 256 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 18 | 142 | 288 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 20 | 142 | 320 | 2272 | `fila_flotante` |
| Final Fall Act 1 | A | 21 | 142 | 336 | 2272 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 0 | 143 | 0 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 2 | 143 | 32 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 8 | 143 | 128 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 10 | 143 | 160 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 16 | 143 | 256 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 18 | 143 | 288 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 239 | 145 | 3824 | 2320 | `fila_flotante` |
| Final Fall Act 1 | A | 366 | 148 | 5856 | 2368 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 367 | 148 | 5872 | 2368 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 370 | 148 | 5920 | 2368 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 371 | 148 | 5936 | 2368 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 367 | 149 | 5872 | 2384 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 368 | 149 | 5888 | 2384 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 369 | 149 | 5904 | 2384 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 370 | 149 | 5920 | 2384 | `fila_flotante` |
| Final Fall Act 1 | A | 219 | 150 | 3504 | 2400 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 225 | 150 | 3600 | 2400 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 229 | 150 | 3664 | 2400 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 219 | 151 | 3504 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 225 | 151 | 3600 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 227 | 151 | 3632 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 229 | 151 | 3664 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 462 | 151 | 7392 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 463 | 151 | 7408 | 2416 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 466 | 151 | 7456 | 2416 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 467 | 151 | 7472 | 2416 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 468 | 151 | 7488 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 463 | 152 | 7408 | 2432 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 464 | 152 | 7424 | 2432 | `fila_flotante` |
| Final Fall Act 1 | A | 465 | 152 | 7440 | 2432 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 410 | 162 | 6560 | 2592 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 411 | 162 | 6576 | 2592 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 414 | 162 | 6624 | 2592 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 415 | 162 | 6640 | 2592 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 416 | 162 | 6656 | 2592 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 411 | 163 | 6576 | 2608 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 412 | 163 | 6592 | 2608 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 413 | 163 | 6608 | 2608 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 414 | 163 | 6624 | 2608 | `fila_flotante` |
| Final Fall Act 1 | A | 114 | 165 | 1824 | 2640 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 98 | 177 | 1568 | 2832 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 24 | 178 | 384 | 2848 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 26 | 178 | 416 | 2848 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 29 | 178 | 464 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 30 | 178 | 480 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 33 | 178 | 528 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 34 | 178 | 544 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 37 | 178 | 592 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 38 | 178 | 608 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 41 | 178 | 656 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 42 | 178 | 672 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 45 | 178 | 720 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 46 | 178 | 736 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 49 | 178 | 784 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 50 | 178 | 800 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 76 | 178 | 1216 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 77 | 178 | 1232 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 78 | 178 | 1248 | 2848 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 79 | 178 | 1264 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 80 | 178 | 1280 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 81 | 178 | 1296 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 84 | 178 | 1344 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 85 | 178 | 1360 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 86 | 178 | 1376 | 2848 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 87 | 178 | 1392 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 88 | 178 | 1408 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 89 | 178 | 1424 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 92 | 178 | 1472 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 93 | 178 | 1488 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 94 | 178 | 1504 | 2848 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 95 | 178 | 1520 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 96 | 178 | 1536 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 97 | 178 | 1552 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 24 | 179 | 384 | 2864 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 26 | 179 | 416 | 2864 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 27 | 179 | 432 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 28 | 179 | 448 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 29 | 179 | 464 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 34 | 179 | 544 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 35 | 179 | 560 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 36 | 179 | 576 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 37 | 179 | 592 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 42 | 179 | 672 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 43 | 179 | 688 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 44 | 179 | 704 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 45 | 179 | 720 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 50 | 179 | 800 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 78 | 179 | 1248 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 79 | 179 | 1264 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 86 | 179 | 1376 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 87 | 179 | 1392 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 94 | 179 | 1504 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 95 | 179 | 1520 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 14 | 180 | 224 | 2880 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 15 | 180 | 240 | 2880 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 66 | 180 | 1056 | 2880 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 15 | 181 | 240 | 2896 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 17 | 181 | 272 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 22 | 181 | 352 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 52 | 181 | 832 | 2896 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 53 | 181 | 848 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 54 | 181 | 864 | 2896 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 55 | 181 | 880 | 2896 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 56 | 181 | 896 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 57 | 181 | 912 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 60 | 181 | 960 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 61 | 181 | 976 | 2896 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 62 | 181 | 992 | 2896 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 63 | 181 | 1008 | 2896 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 64 | 181 | 1024 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 65 | 181 | 1040 | 2896 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 66 | 181 | 1056 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 17 | 182 | 272 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 18 | 182 | 288 | 2912 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 19 | 182 | 304 | 2912 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 20 | 182 | 320 | 2912 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 21 | 182 | 336 | 2912 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 22 | 182 | 352 | 2912 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 54 | 182 | 864 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 55 | 182 | 880 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 56 | 182 | 896 | 2912 | `fila_flotante` |
| Final Fall Act 1 | A | 62 | 182 | 992 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 63 | 182 | 1008 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 64 | 182 | 1024 | 2912 | `fila_flotante` |
| Final Fall Act 1 | A | 19 | 183 | 304 | 2928 | `fila_flotante` |
| Final Fall Act 1 | A | 20 | 183 | 320 | 2928 | `fila_flotante` |
| Final Fall Act 1 | A | 68 | 183 | 1088 | 2928 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 69 | 183 | 1104 | 2928 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 70 | 183 | 1120 | 2928 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 71 | 183 | 1136 | 2928 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 72 | 183 | 1152 | 2928 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 73 | 183 | 1168 | 2928 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 70 | 184 | 1120 | 2944 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 71 | 184 | 1136 | 2944 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 44 | 191 | 704 | 3056 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 44 | 192 | 704 | 3072 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 8 | 193 | 128 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 44 | 193 | 704 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 84 | 193 | 1344 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 85 | 193 | 1360 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 86 | 193 | 1376 | 3088 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 89 | 193 | 1424 | 3088 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 90 | 193 | 1440 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 93 | 193 | 1488 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 94 | 193 | 1504 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 97 | 193 | 1552 | 3088 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 98 | 193 | 1568 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 8 | 194 | 128 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 9 | 194 | 144 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 10 | 194 | 160 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 11 | 194 | 176 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 12 | 194 | 192 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 13 | 194 | 208 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 14 | 194 | 224 | 3104 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 36 | 194 | 576 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 37 | 194 | 592 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 38 | 194 | 608 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 39 | 194 | 624 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 40 | 194 | 640 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 41 | 194 | 656 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 42 | 194 | 672 | 3104 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | A | 44 | 194 | 704 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 48 | 194 | 768 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 49 | 194 | 784 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 50 | 194 | 800 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 51 | 194 | 816 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 53 | 194 | 848 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 54 | 194 | 864 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 85 | 194 | 1360 | 3104 | `fila_flotante` |
| Final Fall Act 1 | A | 86 | 194 | 1376 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 87 | 194 | 1392 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 88 | 194 | 1408 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 89 | 194 | 1424 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 90 | 194 | 1440 | 3104 | `fila_flotante` |
| Final Fall Act 1 | A | 93 | 194 | 1488 | 3104 | `fila_flotante` |
| Final Fall Act 1 | A | 94 | 194 | 1504 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 95 | 194 | 1520 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 96 | 194 | 1536 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 97 | 194 | 1552 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 11 | 195 | 176 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 12 | 195 | 192 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 13 | 195 | 208 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 39 | 195 | 624 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 40 | 195 | 640 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 41 | 195 | 656 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 50 | 195 | 800 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 51 | 195 | 816 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 52 | 195 | 832 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 53 | 195 | 848 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 87 | 195 | 1392 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 88 | 195 | 1408 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 95 | 195 | 1520 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 96 | 195 | 1536 | 3120 | `fila_flotante` |
| Final Fall Act 1 | A | 72 | 196 | 1152 | 3136 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 72 | 197 | 1152 | 3152 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 73 | 197 | 1168 | 3152 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 74 | 197 | 1184 | 3152 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 75 | 197 | 1200 | 3152 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | A | 76 | 197 | 1216 | 3152 | `fila_hueco_interno` |
| Final Fall Act 1 | A | 77 | 197 | 1232 | 3152 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 78 | 197 | 1248 | 3152 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | A | 75 | 198 | 1200 | 3168 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 76 | 198 | 1216 | 3168 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | A | 77 | 198 | 1232 | 3168 | `fila_flotante` |
| Final Fall Act 1 | B | 568 | 39 | 9088 | 624 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 568 | 40 | 9088 | 640 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 575 | 40 | 9200 | 640 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 575 | 41 | 9200 | 656 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 567 | 56 | 9072 | 896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 582 | 60 | 9312 | 960 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 570 | 61 | 9120 | 976 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 334 | 86 | 5344 | 1376 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 313 | 88 | 5008 | 1408 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 264 | 89 | 4224 | 1424 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 349 | 90 | 5584 | 1440 | `fila_flotante` |
| Final Fall Act 1 | B | 337 | 91 | 5392 | 1456 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 503 | 118 | 8048 | 1888 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 346 | 119 | 5536 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 347 | 119 | 5552 | 1904 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 348 | 119 | 5568 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 351 | 119 | 5616 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 352 | 119 | 5632 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 353 | 119 | 5648 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 363 | 119 | 5808 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 364 | 119 | 5824 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 367 | 119 | 5872 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 368 | 119 | 5888 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 371 | 119 | 5936 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 372 | 119 | 5952 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 375 | 119 | 6000 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 376 | 119 | 6016 | 1904 | `fila_flotante` |
| Final Fall Act 1 | B | 377 | 119 | 6032 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 385 | 119 | 6160 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 386 | 119 | 6176 | 1904 | `fila_flotante` |
| Final Fall Act 1 | B | 392 | 119 | 6272 | 1904 | `fila_flotante` |
| Final Fall Act 1 | B | 393 | 119 | 6288 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 394 | 119 | 6304 | 1904 | `fila_flotante` |
| Final Fall Act 1 | B | 395 | 119 | 6320 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 398 | 119 | 6368 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 399 | 119 | 6384 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 402 | 119 | 6432 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 403 | 119 | 6448 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 406 | 119 | 6496 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 407 | 119 | 6512 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 410 | 119 | 6560 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 411 | 119 | 6576 | 1904 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 414 | 119 | 6624 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 415 | 119 | 6640 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 418 | 119 | 6688 | 1904 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 419 | 119 | 6704 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 422 | 119 | 6752 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 423 | 119 | 6768 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 426 | 119 | 6816 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 427 | 119 | 6832 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 430 | 119 | 6880 | 1904 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 431 | 119 | 6896 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 432 | 119 | 6912 | 1904 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 347 | 120 | 5552 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 348 | 120 | 5568 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 349 | 120 | 5584 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 350 | 120 | 5600 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 351 | 120 | 5616 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 352 | 120 | 5632 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 364 | 120 | 5824 | 1920 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 365 | 120 | 5840 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 366 | 120 | 5856 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 367 | 120 | 5872 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 368 | 120 | 5888 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 370 | 120 | 5920 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 372 | 120 | 5952 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 373 | 120 | 5968 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 374 | 120 | 5984 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 375 | 120 | 6000 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 376 | 120 | 6016 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 386 | 120 | 6176 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 388 | 120 | 6208 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 390 | 120 | 6240 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 392 | 120 | 6272 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 394 | 120 | 6304 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 395 | 120 | 6320 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 396 | 120 | 6336 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 397 | 120 | 6352 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 398 | 120 | 6368 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 400 | 120 | 6400 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 402 | 120 | 6432 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 403 | 120 | 6448 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 404 | 120 | 6464 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 405 | 120 | 6480 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 406 | 120 | 6496 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 407 | 120 | 6512 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 410 | 120 | 6560 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 411 | 120 | 6576 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 412 | 120 | 6592 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 413 | 120 | 6608 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 414 | 120 | 6624 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 418 | 120 | 6688 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 419 | 120 | 6704 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 420 | 120 | 6720 | 1920 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 421 | 120 | 6736 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 422 | 120 | 6752 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 426 | 120 | 6816 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 427 | 120 | 6832 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 428 | 120 | 6848 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 429 | 120 | 6864 | 1920 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 430 | 120 | 6880 | 1920 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 431 | 120 | 6896 | 1920 | `fila_flotante` |
| Final Fall Act 1 | B | 533 | 120 | 8528 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 349 | 121 | 5584 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 350 | 121 | 5600 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 365 | 121 | 5840 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 366 | 121 | 5856 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 373 | 121 | 5968 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 374 | 121 | 5984 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 396 | 121 | 6336 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 397 | 121 | 6352 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 404 | 121 | 6464 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 405 | 121 | 6480 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 412 | 121 | 6592 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 413 | 121 | 6608 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 420 | 121 | 6720 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 421 | 121 | 6736 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 428 | 121 | 6848 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 429 | 121 | 6864 | 1936 | `fila_flotante` |
| Final Fall Act 1 | B | 363 | 128 | 5808 | 2048 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 364 | 128 | 5824 | 2048 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 367 | 128 | 5872 | 2048 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 368 | 128 | 5888 | 2048 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 364 | 129 | 5824 | 2064 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 365 | 129 | 5840 | 2064 | `fila_flotante` |
| Final Fall Act 1 | B | 366 | 129 | 5856 | 2064 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 181 | 133 | 2896 | 2128 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 224 | 140 | 3584 | 2240 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 0 | 142 | 0 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 2 | 142 | 32 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 4 | 142 | 64 | 2272 | `fila_flotante` |
| Final Fall Act 1 | B | 5 | 142 | 80 | 2272 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 6 | 142 | 96 | 2272 | `fila_flotante` |
| Final Fall Act 1 | B | 8 | 142 | 128 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 10 | 142 | 160 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 12 | 142 | 192 | 2272 | `fila_flotante` |
| Final Fall Act 1 | B | 13 | 142 | 208 | 2272 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 14 | 142 | 224 | 2272 | `fila_flotante` |
| Final Fall Act 1 | B | 16 | 142 | 256 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 18 | 142 | 288 | 2272 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 20 | 142 | 320 | 2272 | `fila_flotante` |
| Final Fall Act 1 | B | 21 | 142 | 336 | 2272 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 0 | 143 | 0 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 2 | 143 | 32 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 8 | 143 | 128 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 10 | 143 | 160 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 16 | 143 | 256 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 18 | 143 | 288 | 2288 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 227 | 145 | 3632 | 2320 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 239 | 145 | 3824 | 2320 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 227 | 146 | 3632 | 2336 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 366 | 148 | 5856 | 2368 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 367 | 148 | 5872 | 2368 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 370 | 148 | 5920 | 2368 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 371 | 148 | 5936 | 2368 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 367 | 149 | 5872 | 2384 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 368 | 149 | 5888 | 2384 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 369 | 149 | 5904 | 2384 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 370 | 149 | 5920 | 2384 | `fila_flotante` |
| Final Fall Act 1 | B | 462 | 151 | 7392 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 463 | 151 | 7408 | 2416 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 466 | 151 | 7456 | 2416 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 467 | 151 | 7472 | 2416 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 468 | 151 | 7488 | 2416 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 463 | 152 | 7408 | 2432 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 464 | 152 | 7424 | 2432 | `fila_flotante` |
| Final Fall Act 1 | B | 465 | 152 | 7440 | 2432 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 229 | 157 | 3664 | 2512 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 231 | 157 | 3696 | 2512 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 232 | 157 | 3712 | 2512 | `fila_flotante` |
| Final Fall Act 1 | B | 233 | 157 | 3728 | 2512 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 239 | 157 | 3824 | 2512 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 410 | 162 | 6560 | 2592 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 411 | 162 | 6576 | 2592 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 414 | 162 | 6624 | 2592 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 415 | 162 | 6640 | 2592 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 416 | 162 | 6656 | 2592 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 411 | 163 | 6576 | 2608 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 412 | 163 | 6592 | 2608 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 413 | 163 | 6608 | 2608 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 414 | 163 | 6624 | 2608 | `fila_flotante` |
| Final Fall Act 1 | B | 114 | 165 | 1824 | 2640 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 98 | 177 | 1568 | 2832 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 24 | 178 | 384 | 2848 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 26 | 178 | 416 | 2848 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 29 | 178 | 464 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 30 | 178 | 480 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 33 | 178 | 528 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 34 | 178 | 544 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 37 | 178 | 592 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 38 | 178 | 608 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 41 | 178 | 656 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 42 | 178 | 672 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 45 | 178 | 720 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 46 | 178 | 736 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 49 | 178 | 784 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 50 | 178 | 800 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 76 | 178 | 1216 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 77 | 178 | 1232 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 78 | 178 | 1248 | 2848 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 79 | 178 | 1264 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 80 | 178 | 1280 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 81 | 178 | 1296 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 84 | 178 | 1344 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 85 | 178 | 1360 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 86 | 178 | 1376 | 2848 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 87 | 178 | 1392 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 88 | 178 | 1408 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 89 | 178 | 1424 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 92 | 178 | 1472 | 2848 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 93 | 178 | 1488 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 94 | 178 | 1504 | 2848 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 95 | 178 | 1520 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 96 | 178 | 1536 | 2848 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 97 | 178 | 1552 | 2848 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 24 | 179 | 384 | 2864 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 26 | 179 | 416 | 2864 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 27 | 179 | 432 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 28 | 179 | 448 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 29 | 179 | 464 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 34 | 179 | 544 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 35 | 179 | 560 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 36 | 179 | 576 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 37 | 179 | 592 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 42 | 179 | 672 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 43 | 179 | 688 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 44 | 179 | 704 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 45 | 179 | 720 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 50 | 179 | 800 | 2864 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 78 | 179 | 1248 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 79 | 179 | 1264 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 86 | 179 | 1376 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 87 | 179 | 1392 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 94 | 179 | 1504 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 95 | 179 | 1520 | 2864 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 14 | 180 | 224 | 2880 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 15 | 180 | 240 | 2880 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 66 | 180 | 1056 | 2880 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 15 | 181 | 240 | 2896 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 17 | 181 | 272 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 22 | 181 | 352 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 52 | 181 | 832 | 2896 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 53 | 181 | 848 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 54 | 181 | 864 | 2896 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 55 | 181 | 880 | 2896 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 56 | 181 | 896 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 57 | 181 | 912 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 60 | 181 | 960 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 61 | 181 | 976 | 2896 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 62 | 181 | 992 | 2896 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 63 | 181 | 1008 | 2896 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 64 | 181 | 1024 | 2896 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 65 | 181 | 1040 | 2896 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 66 | 181 | 1056 | 2896 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 17 | 182 | 272 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 18 | 182 | 288 | 2912 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 19 | 182 | 304 | 2912 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 20 | 182 | 320 | 2912 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 21 | 182 | 336 | 2912 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 22 | 182 | 352 | 2912 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 54 | 182 | 864 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 55 | 182 | 880 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 56 | 182 | 896 | 2912 | `fila_flotante` |
| Final Fall Act 1 | B | 62 | 182 | 992 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 63 | 182 | 1008 | 2912 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 64 | 182 | 1024 | 2912 | `fila_flotante` |
| Final Fall Act 1 | B | 19 | 183 | 304 | 2928 | `fila_flotante` |
| Final Fall Act 1 | B | 20 | 183 | 320 | 2928 | `fila_flotante` |
| Final Fall Act 1 | B | 68 | 183 | 1088 | 2928 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 69 | 183 | 1104 | 2928 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 70 | 183 | 1120 | 2928 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 71 | 183 | 1136 | 2928 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 72 | 183 | 1152 | 2928 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 73 | 183 | 1168 | 2928 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 70 | 184 | 1120 | 2944 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 71 | 184 | 1136 | 2944 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 44 | 191 | 704 | 3056 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 44 | 192 | 704 | 3072 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 8 | 193 | 128 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 44 | 193 | 704 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 84 | 193 | 1344 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 85 | 193 | 1360 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 86 | 193 | 1376 | 3088 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 89 | 193 | 1424 | 3088 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 90 | 193 | 1440 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 93 | 193 | 1488 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 94 | 193 | 1504 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 97 | 193 | 1552 | 3088 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 98 | 193 | 1568 | 3088 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 8 | 194 | 128 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 9 | 194 | 144 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 10 | 194 | 160 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 11 | 194 | 176 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 12 | 194 | 192 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 13 | 194 | 208 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 14 | 194 | 224 | 3104 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 36 | 194 | 576 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 37 | 194 | 592 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 38 | 194 | 608 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 39 | 194 | 624 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 40 | 194 | 640 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 41 | 194 | 656 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 42 | 194 | 672 | 3104 | `fila_izquierda_y_derecha + fila_flotante` |
| Final Fall Act 1 | B | 44 | 194 | 704 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 48 | 194 | 768 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 49 | 194 | 784 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 50 | 194 | 800 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 51 | 194 | 816 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 53 | 194 | 848 | 3104 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 54 | 194 | 864 | 3104 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 85 | 194 | 1360 | 3104 | `fila_flotante` |
| Final Fall Act 1 | B | 86 | 194 | 1376 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 87 | 194 | 1392 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 88 | 194 | 1408 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 89 | 194 | 1424 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 90 | 194 | 1440 | 3104 | `fila_flotante` |
| Final Fall Act 1 | B | 93 | 194 | 1488 | 3104 | `fila_flotante` |
| Final Fall Act 1 | B | 94 | 194 | 1504 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 95 | 194 | 1520 | 3104 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 96 | 194 | 1536 | 3104 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 97 | 194 | 1552 | 3104 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 11 | 195 | 176 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 12 | 195 | 192 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 13 | 195 | 208 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 39 | 195 | 624 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 40 | 195 | 640 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 41 | 195 | 656 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 50 | 195 | 800 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 51 | 195 | 816 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 52 | 195 | 832 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 53 | 195 | 848 | 3120 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 87 | 195 | 1392 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 88 | 195 | 1408 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 95 | 195 | 1520 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 96 | 195 | 1536 | 3120 | `fila_flotante` |
| Final Fall Act 1 | B | 72 | 196 | 1152 | 3136 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 72 | 197 | 1152 | 3152 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 73 | 197 | 1168 | 3152 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 74 | 197 | 1184 | 3152 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 75 | 197 | 1200 | 3152 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 1 | B | 76 | 197 | 1216 | 3152 | `fila_hueco_interno` |
| Final Fall Act 1 | B | 77 | 197 | 1232 | 3152 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 78 | 197 | 1248 | 3152 | `fila_izquierda_y_derecha` |
| Final Fall Act 1 | B | 75 | 198 | 1200 | 3168 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 76 | 198 | 1216 | 3168 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 1 | B | 77 | 198 | 1232 | 3168 | `fila_flotante` |
| Final Fall Act 2 | A | 289 | 13 | 4624 | 208 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 289 | 14 | 4624 | 224 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 225 | 17 | 3600 | 272 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 395 | 35 | 6320 | 560 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 21 | 48 | 336 | 768 | `fila_flotante` |
| Final Fall Act 2 | A | 96 | 68 | 1536 | 1088 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 96 | 69 | 1536 | 1104 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 235 | 71 | 3760 | 1136 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 103 | 72 | 1648 | 1152 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 235 | 72 | 3760 | 1152 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 325 | 74 | 5200 | 1184 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 325 | 75 | 5200 | 1200 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 325 | 76 | 5200 | 1216 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 325 | 77 | 5200 | 1232 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 594 | 77 | 9504 | 1232 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 325 | 78 | 5200 | 1248 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 594 | 78 | 9504 | 1248 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 594 | 79 | 9504 | 1264 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 264 | 85 | 4224 | 1360 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 264 | 86 | 4224 | 1376 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 254 | 87 | 4064 | 1392 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 111 | 88 | 1776 | 1408 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 254 | 88 | 4064 | 1408 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 199 | 93 | 3184 | 1488 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 197 | 94 | 3152 | 1504 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 199 | 94 | 3184 | 1504 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 344 | 95 | 5504 | 1520 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 353 | 97 | 5648 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 354 | 97 | 5664 | 1552 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 355 | 97 | 5680 | 1552 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 373 | 97 | 5968 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 375 | 97 | 6000 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 376 | 97 | 6016 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 377 | 97 | 6032 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 378 | 97 | 6048 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 379 | 97 | 6064 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 380 | 97 | 6080 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 381 | 97 | 6096 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 383 | 97 | 6128 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 384 | 97 | 6144 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 385 | 97 | 6160 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 386 | 97 | 6176 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 387 | 97 | 6192 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 388 | 97 | 6208 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 389 | 97 | 6224 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 391 | 97 | 6256 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 392 | 97 | 6272 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 393 | 97 | 6288 | 1552 | `fila_flotante` |
| Final Fall Act 2 | A | 394 | 97 | 6304 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 203 | 98 | 3248 | 1568 | `fila_flotante` |
| Final Fall Act 2 | A | 353 | 98 | 5648 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 354 | 98 | 5664 | 1568 | `fila_flotante` |
| Final Fall Act 2 | A | 373 | 98 | 5968 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 375 | 98 | 6000 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 381 | 98 | 6096 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 383 | 98 | 6128 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 389 | 98 | 6224 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 391 | 98 | 6256 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 203 | 99 | 3248 | 1584 | `fila_flotante` |
| Final Fall Act 2 | A | 267 | 100 | 4272 | 1600 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 358 | 100 | 5728 | 1600 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 359 | 100 | 5744 | 1600 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | A | 360 | 100 | 5760 | 1600 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 265 | 101 | 4240 | 1616 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 266 | 101 | 4256 | 1616 | `fila_flotante` |
| Final Fall Act 2 | A | 267 | 101 | 4272 | 1616 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 359 | 101 | 5744 | 1616 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 360 | 101 | 5760 | 1616 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 398 | 103 | 6368 | 1648 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 399 | 103 | 6384 | 1648 | `fila_flotante` |
| Final Fall Act 2 | A | 400 | 103 | 6400 | 1648 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 401 | 103 | 6416 | 1648 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | A | 403 | 103 | 6448 | 1648 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 404 | 103 | 6464 | 1648 | `fila_flotante` |
| Final Fall Act 2 | A | 405 | 103 | 6480 | 1648 | `fila_flotante` |
| Final Fall Act 2 | A | 183 | 104 | 2928 | 1664 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 189 | 104 | 3024 | 1664 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 193 | 104 | 3088 | 1664 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 401 | 104 | 6416 | 1664 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 403 | 104 | 6448 | 1664 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 271 | 105 | 4336 | 1680 | `fila_flotante` |
| Final Fall Act 2 | A | 366 | 105 | 5856 | 1680 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 367 | 105 | 5872 | 1680 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 368 | 105 | 5888 | 1680 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 369 | 105 | 5904 | 1680 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | A | 370 | 105 | 5920 | 1680 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 371 | 105 | 5936 | 1680 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 367 | 106 | 5872 | 1696 | `fila_flotante` |
| Final Fall Act 2 | A | 368 | 106 | 5888 | 1696 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 369 | 106 | 5904 | 1696 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 257 | 111 | 4112 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 259 | 111 | 4144 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 261 | 111 | 4176 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 258 | 112 | 4128 | 1792 | `fila_flotante` |
| Final Fall Act 2 | A | 417 | 113 | 6672 | 1808 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 418 | 113 | 6688 | 1808 | `fila_flotante` |
| Final Fall Act 2 | A | 419 | 113 | 6704 | 1808 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 420 | 113 | 6720 | 1808 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 422 | 113 | 6752 | 1808 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | A | 423 | 113 | 6768 | 1808 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 424 | 113 | 6784 | 1808 | `fila_flotante` |
| Final Fall Act 2 | A | 420 | 114 | 6720 | 1824 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 421 | 114 | 6736 | 1824 | `fila_flotante` |
| Final Fall Act 2 | A | 422 | 114 | 6752 | 1824 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 349 | 120 | 5584 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 350 | 120 | 5600 | 1920 | `fila_flotante` |
| Final Fall Act 2 | A | 351 | 120 | 5616 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 352 | 120 | 5632 | 1920 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | A | 354 | 120 | 5664 | 1920 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 355 | 120 | 5680 | 1920 | `fila_flotante` |
| Final Fall Act 2 | A | 356 | 120 | 5696 | 1920 | `fila_flotante` |
| Final Fall Act 2 | A | 357 | 120 | 5712 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 358 | 120 | 5728 | 1920 | `fila_flotante` |
| Final Fall Act 2 | A | 360 | 120 | 5760 | 1920 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 362 | 120 | 5792 | 1920 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 364 | 120 | 5824 | 1920 | `fila_flotante` |
| Final Fall Act 2 | A | 365 | 120 | 5840 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | A | 352 | 121 | 5632 | 1936 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 354 | 121 | 5664 | 1936 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | A | 360 | 121 | 5760 | 1936 | `fila_hueco_interno` |
| Final Fall Act 2 | A | 362 | 121 | 5792 | 1936 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 289 | 13 | 4624 | 208 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 289 | 14 | 4624 | 224 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 225 | 17 | 3600 | 272 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 395 | 35 | 6320 | 560 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 21 | 48 | 336 | 768 | `fila_flotante` |
| Final Fall Act 2 | B | 96 | 68 | 1536 | 1088 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 96 | 69 | 1536 | 1104 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 235 | 71 | 3760 | 1136 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 103 | 72 | 1648 | 1152 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 235 | 72 | 3760 | 1152 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 325 | 74 | 5200 | 1184 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 325 | 75 | 5200 | 1200 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 325 | 76 | 5200 | 1216 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 325 | 77 | 5200 | 1232 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 594 | 77 | 9504 | 1232 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 325 | 78 | 5200 | 1248 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 594 | 78 | 9504 | 1248 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 594 | 79 | 9504 | 1264 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 264 | 85 | 4224 | 1360 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 264 | 86 | 4224 | 1376 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 254 | 87 | 4064 | 1392 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 111 | 88 | 1776 | 1408 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 254 | 88 | 4064 | 1408 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 188 | 94 | 3008 | 1504 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 344 | 95 | 5504 | 1520 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 353 | 97 | 5648 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 354 | 97 | 5664 | 1552 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 355 | 97 | 5680 | 1552 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 373 | 97 | 5968 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 375 | 97 | 6000 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 376 | 97 | 6016 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 377 | 97 | 6032 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 378 | 97 | 6048 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 379 | 97 | 6064 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 380 | 97 | 6080 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 381 | 97 | 6096 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 383 | 97 | 6128 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 384 | 97 | 6144 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 385 | 97 | 6160 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 386 | 97 | 6176 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 387 | 97 | 6192 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 388 | 97 | 6208 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 389 | 97 | 6224 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 391 | 97 | 6256 | 1552 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 392 | 97 | 6272 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 393 | 97 | 6288 | 1552 | `fila_flotante` |
| Final Fall Act 2 | B | 394 | 97 | 6304 | 1552 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 203 | 98 | 3248 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 353 | 98 | 5648 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 354 | 98 | 5664 | 1568 | `fila_flotante` |
| Final Fall Act 2 | B | 373 | 98 | 5968 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 375 | 98 | 6000 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 381 | 98 | 6096 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 383 | 98 | 6128 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 389 | 98 | 6224 | 1568 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 391 | 98 | 6256 | 1568 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 191 | 99 | 3056 | 1584 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 358 | 100 | 5728 | 1600 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 359 | 100 | 5744 | 1600 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | B | 360 | 100 | 5760 | 1600 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 359 | 101 | 5744 | 1616 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 360 | 101 | 5760 | 1616 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 398 | 103 | 6368 | 1648 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 399 | 103 | 6384 | 1648 | `fila_flotante` |
| Final Fall Act 2 | B | 400 | 103 | 6400 | 1648 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 401 | 103 | 6416 | 1648 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | B | 403 | 103 | 6448 | 1648 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 404 | 103 | 6464 | 1648 | `fila_flotante` |
| Final Fall Act 2 | B | 405 | 103 | 6480 | 1648 | `fila_flotante` |
| Final Fall Act 2 | B | 401 | 104 | 6416 | 1664 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 403 | 104 | 6448 | 1664 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 271 | 105 | 4336 | 1680 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 366 | 105 | 5856 | 1680 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 367 | 105 | 5872 | 1680 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 368 | 105 | 5888 | 1680 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 369 | 105 | 5904 | 1680 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | B | 370 | 105 | 5920 | 1680 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 371 | 105 | 5936 | 1680 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 259 | 106 | 4144 | 1696 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 367 | 106 | 5872 | 1696 | `fila_flotante` |
| Final Fall Act 2 | B | 368 | 106 | 5888 | 1696 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 369 | 106 | 5904 | 1696 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 193 | 110 | 3088 | 1760 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 197 | 110 | 3152 | 1760 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 193 | 111 | 3088 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 195 | 111 | 3120 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 196 | 111 | 3136 | 1776 | `fila_flotante` |
| Final Fall Act 2 | B | 197 | 111 | 3152 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 203 | 111 | 3248 | 1776 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 417 | 113 | 6672 | 1808 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 418 | 113 | 6688 | 1808 | `fila_flotante` |
| Final Fall Act 2 | B | 419 | 113 | 6704 | 1808 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 420 | 113 | 6720 | 1808 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 422 | 113 | 6752 | 1808 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | B | 423 | 113 | 6768 | 1808 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 424 | 113 | 6784 | 1808 | `fila_flotante` |
| Final Fall Act 2 | B | 420 | 114 | 6720 | 1824 | `fila_izquierda_y_derecha + fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 421 | 114 | 6736 | 1824 | `fila_flotante` |
| Final Fall Act 2 | B | 422 | 114 | 6752 | 1824 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 261 | 117 | 4176 | 1872 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 265 | 117 | 4240 | 1872 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 271 | 117 | 4336 | 1872 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 261 | 118 | 4176 | 1888 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 263 | 118 | 4208 | 1888 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 265 | 118 | 4240 | 1888 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 271 | 118 | 4336 | 1888 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 349 | 120 | 5584 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 350 | 120 | 5600 | 1920 | `fila_flotante` |
| Final Fall Act 2 | B | 351 | 120 | 5616 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 352 | 120 | 5632 | 1920 | `fila_izquierda_y_derecha + fila_hueco_interno` |
| Final Fall Act 2 | B | 354 | 120 | 5664 | 1920 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 355 | 120 | 5680 | 1920 | `fila_flotante` |
| Final Fall Act 2 | B | 356 | 120 | 5696 | 1920 | `fila_flotante` |
| Final Fall Act 2 | B | 357 | 120 | 5712 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 358 | 120 | 5728 | 1920 | `fila_flotante` |
| Final Fall Act 2 | B | 360 | 120 | 5760 | 1920 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 362 | 120 | 5792 | 1920 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 364 | 120 | 5824 | 1920 | `fila_flotante` |
| Final Fall Act 2 | B | 365 | 120 | 5840 | 1920 | `fila_izquierda_y_derecha` |
| Final Fall Act 2 | B | 352 | 121 | 5632 | 1936 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 354 | 121 | 5664 | 1936 | `fila_flotante + fila_hueco_interno` |
| Final Fall Act 2 | B | 360 | 121 | 5760 | 1936 | `fila_hueco_interno` |
| Final Fall Act 2 | B | 362 | 121 | 5792 | 1936 | `fila_hueco_interno` |
