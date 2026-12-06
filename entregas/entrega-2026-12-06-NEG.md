# Entrega NEG — Cruce de condiciones negadas F9/F10 con A9–A16 (2026-12-06)

Rama: `nivel`, worktree `C:\ProyectosNE\SXGPC-wt\nivel`.

## Archivos creados y modificados (regla 12)

Creados:
- `entregas/cruce-negadas-2026-12-06.md`
- `entregas/entrega-2026-12-06-NEG.md`

Modificados:
- `tests/fusion/test_mfa_reader.py`: nuevo método `TestRealMFA.test_final_fall_negated_conditions_other_flags` al final.
- `docs/DECISIONES.md`: sección nueva `## Condiciones negadas mal leídas en A9–A16 (bloque NEG, 2026-12-06)` al final (6 filas `ERROR`, todas con `- [ ] Orquestador`).

Sin tocar: `port/`, `tools/`, `docs/eventos/`, `original/`, `decompiled/`, `entregas/auditoria-*.md`.

## Recuento por clase y frame

- Total `docs/eventos/negadas-f9-f10.txt`: **152** (`F9`: 72, `F10`: 80).
- `OK`: **26** (`F9`: 12, `F10`: 14; incluye `F10 #2204/#2205` de A8 por aparecer en `final-fall-a16.txt` y `DECISIONES.md`).
- `ERROR`: **6** (`F9`: 3, `F10`: 3) — todos en A9:
  - `Frog` (`port/engine/objects/frog.gd:65-66`): `F9 #1625`, `F9 #1626`, `F10 #1540`, `F10 #1541` (`!Mantis Badnik animation(5)` leído positivo; gira solo saltando en vez de en suelo).
  - `Motobug` (`port/engine/objects/motobug.gd:53-62`): `F9 #2174`, `F10 #2101` (`!HazardEnemy_Test 2 animation(1)` leído positivo; muere al atacar parado en vez de en movimiento).
- `DUDA`: **0**.
- `NO PORTADO`: **120** (`F9`: 57, `F10`: 63).

## Prueba de integración y mutación (paso 4)

- Prueba añadida: `TestRealMFA.test_final_fall_negated_conditions_other_flags` en `tests/fusion/test_mfa_reader.py`.
- Condición conocida no negada elegida de `docs/eventos/final-fall-a16.txt`: **F9 Event `#2212`** `[G225(Group 225)]` (`C: Player (ot=2, code=-4) [Obj('inside')]`), verificada con `c.other_flags & 0x01 == 0`.
- Mutación temporal (`neg_flag = 0x01` cambiado a `0x02`): `python -I -m unittest discover -s tests\fusion -t . -p "test_mfa_reader.py" -k test_final_fall_negated_conditions_other_flags` falla con `AssertionError: 0 != 72` (`Ran 1 test in 0.167s`, `FAILED (failures=1)`). Revertida a `0x01`.

## Suite completa

Comando: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1`
- Godot: `325 pruebas, 0 fallos` (`OK`).
- Python (`tests/fusion`): `Ran 64 tests in 79.440s` (`OK`).
- Resumen: `RESULTADO: OK`. (Wrapper PowerShell devolvió código 1 por `ERROR:` esperado de `push_error` en stderr bajo `2>&1`; `correr_pruebas.ps1` terminó con `RESULTADO: OK`).

## Dudas

Ninguna (`0` dudas).
