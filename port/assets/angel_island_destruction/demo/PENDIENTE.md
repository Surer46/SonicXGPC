# Extracción pendiente: demo de 2007

Esta carpeta la llena el generador cuando se ejecute en un entorno con Python
(en esta sesión la ejecución de Python está denegada):

```
python -I -B tools/fusion/export_demo_scene.py "C:/ProyectosNE/SXGPC/original_demo_2007/juego/Sonic XG (Demo 1)/Sonic XG DEMO 1.exe" 10 port/assets/angel_island_destruction/demo
```

Produce `images/` y `escena.json`. El frame 10 es el primer «Untitled» (el de
«Death egg», «Death egg 2» y «Sonic 3 Boss Explosion», 31 instancias).
Las animaciones por objeto del runtime todavía no se decodifican, así que
`images/` saldrá vacío hasta completar el bloque `0x4446`.
