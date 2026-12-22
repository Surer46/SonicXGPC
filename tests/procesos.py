"""Lanza varias ejecuciones independientes de una herramienta a la vez.

Las pruebas de determinismo generan el mismo archivo dos veces; cada generación
es un proceso propio, así que no comparten ni cachés ni estado.
"""

from __future__ import annotations

import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path


def run_tool(script: Path, arg_lists: list[list[str]]) -> None:
    """Ejecuta `script` una vez por lista de argumentos y falla si alguna falla.

    Van de dos en dos, o de una en una si la suite avisa de poca memoria.
    """
    max_workers = 1 if os.environ.get("SXG_SUITE_LOW_MEMORY") else 2

    def run(args: list[str]) -> subprocess.CompletedProcess[bytes]:
        return subprocess.run(
            [sys.executable, "-I", "-B", str(script), *args], capture_output=True
        )

    with ThreadPoolExecutor(max_workers=max_workers) as pool:
        results = list(pool.map(run, arg_lists))
    for args, result in zip(arg_lists, results):
        if result.returncode != 0:
            raise AssertionError(
                f"{script.name} {args} salió con código {result.returncode}:\n"
                f"{result.stderr.decode('utf-8', errors='replace')}"
            )
