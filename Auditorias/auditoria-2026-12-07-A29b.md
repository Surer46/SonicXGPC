# Auditoría A29b: placas y barra de efectos con tramado en malla

- Auditor: orquestador. Bloque pequeño: 338 líneas en 5 archivos, la mayor parte pruebas, medidas y entrega. Solo dibujo.
- Ejecutor: Claude Sonnet 5.5 (rama `anim`, bc254c8..d13562e).
- Veredicto: **ACEPTADO**, se fusiona a `main`.

## Revisión

- Medidas de la referencia anotadas en `DECISIONES.md` (A29): damero de 1 px (gris 404040 y negro), contorno negro, extremos redondeados y alturas.
- La barra de efectos usa el mismo tramado, como pidió Zuy. Pasa de 20 × 124 a 24 × 152, medida en las capturas de 512 × 288.
- Los valores viven en `hud_layouts.json` (`estilos.placa` y `estilos.barra`, tipo `malla`).
- El separador de minutos sigue siendo `'` (decisión de Zuy).
- Pruebas: damero, contorno, apilado de las placas y damero de la barra. La mutación (relleno liso) hace fallar la prueba. El hash del replay no cambia (134400618).
- Revisión visual del orquestador: `--write-movie` a 427 × 240 con `--hud movil` y `--hud pc`, y comparación ×6 con `ref_ui/13`.
  - La malla, el contorno y las placas pegadas coinciden con la referencia.
  - La barra lleva el mismo tramado.

## Suite

`anim`: 551 pruebas Godot, 0 fallos; 70 Python OK.

## Pendiente

- Arte opcional de Zuy: si dibuja la placa como PNG, sustituye al dibujo por código.
