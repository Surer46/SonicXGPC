extends RefCounted
## Estados del contador `background` de Fusion en Final Fall (A17 parallax).
##
## Vivían en final_fall_rules.gd; el perfil de fondo (final_fall_parallax.gd) y
## las reglas de la zona los leen de aquí para que ninguno dependa del otro.
##
## Frame 9 (G225 #2203, #2211-#2213, #2331): outside = 0, inside / inside 2 = 1.
## Frame 10 (G222 #2186-#2189): outside 2 = 0, outside = 1, inside / inside 2 = 2.

const FF1_OUTSIDE := 0
const FF1_INSIDE := 1
const FF2_OUTSIDE_2 := 0
const FF2_OUTSIDE := 1
const FF2_INSIDE := 2
