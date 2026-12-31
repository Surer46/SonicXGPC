"""Huellas de las entradas de las pruebas lentas de Python.

Uso desde la raíz del repo:
    python -I -B tests/huellas.py consulta <archivo de prueba>
    python -I -B tests/huellas.py sella <archivo de prueba> <huella>

`consulta` imprime en stdout la huella actual y sale con:
    0  si existe un sello con esa huella (la prueba se puede saltar)
    3  si no existe el sello
    4  si falta alguna entrada de tests/huellas.json o hay otro error

`sella` vuelve a calcular la huella y crea el sello vacío solo si coincide con
la huella recibida (la que se calculó antes de correr la prueba). Sale con 0 si
lo crea y con 4 si la huella cambió o hay algún error.

Los sellos son archivos vacíos llamados `<prueba>.<huella>` en la carpeta
`suite_huellas/` dentro de la carpeta común de git, compartida por todos los
worktrees y fuera de control de versiones.
"""

from __future__ import annotations

import hashlib
import json
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
CONFIG_RELATIVA = Path("tests") / "huellas.json"
SUFIJO_SELLOS = "suite_huellas"


class HuellaError(Exception):
    """Falta una entrada, no se puede leer o el archivo de configuración es inválido."""


def _version_pillow() -> str:
    try:
        import PIL  # type: ignore[import-not-found]
    except Exception as exc:  # pragma: no cover - Pillow siempre está en la suite
        raise HuellaError(f"no se pudo importar Pillow: {exc}") from exc
    version = getattr(PIL, "__version__", None)
    if not isinstance(version, str) or not version:
        raise HuellaError("Pillow no informa su versión")
    return version


def _sha256_archivo(ruta: Path) -> bytes:
    digest = hashlib.sha256()
    try:
        with ruta.open("rb") as handle:
            for bloque in iter(lambda: handle.read(1024 * 1024), b""):
                digest.update(bloque)
    except OSError as exc:
        raise HuellaError(f"no se pudo leer {ruta}: {exc}") from exc
    return digest.digest()


def _etiqueta(ruta: Path, raiz: Path) -> str:
    try:
        return ruta.relative_to(raiz).as_posix()
    except ValueError:
        return ruta.as_posix()


def _recolectar(entradas: list[str], raiz: Path) -> dict[str, Path]:
    """Devuelve etiqueta -> ruta para cada archivo de las entradas (carpetas completas)."""
    archivos: dict[str, Path] = {}
    for entrada in entradas:
        if not isinstance(entrada, str) or not entrada:
            raise HuellaError(f"entrada de ruta inválida: {entrada!r}")
        ruta = Path(entrada)
        if not ruta.is_absolute():
            ruta = raiz / ruta
        if not ruta.exists():
            raise HuellaError(f"falta la entrada: {entrada}")
        if ruta.is_file():
            archivos[_etiqueta(ruta, raiz)] = ruta
        elif ruta.is_dir():
            try:
                hijos = sorted(ruta.rglob("*"))
            except OSError as exc:
                raise HuellaError(f"no se pudo recorrer {ruta}: {exc}") from exc
            for hijo in hijos:
                if not hijo.is_file():
                    continue
                if "__pycache__" in hijo.relative_to(ruta).parts:
                    continue
                etiqueta = _etiqueta(hijo, raiz)
                archivos[etiqueta] = hijo
        else:
            raise HuellaError(f"la entrada no es archivo ni carpeta: {entrada}")
    return archivos


def calcular_huella(entradas: list[str], mfa: str | None, raiz: Path) -> str:
    """SHA-256 de todas las entradas, sus rutas relativas, versiones y metadatos del .mfa."""
    raiz = Path(raiz)
    digest = hashlib.sha256()
    digest.update(b"python\0" + sys.version.split()[0].encode("utf-8") + b"\n")
    digest.update(b"pillow\0" + _version_pillow().encode("utf-8") + b"\n")

    archivos = _recolectar(entradas, raiz)
    for etiqueta in sorted(archivos):
        ruta = archivos[etiqueta]
        digest.update(b"archivo\0" + etiqueta.encode("utf-8") + b"\0")
        digest.update(_sha256_archivo(ruta))
        digest.update(b"\n")

    if mfa is not None:
        ruta_mfa = Path(mfa)
        if not ruta_mfa.is_absolute():
            ruta_mfa = raiz / ruta_mfa
        try:
            stat = ruta_mfa.stat()
        except OSError as exc:
            raise HuellaError(f"falta el .mfa {mfa}: {exc}") from exc
        if not ruta_mfa.is_file():
            raise HuellaError(f"el .mfa no es un archivo: {mfa}")
        metadatos = (
            f"{ruta_mfa.name}\0{stat.st_size}\0{stat.st_mtime_ns}\n"
        ).encode("utf-8")
        digest.update(b"mfa\0" + metadatos)
    return digest.hexdigest()


def cargar_config(raiz: Path) -> dict:
    ruta = Path(raiz) / CONFIG_RELATIVA
    try:
        datos = json.loads(ruta.read_text(encoding="utf-8"))
    except OSError as exc:
        raise HuellaError(f"no se pudo leer {ruta}: {exc}") from exc
    except (ValueError, UnicodeDecodeError) as exc:
        raise HuellaError(f"configuración inválida en {ruta}: {exc}") from exc
    if not isinstance(datos, dict):
        raise HuellaError(f"{ruta} debe ser un objeto JSON")
    return datos


def _nombre_prueba(archivo: str, config: dict) -> str:
    nombre = Path(archivo).name
    if nombre not in config:
        raise HuellaError(f"prueba sin huella configurada: {archivo}")
    return nombre


def _entrada_prueba(nombre: str, config: dict) -> tuple[list[str], str | None]:
    datos = config[nombre]
    if not isinstance(datos, dict):
        raise HuellaError(f"entrada inválida para {nombre}")
    rutas = datos.get("rutas")
    if not isinstance(rutas, list) or not all(isinstance(r, str) for r in rutas):
        raise HuellaError(f"'rutas' inválida para {nombre}")
    mfa = datos.get("mfa")
    if mfa is not None and not isinstance(mfa, str):
        raise HuellaError(f"'mfa' inválida para {nombre}")
    return rutas, mfa


def huella_de_prueba(archivo: str, raiz: Path, config: dict | None = None) -> tuple[str, str]:
    raiz = Path(raiz)
    if config is None:
        config = cargar_config(raiz)
    nombre = _nombre_prueba(archivo, config)
    rutas, mfa = _entrada_prueba(nombre, config)
    return nombre, calcular_huella(rutas, mfa, raiz)


def _git_common_dir(raiz: Path) -> Path:
    try:
        resultado = subprocess.run(
            ["git", "rev-parse", "--git-common-dir"],
            cwd=str(raiz),
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError as exc:
        raise HuellaError(f"no se pudo ejecutar git: {exc}") from exc
    if resultado.returncode != 0:
        raise HuellaError(
            f"git rev-parse --git-common-dir falló: {resultado.stderr.strip()}"
        )
    comun = Path(resultado.stdout.strip())
    if not comun.is_absolute():
        comun = (raiz / comun).resolve()
    return comun


def directorio_sellos(raiz: Path) -> Path:
    return _git_common_dir(Path(raiz)) / SUFIJO_SELLOS


def consultar(
    archivo: str,
    raiz: Path,
    config: dict | None = None,
    sellos_dir: Path | None = None,
) -> tuple[int, str | None]:
    try:
        nombre, huella = huella_de_prueba(archivo, raiz, config)
        sellos = Path(sellos_dir) if sellos_dir is not None else directorio_sellos(raiz)
    except HuellaError as exc:
        print(f"huellas: {exc}", file=sys.stderr)
        return 4, None
    sello = sellos / f"{nombre}.{huella}"
    return (0 if sello.is_file() else 3), huella


def sellar(
    archivo: str,
    huella: str,
    raiz: Path,
    config: dict | None = None,
    sellos_dir: Path | None = None,
) -> int:
    try:
        nombre, actual = huella_de_prueba(archivo, raiz, config)
        sellos = Path(sellos_dir) if sellos_dir is not None else directorio_sellos(raiz)
    except HuellaError as exc:
        print(f"huellas: {exc}", file=sys.stderr)
        return 4
    if actual != huella:
        print(
            f"huellas: no se sella {nombre}: la huella cambió "
            f"({huella} -> {actual})",
            file=sys.stderr,
        )
        return 4
    try:
        sellos.mkdir(parents=True, exist_ok=True)
        # Los sellos viejos de esta prueba ya no valen con la huella nueva.
        for viejo in sellos.glob(f"{nombre}.*"):
            if viejo.is_file() and viejo.name != f"{nombre}.{actual}":
                viejo.unlink()
        (sellos / f"{nombre}.{actual}").write_bytes(b"")
    except OSError as exc:
        print(f"huellas: no se pudo crear el sello: {exc}", file=sys.stderr)
        return 4
    return 0


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) == 2 and args[0] == "consulta":
        codigo, huella = consultar(args[1], REPO_ROOT)
        if huella is not None:
            print(huella)
        return codigo
    if len(args) == 3 and args[0] == "sella":
        return sellar(args[1], args[2], REPO_ROOT)
    print(
        "uso: tests/huellas.py consulta <archivo de prueba>\n"
        "     tests/huellas.py sella <archivo de prueba> <huella>",
        file=sys.stderr,
    )
    return 4


if __name__ == "__main__":
    sys.exit(main())
