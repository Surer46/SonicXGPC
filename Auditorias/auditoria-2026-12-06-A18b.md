# Auditoría A18b: parallax de Final Fall (dibujo y movimiento)

- Auditor: orquestador (Claude Opus 5.5). Bloque de dibujo, sin física del jugador.
- Ejecutor: Claude Sonnet 5.5 (`flujo`, rama `anim`, commits ec33e5d..4d1c101).
- Veredicto: **ACEPTADO**, se fusiona a `main`.

## Revisión

- `level_parallax.gd` reproduce la fórmula del encargo (F += G, J, K, X con `fmod` de signo del dividendo, Y = K ± AltY según el acto) y el ancho de caja `((H / A) + 2) * A`.
- Contrasté con el volcado de eventos F9 `#2207`-`#2210` y F10 `#2174`-`#2185`: tablas de visibilidad, pasos, topes y el reinicio conjunto de `hp1.2` y `hp1. 7` coinciden.
- `level.gd` solo gana `signal ticked`, emitida al final de `tick()`. Sin efecto en la física.
- Las constantes nuevas viven en `physics_constants.gd`. Reutiliza el cargador de imágenes de `LevelDecor`; no hay cargador duplicado.
- `final_fall_1.gd`: el parallax solo se crea con `p_decor = true` y se conecta a `level.ticked`.
- Pruebas (11 nuevas): valores esperados calculados a mano, rango de X con `J - izq` negativo, visibilidad en los dos actos, Y animada con su tope, layout inválido, integración en la escena y fugas.

## Suite

`tests/correr_pruebas.ps1` en `anim`: Godot 396 pruebas, 0 fallos; Python 68, OK. `RESULTADO: OK`.

## Observaciones (no bloquean)

- La desviación de la prueba d) (`X` puede valer `cam_x - A` por el truncado) es correcta y la caja sigue cubriendo la vista.
- F10 `#1899` (grupo 209): `ff2. 6` resta 0,25 a su Y por tick mientras Y > -240 y se queda en -240, sin condición de `background`. No se portó porque el encargo limitaba la Y animada a `#2179`-`#2185`. Se añade cuando exista la escena de Final Fall 2.
- Las demás dudas quedan en `docs/DECISIONES.md`, sección A18b, para revisarlas en video: 142/143, `aspect`, truncado, orden entre piezas, reaparición y ancho de vista.
- Sin revisión visual: falta comparar en video con el original.
