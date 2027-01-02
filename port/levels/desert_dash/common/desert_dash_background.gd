extends RefCounted
## Estados del contador `background` de Fusion en Desert Dash. Los leen las
## reglas de la zona y el perfil de fondo, para que ninguno dependa del otro.
##
## A1 #323/#324 y #2555-#2558: outside / Active 13 = 0; inside / Active 15 = 1.
## En el Acto 2 ningún `inside` ni `outside` está dentro del mapa: queda en 0.

## Frames del .mfa de cada acto.
const FRAME_ACT_1 := 15
const FRAME_ACT_2 := 16

const OUTSIDE := 0
const INSIDE := 1
