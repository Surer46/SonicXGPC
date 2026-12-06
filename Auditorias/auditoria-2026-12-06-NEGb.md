# Auditoría NEGb (orquestador, bloque pequeño)

Bloque: Frog y Motobug con sus condiciones negadas (F9 `#1625/#1626`, `#2174`; F10 `#1540/#1541`, `#2101`). Commit `86a448a` en `nivel`.

## Revisión

- `frog.gd`: gira hacia el jugador más cercano en reposo y en el suelo sin atacar (flag 3 apagado y animación distinta de 5); ya no gira durante el salto. La rama de ataque vuelve antes del giro, así que tampoco gira mientras ataca. Coincide con `#1625/#1626` negadas.
- `motobug.gd`: en movimiento y atacando, muere (+100, sin cadena). Parado no muere: invierte la velocidad (`#2172`) y hace de bumper (`#2173`). El invencible lo destruye en cualquier estado (`#2171`). Coincide con `#2174` negada.
- Pruebas de `test_a9_badniks.gd` actualizadas. Hay 3 mutaciones documentadas en la entrega y todas hacen fallar alguna prueba.
- Las filas de `docs/DECISIONES.md` quedaron marcadas como "Corregido en NEGb".
- Suite en `nivel` y en `main` tras el merge: RESULTADO: OK.

## Uso del ejecutor

| Bloque | Ejecutor | Modelo y esfuerzo | Tokens (total · caché) | Duración |
|---|---|---|---|---|
| NEGb | Gemini 4 Hydrogen | `gemini-4-hydrogen-high` (high) | 202 780 · 2 831 408 | 6 min 52 s |

## Veredicto

Aceptado y fusionado a `main`.
