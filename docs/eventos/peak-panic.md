# Peak Panic: guía de actos (T147 / A156)

> **ESTADO: BLOQUEADA E INCOMPLETA. No sirve todavía para portar la zona.**
> El ejecutor no tuvo permiso de lectura sobre `C:/ProyectosNE/SXGPC/.scratch/pp/`
> (`ev11.txt`, `ev12.txt`, `frame11.json`, `frame12.json`). No se leyó ningún evento ni layout.
> Lo de abajo sale solo de archivos ya presentes en el repositorio. Ningún número de evento
> se ha comprobado contra el volcado.

## Datos comprobados en el repositorio

| Dato | Acto 1 (frame 11) | Acto 2 (frame 12) | Fuente |
|---|---|---|---|
| Tamaño del frame | 15000 × 2000 | 30000 × 6000 | `docs/INVENTARIO.md` |
| Agua | nivel 1648 | 7000 si x ≤ 14599; 5285 si x ≥ 14601 (`G9 #277`, `#278`) | `port/assets/water/water.json` |
| Superficie del agua | `General_Water_Horizon` | `General_Water_Horizon` | `water.json` |

Acto 2, agua (`water.json`, `notes`):

- A la izquierda de x = 14600 está la pendiente de snowboard, seca (el nivel 7000 queda bajo el frame). Sonic empieza en x = 13.
- A la derecha está la cueva de hielo inundada. Knuckles empieza en x = 14878.

Física bajo el agua: valores de Sonic 2/3 en todos los actos (`docs/DECISIONES.md`, Zuy 2026-12-04).

Animaciones del jugador para snowboard (`docs/INVENTARIO.md`): 33 plano, 34 bajada, 35 bajada pronunciada, 36 subida, 37 salto o truco.

## Sin confirmar (requiere el volcado)

Para los dos actos falta todo lo siguiente, con sus números de evento:

- Inicio de Sonic, Tails y Knuckles (las X de arriba vienen de una nota de extracción, no de los eventos).
- Límites de cámara.
- Parallax y fondos.
- Música y sonidos.
- Transiciones.
- Jefe.
- Fin de acto.
- Secretos y anillos gigantes.
- Qué eventos son idénticos a los de Final Fall y cuáles cambian.

## Defectos del original ya registrados

| Acto | Defecto | Corrección | Estado |
|---|---|---|---|
| 2 | `E#4` fija el agua en 5797 y `G9` la sobrescribe en el mismo tick; 5797 no se ve nunca. | El port usa solo los dos tramos por X. | Decidido por el orquestador (`docs/DECISIONES.md`). |
| 2 | En x = 14600 exacto no se cumple ningún tramo. | Se mantiene el último objetivo. | Decidido por el orquestador (`docs/DECISIONES.md`). |

No se han buscado defectos nuevos.
