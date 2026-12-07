# Auditoría A19a-bis: hallazgos de AUD-A19a y decisiones de Zuy sobre Fang

- Auditor: orquestador (bloque pequeño: 184 líneas, 5 archivos, sin física del jugador).
- Ejecutor: Claude Sonnet 5.5 (rama `anim`, f8930b2..c766c64).
- Veredicto: **ACEPTADO** con una corrección del orquestador, y se fusiona a `main`.

## Revisión

- Los 4 hallazgos de AUD-A19a están corregidos, cada uno con su prueba. Las mutaciones de los puntos 3 y 4 hacen fallar la prueba nueva.
- La regla de Zuy para `#75` (`crosses_start`) está bien implementada y probada por arriba y por abajo.
- Las filas de `DECISIONES.md` quedan marcadas con las respuestas de Zuy.

## Corrección del orquestador

- **Bloqueo:** el ejecutor avisó del riesgo y era real. Con la corrección de `#75`, un jugador sin control podía cruzar `fangboss` (`#76`) por encima de su caja. Entonces `stop_reached` nunca se activaba y `#78` lo seguía empujando a la derecha sin control.
- **Arreglo:** `#76` usa la misma regla que `#75`. Prueba nueva: `test_b_por_encima_de_fangboss_tambien_frena`. Con la regla vieja falla (`[true, false, false, false]` tras 600 ticks).
- `DECISIONES.md`: fila nueva de `#76` y la fila "Saltarse la pelea" marcada con la decisión de Zuy.

## Suite

`anim`: 424 pruebas Godot, 68 Python, `RESULTADO: OK`.

## Pendiente

- El ejecutor también avisó de que cualquier ruta que pase por la columna de `fangstart` por encima de la arena arranca la pelea. Hay que revisarlo en el mapa del Acto 1 cuando se pruebe en pantalla.
