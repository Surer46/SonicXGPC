class_name ObjectSampleNames
extends RefCounted
## A143: muestras de Fusion que piden los objetos del nivel.
##
## Los nombres son los del .mfa (campo "nombre" de audio.json); AudioCatalog
## los resuelve a su id. Solo datos: no reproduce nada. Mapa de eventos en
## docs/eventos/sonido.md.

## Anillo recogido (del layout, perdido o del monitor de 10 anillos).
const RING := SampleNames.RING
## Monitor destruido.
const DESTROY := "Sound_Destroy"
## Badnik destruido: la "Explosion" de la demo original (decisión de Zuy,
## A152), no Sound_Destroy.
const BADNIK_DESTROY := "Explosion"
## Rebote sobre un Motobug parado (F9 #2173 / F10 #2100).
const BUMPER := "Bumper"
## Resorte y pushspring al dispararse.
const SPRING := "Sound_Spring"
## Monitor de resorte (amarillo o rojo: el original comparte muestra, D12).
const SPRING_MONITOR := "Spring Monitor"
const SHIELD_BLUE := "Sound_BlueShieldGet"
const SHIELD_MAGNETIC := "Sound_MagneticShieldGet"
const SHIELD_FLAME := "Sound_FlameShieldGet"
const SHIELD_AQUATIC := "Sound_AquaticShieldGet"
## Monitor de 1-Up.
const ONE_UP := "KC_42"
## Whistle previo del monitor de Super Form.
const SUPER_FORM := "Whistle"
## Shooter bot al disparar.
const SHOOT := "Shoot1"
## Plataforma que se cae, al activarse.
const PLATFORM_FALL := "Sound_CollapsingPlatform"
## Plataforma de piedra y pasto (Active 74), al empezar a caer (F9 #2157).
const CRUMBLING_BLOCK_FALL := "39lo"
## Lamp Post (checkpoint).
const LAMP_POST := "49check"

## Muestra de cada contenido de monitor al aplicarse. El hueco ("" por
## defecto) es sin sonido propio: invencibilidad, zapatillas y pluma son
## música, y eggman no tiene muestra en la tabla.
const MONITOR_EFFECTS := {
	"10rings": RING,
	"1up": ONE_UP,
	"shield": SHIELD_BLUE,
	"flame_shield": SHIELD_FLAME,
	"lightning_shield": SHIELD_MAGNETIC,
	"aqua_shield": SHIELD_AQUATIC,
	"spring_red": SPRING_MONITOR,
	"spring_yellow": SPRING_MONITOR,
	"super_form": SUPER_FORM,
}
