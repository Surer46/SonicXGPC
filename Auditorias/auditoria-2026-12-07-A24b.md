# Auditoría A24b: vista 16:9 de 427 × 240 y ajustes de AUD-A24

- Auditor: orquestador. Bloque pequeño: 325 líneas en 11 archivos, casi todo pruebas, documentos y un replay de prueba. El código cambia unas 30 líneas. Sin física.
- Ejecutor: Claude Sonnet 5.5 (rama `anim`, 9ea6809..ea678aa).
- Veredicto: **ACEPTADO**, se fusiona a `main`.

## Revisión

- `ScreenMode.ASPECT_16_9` pasa a 427 × 240 y `project.godot` a 427 × 240, con ventana de 1281 × 720. El 4:3 se queda en 320 × 224.
- La cámara vertical ya leía el alto de la vista; la nueva `test_b_camara_vertical` lo fija con 240 y con 224.
- Cada 224/112 (y `$E0`) está clasificado. Solo cambian la definición del modo y comentarios.
- Replays:
  - `ff1-ejemplo.sxr` (320 × 224) y un replay nuevo de 427 × 224 grabado con el código anterior dan `REPLAY OK` con su propia pantalla;
  - el replay de 427 × 224 vive en `port/engine/tests/`.
- `port/tests/runner.gd` redirige `ScreenMode.config_path` una sola vez para toda la suite. Toca el runner, que está fuera de los límites de A24, pero el punto 2 lo pedía. Aceptado.
- Comprobación real que el ejecutor no pudo hacer, porque se le denegó el permiso:
  - el orquestador creó `C:\Users\hiver\AppData\Roaming\Godot\app_userdata\Sonic XG+ Classic\settings.cfg` con `aspect="4:3"` (antes no existía);
  - corrió la suite: 499 pruebas, 0 fallos;
  - borró el archivo y comprobó que ya no está.
- Revisión visual del orquestador: `--write-movie --resolution 427x240` del replay de ejemplo con `screen 427 240` da `REPLAY OK` y cuadros de 427 × 240. Ticks 239 y 1205 correctos. En el tick 920 sigue el césped bajo la colisión en el valle, que corrige A25.

## Suite

`anim`: 499 pruebas Godot, 0 fallos; Python OK.

## Pendiente

- Filas A24b de `DECISIONES.md`:
  - cámara vertical con 240 (bias 104);
  - última fila del parallax del Acto 2 con `background` 2 (sin ver).
- Siguen abiertas las dos filas de A24 para Zuy.
