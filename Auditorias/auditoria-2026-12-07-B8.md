# Auditoría B8: orden de dibujo del decorado y datos del HUD

- Auditor: orquestador. El código son 178 líneas en 2 archivos (exportador y pruebas). El resto son datos regenerados, comprobados por script. Sin física.
- Ejecutor: Gemini 4 Hydrogen High (rama `extract`, 1a60da5..9629546).
- Veredicto: **ACEPTADO**, se fusiona a `main`.

## Revisión

- **`draw_order`:** el orquestador quitó el campo con un script y comparó con `main`.
  - `act1.json` y `act2.json` quedan idénticos: solo se añadió el campo, y el orden e `id` de `objects` siguen intactos.
  - `draw_order` es único por capa.
- **Césped frente a follaje (A25):** en el `.mfa` el césped `Backdrop 57` (487) se dibuja delante del follaje `Backdrop object 28` (416). Confirma la causa de A25 con el dato del original.
- **`gui.json`:**
  - Trae las instancias del HUD de los frames 9 y 10 con su tipo, posición, capa y visibilidad.
  - `digits` de los `finalmask*` es `[53, 121, 2347, 2363 … 2369]`, igual que los glifos identificados a la vista en A26.
  - Posiciones del original: `GUI_ScoreTimeRings` (7, 5), `finalmaskscore` (120, 22), minutos (93, 38), segundos (111, 38), `finalmaskmilli` (120, 38), anillos (93, 54), vidas (57, 212), icono (10, 216).
- **Suite de la entrega:** 517 pruebas Godot y 70 Python, `RESULTADO: OK`.

## Pendiente (Ejecutor A)

- `LevelDecor` debe dibujar por `draw_order` y retirar la tabla de follaje de A25.
- `LevelHud` debe tomar las posiciones de `gui.json` en lugar de las estimadas sobre el video.
- `finalmaskmilli` está en (120, 38), justo tras los segundos: hay que ver qué mostraba en el original. A26 dedujo que eran segundos.
| B8 | Gemini 4 Neon | `gemini-4-hydrogen-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `484e8459` | 285 849 · 6 710 860 | 6 min 26 s |

- **B8:** entrada 245 618, salida 40 231, razonamiento 19 955; estado `SUCCESS`, código 0; +277 -1 líneas en 3 archivos.
