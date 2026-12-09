# Auditoría A41b: ángulos de esquinas en el generador de colisión (2026-12-08)

Auditor: orquestador. El motor del jugador no cambia: `git diff main...nivel -- port/engine/player/ physics_constants.gd` está vacío. Los cambios son de datos y herramientas.
Ejecutor: Neon Medium, worktree `nivel`.

## Resultado: aprobado y fusionado junto con A41

- Cierra el bloqueo de AUD-A41. `_landing_angle` sale del motor, que vuelve a ser fiel a Sonic 2. La corrección pasa a `tools/fusion/build_collision.py`:
  - bordes de plataforma plana con ángulo 0x40/0xC0 pasan a 0x00;
  - bases de pared en L sobre suelo plano pasan a 0x00.
- Celdas cambiadas: Acto 1, 120 en la capa A y 121 en la B. Acto 2, 112 en la capa A y 114 en la B. Los loops quedan intactos: (235,134), (236,134) y los loops del Acto 2 conservan su ángulo.
- La regresión del Loop 3, en sus dos casos, queda en la suite, y su trayectoria es idéntica a la de main. La prueba de frenado ya pasa por `_land`, que era el hallazgo 2. Hay prueba de Python del generador.
- La sonda de 296 esquinas del Acto 1 pasa de 214 fallos a 0 en esquinas. Quedan 2 falsos positivos que la auditoría ya había clasificado.
- La mutación de la post-pasada hace fallar 4 de 7 pruebas.
- Suite en main tras la fusión: 665 pruebas de Godot y 72+4 de Python OK. Los hashes de replay no cambian.
- El conflicto en DECISIONES (secciones A39/A36 frente a A41b) se resolvió conservando ambas.

## Pendiente para Zuy

- Escalón en (5446, 1631) y corona del arco del Loop 1 ((9207, 619) y (9290, 657)): frenan a Sonic en seco. Hay que comprobar si vienen del original.
