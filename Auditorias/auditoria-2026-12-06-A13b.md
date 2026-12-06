# Auditoría A13b (orquestador), 2026-12-06

- **Bloque:** A13b, hallazgos 1-6 de AUD-A13 (Ejecutor B, worktree `nivel`, base 2f7b503).
- **Commits:** c4f563a, e87dc8a, 732c384, 1c5cab5, 5950c91, 7742aa3; entrega 70af739.
- **Tamaño:** 5 archivos, +323/−38, sin física del jugador: la audito yo.

## Revisión por hallazgo

1. **Hotspot.** La prueba usa Active object 7 (4974, 2005) y Backdrop 33 (−657, −498). La entrega reporta las dos mutaciones (sin resta y resta también en Backdrop) detectadas. OK.
2. **Prueba e).** Instancia `final_fall_1.tscn` en el árbol, espera aterrizaje, `ReplayInput` de 120 ticks (derecha + salto), exige cambio de X y salto, y compara posición y cámara con y sin decorado. Conserva el chequeo de `HumanInput` por defecto. OK.
3. **Capas por nombre.** `LAYER_SPEC` por nombre, solo capas con `exported == true` (default false), aviso único por nombre desconocido. En `act1.json` la capa 4 ("Object Composition Layer") está exportada pero no tiene decorado, así que no dispara aviso. OK.
4. **Pruebas de Quick Backdrop, aviso único, exclusión de capa y fondo.** Presentes. OK.
5. **`decor.build`.** `final_fall_1.gd` revisa el bool y avisa. Números de carga anotados para la Fase 6. OK.
6. **DECISIONES.** Fila de Active 75 apunta a B6, duplicado de Backdrop 38 anotado, fila de Quick Backdrop retirada. OK.

## Merge

- `nivel` en `main` con conflicto en `docs/DECISIONES.md` contra A11: se conservan las dos secciones.
- Suite en `main` tras el merge: 298 Godot, 0 fallos; 63 Python OK.

## Pendiente

- Pregunta para Zuy: `MiddleFront` (capa 2, hoy z −1), ¿detrás o delante del jugador?

**Veredicto:** aceptado y fusionado.
