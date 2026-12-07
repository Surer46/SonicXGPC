# Auditoría A19c: anillo gigante fuera del mapa del Acto 2 movido

- Auditor: orquestador (bloque pequeño: 184 líneas en 6 archivos, la mayoría pruebas; sin física del jugador).
- Ejecutor: Claude Sonnet 5.5 (rama `anim`, 8cfb5b9..8853777).
- Veredicto: **ACEPTADO**, se fusiona a `main`.

## Revisión

- La corrección vive en el port (regla 11b): `GIANT_RING_POSITION_FIXES` en `physics_constants.gd` (frame 10, id 4 → (7430, 225)). `object_loader.gd` la aplica antes del filtro de fuera del mapa. El layout JSON no cambia.
- El marcador Active 31 lee su X antes del filtro, así que el identificador 0 del acto 2 sigue asociado al anillo movido. Una prueba comprueba el toque del anillo en su nueva posición.
- Las filas A19b de `DECISIONES.md` quedan marcadas como decisiones de Zuy ("Sí, muévelo").
- `test_a20_escena_acto2.gd` ajusta el conteo de anillos gigantes cargados del Acto 2, que es coherente con el movimiento.

## Suite

`anim`: 455 pruebas Godot, 0 fallos. Python OK. `RESULTADO: OK`.

## Pendiente

- Nada nuevo.
