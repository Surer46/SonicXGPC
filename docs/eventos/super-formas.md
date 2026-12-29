# Formas Super: dibujo, efectos y sonido

Alcance: Final Fall, Acto 1. `Player_Others AltVal(0:A) == 1` indica Super (A1 #913). Y es `Player_Others AltVal(24:Y)`. Los índices son animaciones del objeto.

## Animaciones por estado

Eventos #859–#915 seleccionan imágenes según estado y condiciones adicionales. “—” significa que ese evento no asigna animación al objeto; no implica que no exista.

| Y | Sonic normal | Super Sonic (`PlayerSkin_Sonic 2`) | Tails normal | Super Tails (`PlayerSkin_SuperTails`) | Colas normales / Super | Knuckles normal | Super Knuckles |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 23/24/0/21/22 | igual | 26/27/0/28/29 | igual | 17 | 23/24/0/21/22 | igual |
| 1 | 1 | 1 | 1 | 1 | 17 | 1 | 1 |
| 2 | 2 (si B>7: 29) | 2 | 2 | 2 | 17 | 2 | 2 |
| 3 | 7 | 7 | 7 | 7 | 7 | 7 | 7 |
| 4 | 11 | 11 | 11 | 11 | 0 | 11 | 11 |
| 5 | 10 | 10 | 10 | 10 | 0 | 10 | 10 |
| 6 | 16 | 16 | 16 | 16 | 16 | 16 | 16 |
| 7 | 13 | 13 | 13 | 13 | 13 | 13 | 13 |
| 8 | 7 | 7 | 7 | 7 | 7 | 7 | 7 |
| 9 | 8 | 8 | 8 | 8 | 17 | 8 | 8 |
| 10 | 4 | 4 | 4 | 4 | 17 | 4 | 4 |
| 20 | 7 | 7 | 19 | 19 | 17 | 7 | 7 |
| 21 | 7 | 7 | 20 | 20 | 17 | 7 | 7 |
| 22 | 7 | 7 | 22 | 22 | 17 | 7 | 7 |
| 23 | 7 | 7 | 23 | 23 | 17 | 7 | 7 |
| 24–29 | — | — | — | — | — | 25–30 | igual |
| 39 (G<0) | 14 | 14 | 14 | 14 | 17 | 14 | 14 |
| 39 (G≥0) | 20 | 20 | 24 | 24 | 17 | 20 | 20 |
| 40 (G<0) | 14 | 14 | 14 | 14 | 17 | 14 | 14 |
| 40 (G≥0) | 20 | 20 | 24 | 24 | 17 | 20 | 1 |
| 41 | 15 | 15 | 15 | 15 | 15 | 15 | 15 |
| 43 | 19 | 19 | 0 | 0 | 0 | 19 | 19 |
| 45 | 25 | — | 30 | — | 17 | 31 | — |
| 49 | 28 | 25 | — | — | — | — | — |
| 90 | 26 | 30 | 25 | 25 | 17 | 32 | 31 |

Detalles y límites:
- Y=0 tiene ramas según R/T: #859–#863 asignan Sonic/Knuckles/Super Sonic 23, 24, 0, 21, 22, y Tails/SuperTails 26, 27, 0, 28, 29. Las ramas dependen de R y T; no son una secuencia de Y.
- Y=3, 4, 5, 6, 7, 8, 9, 10 y 20–23: #886–#897. Y=1/2: #865–#867. Y=24–29: #898–#903.
- Y=39/40 y dirección vertical G: #905–#909. Y=41: #910; Y=43: #911; Y=45: #912; Y=90: #914; Y=49: #915.
- Y=45 se usa en transformación: no hay acción de animación Super en #912 para PlayerSkin_Sonic 2, Super Knuckles ni SuperTails. Y=49: tampoco hay fila para Super Sonic salvo la asignación final de #915.
- Tails utiliza `PlayerSkin_Tails'Tails` para las colas (#859–#915); las acciones Super asignan `PlayerSkin_SuperTails`. En estados donde la acción de colas vale 17, ese es su índice, no una equivalencia inferida.

## Transformación

#219–#221 requieren 50 anillos, forma no Super, personaje correspondiente y `joystick(32)`. Sonic/Tails usan #219–#220; Knuckles #221. Ponen `Player_MovementValues M=45`, `Player_Others Y=45` y reproducen `its supa time!`. #913, al terminar la animación 25 de `PlayerSkin_Sonic`, pone A=1, Y=1 y M=0. Por tanto 45 no es duración confirmada; es estado Y de transformación.

## Mientras está activo

- #222 y #223 llevan contador de tiempo/anillos: L se activa con A=1; cuando L supera 60, se reinicia y resta un anillo.
- La música que suena durante Super es `Music_SuperSonic` (A1 #1829; cambia el volumen de `Preview 4`, no la reproduce). #224 usa acción de parar `Preview 4` (código 6); no la reproduce.
- Estela: en Peak Panic 1 (G5 #90), `Super Sonic 2` (handle 1060, animación 4, direcciones 0 y 16, 7 imágenes, velocidad 50, una vez, mezcla aditiva; sustituye al `Peel Out Boom` normal 546, o 1336 en Final Fall 2) sale al soltar el Peel Out o el boost, con el mismo sonido `dash`. #96 copia la posición y el ángulo de Super Sonic (como #81 en el normal). #95 la borraría al soltar la carga por una condición sin negar (defecto del original): en el port usa la misma regla de permanencia que la normal.
- Polvo de movimiento: #62–#63 crean `Effects_Dust01` durante estado 199, orientado por dirección.
- #937 aumenta velocidad de animación para dibujos, excluyendo Y 1, 2, 3, 7, 8 y 199. #938–#942 aplican velocidades por separado a Y 1, 2, 3, 8 y 7. No es una velocidad única.
- Visibilidad: #971–#990 alternan mostrar/ocultar según personaje, modo y A. Para Super Sonic, #974 muestra `PlayerSkin_Sonic 2` si A=1; #972 oculta dibujos normales; #973 muestra Sonic normal cuando A=0. Para Knuckles, #980 muestra `Super Knuckles` si A=1 y #978 muestra Knuckles si A=0. Para Tails, #986 muestra colas y `PlayerSkin_SuperTails` si A=1; #985 muestra cuerpo y colas normales si A=0. Otras ramas ocultan dibujos con estados de daño/acción.
- Cambio de colores: SIN CONFIRMAR en estos eventos.

## Vuelta a normal

#224, al agotarse anillos con A=1, borra el temporizador/estado y para `Preview 4` mediante acción code=6. Ese evento no reproduce música. Sonido de vuelta: SIN CONFIRMAR.

## Botón Super y HUD

`joystick(32)` inicia transformación (#219–#221). Ubicación dibujada del botón: SIN CONFIRMAR. Contador de anillos baja uno cada vez que L supera 60 (#223). Cambios del HUD: SIN CONFIRMAR.

## Dibujos e imágenes

Objetos de dibujo: `PlayerSkin_Sonic 2` (Sonic), `PlayerSkin_SuperTails` y `PlayerSkin_TailsSuperTails` (Tails/colas), `Super Knuckles` (Knuckles); `Super Sonic 2` es estela (A1 #60, #721).

El manifiesto contiene entradas para los objetos citados, pero el cruce íntegro de cada índice de animación con sus imágenes no quedó verificado: imágenes que falten, SIN CONFIRMAR. No asumir que la presencia del nombre del objeto confirma todas sus animaciones.

## Defectos

- #224 detiene `Preview 4` al perder Super, mientras #1829 usa `Preview 4` como música activa y asigna el recurso `Music_SuperSonic`; posible error de audio, no cambiar sin decisión.
- #912 pone animaciones de transformación a los dibujos normales, pero no asigna las animaciones correspondientes a los dibujos Super.
- Los eventos #859–#915 contienen estados sin acción para algunos dibujos. No rellenar esas filas por analogía.
- La inversión de dirección de `Super Knuckles` en Y=40/G≥0 usa animación 1 (#909), mientras Sonic usa 20. Defecto posible; no corregir sin confirmar intención.
