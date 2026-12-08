# Auditoría B9: arte nuevo del HUD (pausa, apóstrofo, iconos de efectos)

- Auditor: orquestador. El código son 472 líneas del generador y 92 de prueba; el resto son 16 PNG con sus `.import`. Sin física.
- Ejecutor: Gemini 4 Neon Medium (rama `extract`, dd6fe39..b05669b). Es el primer bloque de diseño asignado a Neon por Zuy.
- Veredicto: **ACEPTADO**, se fusiona a `main`.

## Revisión

- `tools/hud_art/make_hud_art.py` genera el arte de forma reproducible: la prueba comprueba que da los mismos bytes en dos corridas, que solo hay alfa 0 o 255 y los tamaños.
- Medidas de la referencia (512 × 288, factor 1,2):
  - pausa de 16 × 16, que pasa a 14 × 14;
  - iconos de 16 × 14 con un paso de 18 px;
  - barra de 24 × 152.
  Coinciden con A29b.
- Hoja de contacto a ×8 (`.scratch/b9_arte.png` de `extract`), revisada por el orquestador. Pausa, apóstrofo y 7 iconos encendidos y apagados, con el estilo de la referencia y sin copiar sus píxeles.
- `hud_layouts.json` apunta a los PNG y conserva los campos anteriores, así que el motor todavía no los usa. Lo conecta el Ejecutor A (lista exacta en la entrega).
- Suite de la entrega: 551 pruebas Godot y 70 Python, en verde. Las 4 pruebas de `tests/hud_art` no las corría `correr_pruebas.ps1`. El orquestador lo amplía en `main` para que las incluya.

## Pendiente

- Conectar los PNG en `hud_plate.gd` y `level_hud.gd`, y adaptar `_lit()` en `test_a29`: Ejecutor A.
- La barra de la referencia tiene iconos propios de Sonic XG que el port no tiene: 10 anillos, pluma (`Monitor_Feather`) y 1UP. Además le falta uno sin identificar. Por otro lado, el port añade los escudos elementales y el súper. Decide Zuy qué conjunto lleva la barra.
