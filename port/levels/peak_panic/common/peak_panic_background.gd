extends RefCounted
## Estados del contador `background` de Fusion en Peak Panic. Los leen las reglas
## de la zona y el perfil de fondo, para que ninguno dependa del otro.
##
## A1 #2407/#2408 y A2 #2576-#2578: outside = 0; inside (y "outside 2") = 1.

## Frames del .mfa de cada acto.
const FRAME_ACT_1 := 11
const FRAME_ACT_2 := 12

const OUTSIDE := 0
const INSIDE := 1
