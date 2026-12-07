`ff1-ejemplo.sxr`: 20 s del Acto 1 generados por `port/engine/tests/test_a22_replays.gd` (regenerar: `godot --headless --path port --script res://tests/runner.gd -- --generar-replay-ejemplo`). Está grabado en 4:3 (`screen 320 224`).

## Capturas de un replay

`--write-movie` fija el tamaño de los cuadros al arrancar, con el inicial de `project.godot` (16:9). Pasa siempre `--resolution` con la pantalla de la línea `screen` del archivo.

Desde la raíz del repo. Las rutas relativas lo son a `port/`. La carpeta de salida debe existir. `--quit-after` es el número de ticks del archivo más 10.

16:9, replay con `screen 427 240`:

```
godot --path port --resolution 427x240 --write-movie ../.scratch/capturas/16x9/f.png --fixed-fps 60 --quit-after <ticks+10> res://engine/replay/replay_session.tscn -- --replay <ruta>
```

4:3, replay con `screen 320 224` (el de ejemplo):

```
godot --path port --resolution 320x224 --write-movie ../.scratch/capturas/4x3/f.png --fixed-fps 60 --quit-after 1210 res://engine/replay/replay_session.tscn -- --replay ../tests/replays/ff1-ejemplo.sxr
```

Un replay de 16:9 grabado antes de A24b dice `screen 427 224`: usa `--resolution 427x224`. `--aspect` no cambia la pantalla de un replay.
