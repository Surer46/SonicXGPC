<div align="center">

<img src="docs/img/logo.png" alt="Sonic XG+ Classic" width="513">

### El fangame clásico, rehecho en Godot con las físicas de los Sonic de 16 bits

![Godot](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white)
![Estado](https://img.shields.io/badge/estado-en_desarrollo-f5b301)
![Zona](https://img.shields.io/badge/zona_piloto-Final_Fall-2e9e4f)
![Fan project](https://img.shields.io/badge/proyecto-de_fans,_sin_lucro-d7263d)

<img src="docs/img/sacacorchos.png" alt="Sonic en el sacacorchos de Final Fall" width="720">

</div>

---

## Qué es

**Sonic XG+ Classic** es un port y mejora de *Sonic XG Classic: Community's Cut*, un fangame hecho en Clickteam Fusion 2.5. El juego original tiene 13 zonas completas, pero Sonic se siente pesado. Este proyecto lo rehace en **Godot 4** con un motor propio para que se juegue como los Sonic de Mega Drive.

Es un proyecto personal, en desarrollo, gratuito y sin lucro. No hay versiones compiladas para descargar.

## Cómo se ve

| Carrera | Salto |
|:---:|:---:|
| <img src="docs/img/carrera.png" alt="Sonic corriendo en Final Fall" width="420"> | <img src="docs/img/salto.png" alt="Sonic saltando sobre un monitor" width="420"> |

## Qué tiene hoy

**Motor**
- Físicas de Sonic 2 y 3 con sensores propios, a 60 ticks fijos y con subpíxeles de 1/256, sin la física integrada de Godot.
- Terreno por tiles de 16 × 16 con alturas, anchos y ángulos, loops y cambio de capa.
- Replays deterministas: la misma grabación da siempre el mismo resultado.

**Movimientos de Sonic**
- Spindash, peel-out y salto de pared.
- Boost que se mantiene en el suelo, en el aire y en bola, con su estela.
- Cintas de Möbius, resortes, ruedas giratorias y escudos.

**Final Fall, la zona piloto**
- Badniks, monitores, anillos, Lamp Posts, agua y plataformas.
- Minijefe de Eggman en el Acto 1.
- HUD rediseñado, con disposición para PC y para móvil.

## Controles

| Acción | Teclado |
|---|---|
| Moverse | <kbd>←</kbd> <kbd>→</kbd> |
| Saltar | <kbd>Z</kbd> o <kbd>Espacio</kbd> |
| Spindash | <kbd>↓</kbd> + saltar |
| Peel-out | <kbd>↑</kbd> + saltar |
| Boost | Se activa solo al correr rápido un par de segundos |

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

La suite corre sin ventana y revisa el motor, los objetos, los replays y las herramientas de extracción:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1
```

Nada entra a `main` si una prueba falla.

</details>

<details>
<summary><b>Estructura del repositorio</b></summary>

| Carpeta | Contenido |
|---|---|
| `port/engine/` | Motor: jugador, colisiones, cámara, objetos, efectos y HUD |
| `port/levels/` | Los niveles, una carpeta por zona |
| `port/assets/` | Sprites, tiles y datos de los niveles (Git LFS) |
| `tools/` | Herramientas de extracción e importación |
| `tests/` | Pruebas y replays |
| `docs/` | Plan, decisiones e inventario |
| `Prompts/`, `entregas/`, `Auditorias/` | Registro de trabajo de los agentes de IA |

</details>

## Hoja de ruta

- [x] Motor de físicas
- [x] Final Fall, Acto 1 jugable
- [ ] Pulir el Acto 1: animaciones, efectos y jefes
- [x] Final Fall, Acto 2
- [x] The Doomsday
- [x] Sonido y música
- [ ] Tails y Knuckles
- [ ] Las otras 12 zonas
- [ ] Versión para Android

## Cómo se hace

Zuy dirige el proyecto, decide el diseño y prueba el juego. El código lo escriben y auditan agentes de IA coordinados con un harness propio. Cada cambio pasa por la suite de pruebas, y las decisiones quedan registradas en [`docs/DECISIONES.md`](docs/DECISIONES.md).

## Créditos

- **Sonic XG:** Sir Euan y Joseph Waters (Nitemare).
- **Sonic XG Classic:** Raizir y otros colaboradores, continuación no oficial de la versión de 2012 de Joseph Waters.
- **Sonic XG Classic: Community's Cut:** Darlex.
- **Sonic XG+ Classic (este port):** Zuy.
- **Referencias técnicas:** la comunidad de Sonic Retro y su *Sonic Physics Guide*.
- **Referencia de la palanca táctil:** *Better Touch Controls*, de MohammedZain (GameBanana).
- **Referencia de los botones táctiles:** *Refined MTC*, de MohammedZain (GameBanana).
- **Botón de pausa e iconos de mando:** *Refined MTC*, de MohammedZain (GameBanana).

## Aviso legal

Sonic the Hedgehog, sus personajes y sus marcas son propiedad de **SEGA**. Este es un proyecto de fans sin fines de lucro, sin relación con SEGA ni respaldo suyo. Los gráficos y demás recursos pertenecen a sus respectivos autores.
