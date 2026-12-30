<div align="center">

<img src="docs/img/portada.png" alt="Sonic XG+ Classic: Final Fall, Special Stages, The Doomsday y Peak Panic" width="100%">

### El fangame clásico, rehecho en Godot con las físicas de los Sonic de 16 bits

![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)
![Windows y Android](https://img.shields.io/badge/Windows_y_Android-60_FPS-2e9e4f?style=for-the-badge)
![En desarrollo](https://img.shields.io/badge/estado-en_desarrollo-f5b301?style=for-the-badge)
![Sin lucro](https://img.shields.io/badge/proyecto_de_fans-sin_lucro-d7263d?style=for-the-badge)

[Zonas](#zonas) · [Personajes](#personajes) · [Qué cambia](#qué-cambia-frente-al-original) · [Android](#en-el-teléfono) · [Controles](#controles) · [Abrir el proyecto](#abrir-el-proyecto) · [Créditos](#créditos) · [English](#english)

</div>

---

**Sonic XG+ Classic** es un port y mejora de *Sonic XG Classic: Community's Cut*, un fangame de 13 zonas hecho en Clickteam Fusion 2.5. Este proyecto lo rehace en **Godot 4** con un motor propio, para que se juegue como los Sonic de Mega Drive, en PC y en el teléfono.

Es personal, gratuito y sin lucro. En este repositorio está el código; no se publican versiones compiladas.

<table>
<tr>
<td width="50%"><img src="docs/img/final_fall_sonic.png" alt="Sonic corriendo en Final Fall"><br><b>Final Fall</b> · Sonic</td>
<td width="50%"><img src="docs/img/peak_panic_super.png" alt="Super Sonic en un giro de Peak Panic"><br><b>Peak Panic</b> · Super Sonic</td>
</tr>
<tr>
<td><img src="docs/img/the_doomsday.png" alt="Hyper Sonic contra Eggman en The Doomsday"><br><b>The Doomsday</b> · Hyper Sonic</td>
<td><img src="docs/img/fase_especial.png" alt="Fase especial 3"><br><b>Special Stages</b> · las siete, en pseudo 3D</td>
</tr>
</table>

## Zonas

| Zona | Estado | Qué hay |
|---|:---:|---|
| **Final Fall** | ✅ | Los dos actos, con sus jefes |
| **The Doomsday** | ✅ | Vuelo con Super o Hyper Sonic, según tus esmeraldas |
| **Special Stages** | ✅ | Las siete, con su paso por Hidden Palace |
| **Peak Panic** | 🔧 | Los dos actos se juegan completos, con Metal Sonic, Fang y Eggman; se está puliendo |
| **Wood Works** | 🔧 | En construcción |
| **Desert Dash** | 📐 | La siguiente |
| **Bonus Stages** | 📐 | Empezadas |
| Palm Paradiso, Cosmic Chasm, Golden Gate, Hydro Haven, Cyber City, Robotnik Resort, Chaos Central, Sunken Star y Furious Finale | ⏳ | Más adelante |

✅ jugable de principio a fin · 🔧 en proceso · 📐 preparándose · ⏳ pendiente

## Personajes

<table>
<tr>
<td width="33%" valign="top"><b>Sonic</b><br>Spindash, Peel Out, salto de pared y las habilidades de los escudos de fuego, eléctrico y burbuja.</td>
<td width="33%" valign="top"><b>Tails</b><br>Vuela y nada. Si quieres, puede cancelar el vuelo.</td>
<td width="33%" valign="top"><b>Knuckles</b><br>Planea, trepa y toma rutas y jefes propios.</td>
</tr>
<tr>
<td><img src="docs/img/peak_panic_super.png" alt="Super Sonic en Peak Panic"></td>
<td><img src="docs/img/final_fall_tails.png" alt="Tails en Final Fall"></td>
<td><img src="docs/img/peak_panic_knuckles.png" alt="Knuckles en Peak Panic"></td>
</tr>
</table>

Con las siete Chaos Emeralds y 50 anillos, **los tres tienen forma Super**.

## Qué cambia frente al original

- **Físicas de Sonic 2 y 3.** Motor propio a 60 pasos por segundo, con sensores y precisión de 1/256 de píxel, sin la física integrada de Godot.
- **Pantalla ancha,** con el HUD y las cámaras adaptados a cada formato.
- **Menús nuevos** hechos con el estilo del juego: Data Select, Act Select, Sound Test y opciones.
- **Animación y cámara a elegir,** incluida una cámara como la de Sonic CD.
- **Fondos remake opcionales** en Peak Panic. El original es el que viene puesto:

<img src="docs/img/peak_panic_fondos.png" alt="El mismo lugar de Peak Panic con el fondo original y con el remake" width="100%">

- **Los errores del original se corrigen,** no se copian. Cada uno queda anotado en [`docs/DECISIONES.md`](docs/DECISIONES.md).

## En el teléfono

La versión de Android no es un añadido: los menús tienen su propia versión táctil.

- Controles que se mueven, cambian de tamaño y de transparencia.
- Tres estilos: **XG Plus**, **Sonic CD** y **Sonic 1 and 2**.
- También funciona con mando.

<table>
<tr>
<td width="50%"><img src="docs/img/movil_titulo.jpg" alt="Pantalla de título en Android"></td>
<td width="50%"><img src="docs/img/movil_sonic_cd.jpg" alt="Peak Panic en Android con los controles del estilo Sonic CD"></td>
</tr>
</table>

## Controles

| Acción | Teclado |
|---|---|
| Moverse | <kbd>←</kbd> <kbd>→</kbd> |
| Saltar | <kbd>Z</kbd> o <kbd>Espacio</kbd> |
| Spindash | <kbd>↓</kbd> + saltar |
| Peel Out | <kbd>↑</kbd> + saltar |
| Habilidad del personaje o del escudo | Saltar otra vez en el aire |
| Forma Super | <kbd>C</kbd> en el aire |
| Boost | Se activa solo al correr rápido un par de segundos |
| Pausa | <kbd>Enter</kbd> o <kbd>Esc</kbd> |

Todo se puede cambiar en OPTIONS → CONTROLS.

## Abrir el proyecto

Hace falta [Godot 4.7.2](https://godotengine.org/download/archive/) (edición estándar) y [Git LFS](https://git-lfs.com/).

```powershell
git lfs install
git clone https://github.com/Surer46/SonicXGPC.git
cd SonicXGPC
godot --path port
```

La primera vez tarda un poco, porque Godot importa los recursos.

<details>
<summary><b>Pruebas</b></summary>

<br>

Más de 2000 pruebas revisan el motor, los objetos, los niveles y las herramientas, sin abrir ventanas:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1
```

También hay partidas grabadas que deben dar siempre el mismo resultado. Nada entra a `main` si una prueba falla.

</details>

<details>
<summary><b>Estructura del repositorio</b></summary>

<br>

| Carpeta | Contenido |
|---|---|
| `port/engine/` | Motor: jugador, colisiones, cámara, objetos, efectos y HUD |
| `port/levels/` | Los niveles, una carpeta por zona |
| `port/menus/` | Menús y opciones |
| `port/assets/` | Sprites, tiles, audio y datos de los niveles (Git LFS) |
| `tools/` | Herramientas de extracción e importación |
| `tests/` | Pruebas y partidas grabadas |
| `docs/` | Plan, decisiones, rendimiento y guías de cada zona |
| `Prompts/`, `entregas/`, `Auditorias/` | Registro de trabajo de los agentes de IA |

</details>

## Cómo se hace

Zuy dirige el proyecto, decide el diseño y prueba el juego. El código lo escriben y revisan agentes de IA, coordinados con una herramienta propia. Cada cambio pasa por todas las pruebas antes de entrar.

## Créditos

| | |
|---|---|
| **Sonic XG** | Sir Euan y Joseph Waters (Nitemare) |
| **Sonic XG Classic** | Raizir y otros colaboradores; continuación no oficial de la versión de 2012 de Joseph Waters |
| **Community's Cut** | Darlex |
| **Este port** | Zuy (HiverGD) |
| **Referencia técnica** | La comunidad de Sonic Retro y su *Sonic Physics Guide* |
| **Logo de Godot** | Andrea Calabró, CC BY 4.0 |

Controles táctiles:

- **Referencia de la palanca táctil:** *Better Touch Controls*, de MohammedZain (GameBanana).
- **Botón de pausa e iconos de mando:** *Refined MTC*, de MohammedZain (GameBanana).

El detalle está en [`docs/CREDITOS.md`](docs/CREDITOS.md).

## English

**Sonic XG+ Classic** is a non-profit fan port of *Sonic XG Classic: Community's Cut*, rebuilt in Godot 4 with a custom engine that follows the physics of Sonic 2 and 3. It runs on Windows and Android. Final Fall, The Doomsday and the seven Special Stages are complete, Peak Panic is being polished and Wood Works is in progress. This repository holds the source code only; no builds are published here.

---

<div align="center">
<sub>Sonic the Hedgehog, sus personajes y sus marcas son propiedad de <b>SEGA</b>. Este es un proyecto de fans sin fines de lucro, sin relación con SEGA ni respaldo suyo. Los gráficos y demás recursos pertenecen a sus respectivos autores.</sub>
</div>
