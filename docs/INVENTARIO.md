# Inventario — Sonic XG Classic: Community's Cut

Lo empieza el orquestador en la Fase 0; el Ejecutor B lo completa en la Fase 1 (versión de Fusion, extensiones, frames/zonas, framerate y constantes de física originales).

## Regla para las herramientas de la Fase 1

> **Toda salida de descompiladores, extractores e importadores se guarda en `decompiled/`, nunca en `original/`.**
> `original/` es solo lectura (regla 1 de `AGENTS.md`). Si una herramienta escribe por defecto junto al archivo de entrada
> (por ejemplo, una carpeta `Dump/` al lado del `.exe`), se le indica la ruta de salida o se trabaja sobre una copia
> del `.exe` dentro de `decompiled/`.

## Archivo descargado

| Campo | Valor |
|---|---|
| Archivo | `original/sonic-xg-classic-community-s-cut.rar` |
| Origen | Descarga de Game Jolt (página de Sonic XG Classic: Community's Cut) |
| Tamaño | 124,360,531 bytes |
| SHA-256 | `a1ff38f9bfc1be97ac448eab43003f129440a696652810bc7db748258ed46312` |
| Fecha de descarga | 2026-12-04 |
| Copiado a `original/` | 2026-12-04 (hash verificado después de copiar: coincide) |

## Contenido extraído (`original/juego/`)

El `.rar` contiene un solo archivo: el ejecutable independiente de Fusion, con los datos del juego incrustados.

| Archivo | Tamaño | SHA-256 |
|---|---|---|
| `original/juego/Sonic XG Classic Community's Cut/Sonic XG Classic Community's Cut.exe` | 134,676,594 bytes | `20ca977231a1a5ed7dd975c33372ed2be0a56ff5c70654ed8d7f05f0f929a74a` |

Fecha de modificación dentro del `.rar`: 2023-07-03.

## Protección de `original/`

Dos capas, aplicadas el 2026-12-04:

1. **Atributo de solo lectura** en todos los archivos y carpetas (`attrib +R /S /D`). Protege los archivos, pero por sí
   solo no impide crear archivos nuevos dentro de las carpetas.
2. **Regla de denegación (ACL)** en `original/` para el usuario `SHIVER\hiver`, heredada a subcarpetas y archivos
   (`ContainerInherit, ObjectInherit`). Niega: escribir datos, crear archivos y carpetas, escribir atributos y
   atributos extendidos, borrar y borrar contenido. La lectura sigue permitida.

Comprobado el 2026-12-04: crear un archivo (en `original/` y en una subcarpeta), crear una carpeta, escribir, renombrar,
quitar el atributo de solo lectura y borrar fallan con acceso denegado. Leer funciona y los SHA-256 siguen coincidiendo.

> **Por qué no `icacls /deny ...:(W,D,DC)`:** `icacls` agrega `Synchronize` a toda regla de denegación, y negar
> `Synchronize` bloquea también la **lectura** (abrir un archivo lo pide). Por eso la regla se aplicó con `Set-Acl`:
>
> ```powershell
> $o = "C:\ProyectosNE\SXGPC\original"; $u = "$env:USERDOMAIN\$env:USERNAME"
> $acl = Get-Acl $o
> $rights = [Security.AccessControl.FileSystemRights]'WriteData,AppendData,WriteExtendedAttributes,WriteAttributes,Delete,DeleteSubdirectoriesAndFiles'
> $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($u, $rights, 'ContainerInherit,ObjectInherit', 'None', 'Deny')))
> Set-Acl -Path $o -AclObject $acl
> ```

**Para revertir** (por ejemplo, si hay que reemplazar la descarga), en PowerShell:

```powershell
icacls "C:\ProyectosNE\SXGPC\original" /remove:d "$env:USERDOMAIN\$env:USERNAME"
```

Eso quita solo la regla de denegación. Para quitar también el atributo de solo lectura:
`attrib -R "C:\ProyectosNE\SXGPC\original\*" /S /D`. Al terminar, volver a aplicar ambas capas.

## Versión del juego

| Fuente | Resultado |
|---|---|
| Nombre del `.rar` y del `.exe` | Sin número de versión |
| Recurso de versión del `.exe` | `FileVersion` y `ProductVersion` vacíos. `FileDescription`: "Sonic XG, but complete". `CompanyName`: "Joseph Waters & Euan Gallacher" |
| Texto plano del `.exe` | No aparece "1.2.0" ni otra versión del juego (los datos de Fusion van comprimidos) |
| Pantalla del juego | **Pendiente:** confirmar a mano (título u opciones) |

**Versión esperada: 1.2.0 (según `docs/PLAN.md`). Sin confirmar en los archivos.** El Ejecutor B la busca en los
textos del juego al descompilar y actualiza esta sección.

## Pistas para la Fase 1 (sin confirmar)

- El `.exe` contiene las firmas `PAMU` (runtime Unicode de Fusion) y el texto "1996-2019 Clickteam".
  Sirven de punto de partida para decidir entre Fusion 2.5 y 2.5+, pero no lo deciden por sí solas.

## Pendiente de la Fase 1

- [ ] Versión de Fusion (2.5 o 2.5+) y descompilador usado
- [ ] Extensiones usadas
- [ ] Frames y zonas
- [ ] Framerate del juego
- [ ] Constantes de física originales encontradas en los eventos
- [ ] Assets de Final Fall extraídos y verificados visualmente
