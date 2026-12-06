# Auditoría A18a / A18a-bis (orquestador, 2026-12-06)

Bloque: A18a, completado en A18a-bis. Ejecutor A (Claude `sonnet[1m]`), rama `anim`.
Exporta las piezas de parallax (KcBoxB) de Final Fall a una lista `parallax` en los layouts y copia sus imágenes.
Auditada por el orquestador: es sobre todo datos, unas 210 líneas de código en 3 archivos y sin física del jugador.

## Revisado

- **`decode_kcboxb`** lee ancho (u16 @0), alto (u16 @2) e imagen (u32 @20), los tres confirmados. `flags_raw` y `colors_raw` se exportan crudos y marcados como sin confirmar. No interpreta lo que viene después de @24.
- **`extract_parallax_setup`** toma D, E, F y G de la acción 31 en el evento #236 (frame 9) y en el #162 (frame 10).
  - Falla si un valor no es constante o si a alguna pieza no le asigna nada.
  - Los valores que no se asignan quedan en `null`.
- **`build_act_layout`:**
  - Las piezas `reason='parallax'` salen de `skipped` y pasan a `parallax`, en el orden de instancias del frame.
  - La conservación de instancias cuenta `parallax`.
- **Integridad de los layouts.** Comparé el antes y el después con `cmp_layout.py`:
  - En los dos actos solo cambian `skipped`, `notes` y la clave nueva `parallax`.
  - `decor` y `objects` no cambian.
  - Las entradas de `skipped` que no son parallax son idénticas.
- **Conteos:**
  - Acto 1: 1312 decor + 432 objects + 12 parallax + 485 skipped = 2241.
  - Acto 2: 1090 decor + 407 objects + 19 parallax + 438 skipped = 1954.
- **`export_final_fall`:**
  - Añade la imagen de KcBoxB a las de cada objeto.
  - Importa `export_layout` dentro de la función para evitar el import circular.
  - `manifest.json` pasa de 2957 a 2976 imágenes y solo suma entradas.
- **Pruebas en `test_layout.py`:** comprueban hp1. 3 del Acto 2 con D = 0.9, que todas las imágenes existan, y el determinismo de la regeneración.

## Corregido por el orquestador (c539a75)

- **INVENTARIO** seguía con 497/457 skipped. Ahora dice 12 + 485 (369 nombres) en el Acto 1 y 19 + 438 (353 nombres) en el Acto 2.
- **Los 19 `.png.import`** que genera Godot quedan en el repo, como los del resto de imágenes de `final_fall/images`.

## Dudas abiertas para Zuy (en DECISIONES)

- Ocho piezas tienen una imagen de distinto tamaño que su caja (por ejemplo Piece 15: caja de 568x36 e imagen de 284x33). Falta saber si KcBoxB las repite en mosaico, las recorta o las estira.
- El signo de hp1. 3 en el Acto 2 (Y = K + AltVal Y en el frame 9 y K − AltVal Y en el frame 10) y los factores D del Acto 2.
- No se sabe qué significan `flags_raw`, `colors_raw` ni `expr_115`.

## Suite

La rama `anim` da RESULTADO: OK con Godot y Python.
