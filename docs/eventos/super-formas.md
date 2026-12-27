# Formas Super: dibujo, efectos y sonido

Alcance: Final Fall, Acto 1. `Player_Others AltVal(0:A) == 1` identifica la forma Super (A1 #222, #224). Los números de animación son índices del objeto indicado, no nombres de animación.

## Animaciones por estado

El estado es `Player_Others AltVal(24:Y)`. Los eventos #859–#915 solo exponen parte del mapeo; «sin evento» significa que no se encontró asignación Super en ese tramo, no que la animación no exista.

| Estado Y | Dibujo normal | Dibujo Super | Personajes |
|---|---|---|---|
| 0 | 0 | 0 | Sonic, Knuckles, Tails |
| 1 | 23 | 23 | Sonic, Knuckles; Tails 26 |
| 2 | 24 | 24 | Sonic, Knuckles; Tails 27 |
| 3 | 0 | 0 | Sonic, Knuckles, Tails |
| 7 | 21 | 21 | Sonic, Knuckles; Tails 28 |
| 8 | 22 | 22 | Sonic, Knuckles; Tails 29 |
| 49 | Sonic 28 | Sonic 25 | Sonic |

Los eventos #859–#915 asignan las animaciones de estado a los objetos normales y Super. En Tails, las colas normales usan `PlayerSkin_Tails'Tails`; en Super, el objeto `PlayerSkin_SuperTails` recibe la animación del cuerpo (#859–#864, #884–#886). Mapeos adicionales por estado: SIN CONFIRMAR.

## Transformación

Con al menos 50 anillos, Super no activo, personaje permitido y botón `joystick(32)`, #219 y #220 (Sonic/Tails) y #221 (Knuckles) ponen `Player_MovementValues AltVal(12:M)=45`, `Player_Others AltVal(24:Y)=45` y reproducen `its supa time!`. Que 45 sea duración en ticks: SIN CONFIRMAR. La asignación `Player_Others AltVal(0:A)=1` aparece en #222 al cumplirse otra condición; el disparador exacto no está en estos eventos.

## Mientras está activo

- #222 activa `AltVal(11:L)=1` cuando `AltVal(0:A)==1`; #223, si L supera 60, lo reinicia y resta 1 anillo.
- #937 aumenta la velocidad de animación (acción de velocidad, código 22) para varios dibujos salvo estados Y 1, 2, 3, 7, 8 y 199. #938–#942 fijan velocidades para estados 1, 2, 3, 8 y 7, respectivamente; expresiones dependen de velocidad/estado del jugador. No asumir una velocidad uniforme.
- Música `Preview 4` durante Super: SIN CONFIRMAR. El evento #224 reproduce `Preview 4` al agotarse anillos y terminar Super.
- Estela y chispas durante Super: SIN CONFIRMAR.
- Cambio de colores durante Super: SIN CONFIRMAR.
- Visibilidad de dibujos Super: SIN CONFIRMAR; revisar #971–#990 antes de implementar.

## Vuelta a normal

#224, cuando `AltVal(0:A)==1` y el contador GUI de anillos llega a 0, pone L=0, reproduce `Preview 4` y restablece E, D y A a 0. No se especifica otro sonido de transformación inversa.

## Botón Super y HUD

`joystick(32)` inicia la petición en #219–#221, con requisito de 50 anillos. Dónde se dibuja ese botón: SIN CONFIRMAR. #223 descuenta un anillo cuando el contador de duración supera 60; #224 limpia el estado al llegar a 0. Otros cambios del HUD: SIN CONFIRMAR.

## Imágenes

Dibujos Super identificados: `PlayerSkin_Sonic 2` (Super Sonic), `PlayerSkin_SuperTails` y `PlayerSkin_TailsSuperTails` (colas), `Super Knuckles`; `Super Sonic 2` se crea como efecto/estela. Imágenes requeridas por cada animación y cuáles faltan en `port/assets/final_fall/images/manifest.json`: SIN CONFIRMAR.

## Defectos

- #859–#915 cubren estados concretos, pero el tramo consultado no demuestra un mapeo completo para los tres personajes. No inventar equivalencias.
- #937 excluye Y=199 y lista excepciones; el motivo y la velocidad resultante de esos casos son SIN CONFIRMAR.
- El evento #224 usa `Preview 4` al perder Super; confirmar si es intencional o un defecto antes de cambiarlo.
