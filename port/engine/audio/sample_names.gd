class_name SampleNames
extends RefCounted
## Nombres de las muestras de Fusion (campo "nombre" de audio.json) que piden la
## simulación y el audio del nivel. Solo datos: no reproduce nada. Mapa de
## eventos en docs/eventos/sonido.md.

const JUMP := "Sound_Jump"
const SPIN := "Sound_Spin"
const SKID := "Sound_Skidding"
const SPINDASH := "Sound_Spindash"
const SPINDASH_RELEASE := "Sound_Release"
const HURT := "Sound_Hurt"
## Muerte bajo el agua (sin ser por ahogo; F9 #842 / F10 #768).
const HURT_UNDERWATER := "32"
const LOSE_RINGS := "Sound_LoseRings"
const WATER_SPLASH := "Sound_WaterSplash"
const AIR_BELLS := "bells"
const DROWN := "drown"
## Agarre de la lanzadera de Peak Panic Acto 2.
const PP_LAUNCHER_GRAB := "Phut!"
const RING := "Sound_Ring"
const DASH := "dash"
## Sonido del Boost (chaos dash) de la demo de 2007.
const DEMO_BOOST := "demo_boost"
## Habilidades de escudo (A170) y apagado del escudo en el agua.
const SHIELD_FIRE_DASH := "18flame"
const SHIELD_LIGHTNING_JUMP := "20lightning"
const SHIELD_BUBBLE_BOUNCE := "Bounce"
const SHIELD_EXTINGUISH := "15"
## Entrada a una Special Stage por el anillo gigante.
const SPECIAL_STAGE_ENTER := "EnterSS"

# The Doomsday.
const FLIGHT_HIT := "2c"
const FLIGHT_EXPLOSION := "39lo"
## Explosión corta de asteroide al chocar con Sonic (F7 #162).
const FLIGHT_EXPLOSION_SHORT := "39short"
const FLIGHT_BOSS_DEFEAT := "39"
## Derrota al llegar a 0 anillos (F7 #315).
const FLIGHT_DEFEAT := "23"
const FLIGHT_LASER_CHARGE := "son3k_025b"
const FLIGHT_LASER_SHOT := "son3k_003b"

# Destrucción de Angel Island (demo 2007 + boom del Tornado).
const AID_FRAGMENT := "Demo39"
const AID_GLOW := "Demo34"
const AID_FINAL_FLASH := "Demo35"
const AID_TORNADO_BOOM := "Explosion"

## Muestras que suenan en bucle hasta que se paran (vuelo de Tails).
const LOOPED: Array[String] = ["Sound_TailsFly", "Sound_TailsFlyTired"]

# Música y jingles de nivel (A144).
const SUPER_MUSIC := "Preview 4"
const INVINCIBLE := "DemoInvincibility"
const SPEED_SHOES := "DemoSpeedShoes"
const FEATHER := "Feather"
const ACT_END := "zoneend"
const GAME_OVER := "00game over"
const SUPER_FORM_JINGLE := "invincibility"
const MUSIC_TRANSITION := "Music transition"

## Muestras gestionadas por LevelMusic aunque en audio.json figuren como efectos.
const MUSIC_JINGLES: Array[String] = [
	ACT_END,
	GAME_OVER,
	MUSIC_TRANSITION,
]


static func is_music_sample(sample: String) -> bool:
	return AudioCatalog.is_music(sample) or MUSIC_JINGLES.has(sample)
