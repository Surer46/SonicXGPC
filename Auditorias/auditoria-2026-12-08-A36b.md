# Auditoría A36b: correcciones de la auditoría de A36 (2026-12-08)

Auditor: orquestador. Revisión de correcciones sobre una auditoría de Neon High.
Ejecutores: DeepSeek, cortado por el límite de uso gratuito; terminó Neon Medium.

## Resultado: aprobado y fusionado junto con A36

- Hallazgo 1 (bloqueaba), destello del boost: `CanvasItemMaterial` compartido con `BLEND_MODE_ADD`. La mutación hace fallar 2 pruebas.
- Hallazgo 2 (bloqueaba), escudos: los 4 se ocultan con la invencibilidad (decisión de Zuy) y `Shield_Normal` tiene alfa (128-75)/128. La mutación hace fallar 1 prueba.
- Hallazgos 3 a 6: poda de jugadores quitados, jugador capturado, pruebas por fases, #50 y #51 portados (decisión del orquestador), pulso 16*t y constantes con nombre.
- DeepSeek dejó una mutación aplicada (blend MIX) al cortarse. El orquestador la revirtió antes de reanudar.
- El conflicto en DECISIONES (secciones A35 a A39 contra A36) se resolvió conservando ambas.
- Suite en main tras la fusión: 658 pruebas de Godot, Python OK.

## Pendiente para Zuy

- ¿Se ocultan los escudos y la invencibilidad al empezar a ahogarse, o solo al morir?
