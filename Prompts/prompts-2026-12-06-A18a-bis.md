# Bloque A18a-bis: extraer el parallax de Final Fall (segundo intento)

- **Ejecutor:** A (Claude Sonnet 5.5, `flujo.cmd ejecutor --cli claude`)
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\anim` (rama `anim`, con tu commit 936df20 de A18a)
- **Fecha:** 2026-12-06

Nota del orquestador: A18a se bloqueó por falta de Python y por la contradicción de `schema_version`. Las dos cosas están resueltas: Zuy autorizó dos comandos de Python (abajo), la decodificación de KcBoxB ya está confirmada y `schema_version` se queda en 1.

```text
Eres el Ejecutor A del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\anim (rama anim). Bloque A18a-bis: termina A18a (extraer el parallax KcBoxB de Final Fall). Lee Prompts/prompts-2026-12-06-A18a.md en C:\ProyectosNE\SXGPC (el encargo original), tu entrega entregas/entrega-2026-12-06-A18a.md y tu sección "A18a" de docs/DECISIONES.md. Este texto cambia el encargo original en lo que diga distinto. Reglas 9b, 11b y 12 de AGENTS.md: nada de "cd … &&".

DESBLOQUEOS
1. Python: Zuy autorizó SOLO estos comandos (Bash o PowerShell), con barra normal o invertida en la ruta:
   python -I -B tools/fusion/export_layout.py <args>
   python -I -B tools/fusion/export_final_fall.py <args>
   Ningún otro uso de Python está permitido (ni -c, ni .scratch/*.py). No uses la suite ni Godot como lanzador de otros scripts. Para comprobar algo del .mfa, hazlo con pruebas en tests/fusion/test_layout.py y córrelas con la suite.
2. schema_version se queda en 1 (decisión del orquestador). Añade la clave de nivel superior "parallax" al final de las claves existentes y actualiza EXPECTED_TOP_KEYS. No toques port/engine/.
3. KcBoxB ya está decodificado (lo confirmó el orquestador volcando las 31 instancias y comparando con mfa.images). extension_data_raw mide 220 bytes, little-endian:
   - offset 0, u16: ancho de la caja (320, 640, 568, 420, 424…)
   - offset 2, u16: alto de la caja (240, 480, 36, 423, 700…)
   - offset 20, u32: handle de la imagen. Confirmado: casi siempre el tamaño de mfa.images[handle] coincide con la caja (792 → 320x240, 5702 → 640x240, 8890 → 428x240 con caja 428x480). Hay casos que no cuadran exacto: Level_Parallax_Piece 15 (caja 568x36, imagen 1920 de 284x33), Piece 16 (caja 676x36, imagen 1923 de 338x39) y una pieza de F10 con caja 424x423 e imagen 8693 de 425x423.
   - offsets 4-7 (22 06 04 00): banderas, sin confirmar; guárdalas como entero "flags_raw".
   - offsets 8-19 (ffff0000 x3): tres colores, sin confirmar; guárdalos como "colors_raw" (lista de 3 enteros u32).
   - offset 24 (u32 = 18) y el bloque desde offset 36 (f5ffffff = -11, 0x190 = 400…) parecen un LOGFONT del texto de la caja; no se exportan.
   Escribe estos desplazamientos en un comentario del decodificador con "confirmado por el orquestador (A18a-bis)" en los tres primeros y "sin confirmar" en el resto. Añade una prueba que compruebe, para cada pieza, que mfa.images[image] existe y tiene ancho y alto > 0. En la entrega, lista las piezas cuya imagen no mide lo mismo que la caja (ni múltiplo exacto) y anótalas como duda en DECISIONES (cómo las pinta KcBoxB: mosaico, recorte o estirado).
   - expr_111/expr_112/expr_115: con lo anterior, lo esperable es ancho de la imagen, alto de la imagen y desplazamiento Y. Déjalo como hipótesis en la entrega y en el JSON, con nombres neutros (no inventes valores para expr_115: el renderizador usará y de la instancia mientras no se confirme).
4. Imágenes: las imágenes del parallax NO están en port/assets/final_fall/images (export_final_fall solo copia obj.images y KcBoxB no tiene). Extiende export_final_fall.export_final_fall_assets para que también copie los handles de imagen de los KcBoxB de los frames 9 y 10 (desde IMAGES_DIR de tests/fusion/test_mfa_reader.py, igual que el resto). Corre el exportador con los mismos argumentos que su docstring (rutas reales en tests/fusion/test_mfa_reader.py: DUMP_DIR, MFA_PATH, IMAGES_DIR), con --assets-out port/assets/final_fall/images. Antes de correrlo, haz una copia de seguridad del estado: el diff final de port/assets/final_fall/images solo puede tener PNG nuevos del parallax (y su manifiesto, si cambia). Si cambia o borra otro archivo, revierte con git (git checkout -- <ruta>) y dilo en la entrega. Los .import de Godot no hacen falta.

LÍMITES
- Puedes tocar: tools/fusion/export_layout.py, tools/fusion/export_final_fall.py (solo lo del punto 4), port/assets/final_fall/layout/act1.json y act2.json (regenerados con el exportador, nunca a mano), PNG nuevos en port/assets/final_fall/images/, tests/fusion/test_layout.py, docs/INVENTARIO.md (párrafo del parallax), docs/DECISIONES.md (solo tu sección "A18a") y entregas/entrega-2026-12-06-A18a.md (reescríbela).
- original/ y decompiled/ son solo lectura. No corras mfa_reader.py por línea de comandos.
- Todo lo que no sea parallax queda igual en los layouts: compara antes y después.

QUÉ HACER: los pasos 1, 2 y 3 del encargo original (commits "A18a: decodificar KcBoxB", "A18a: parallax en los layouts", "A18a: pruebas"), con estos cambios:
- Paso 2: cada entrada de "parallax" lleva object, handle, x, y, layer, width, height, image, flags_raw, colors_raw, alterable_values (lista vacía si no hay), y D, E, F, G leídos de los eventos decodificados (F9 #236; F10 #162, no #161), null si el evento no asigna. Orden estable (por frame y orden de instancias). skipped_instances baja en lo que corresponda; explica la cuenta.
- Paso 3: la prueba c) pasa a ser: Level_Parallax_Piece 2 en act1 D 0.88, G −0.1; hp1.4 en act1 D 0.95, F 0, G 0; hp1. 3 en act2 D 0.9. Añade la de imágenes del punto 3 y que cada image exista como PNG en port/assets/final_fall/images. La prueba de determinismo (regeneración igual a los bytes commiteados) tiene que seguir pasando.
- DECISIONES, sección A18a: en las filas "schema_version" y "F/G sin asignar" marca "- [x] Orquestador" con la decisión (schema 1 con clave nueva; null en el JSON, el renderizador usa 0). No toques las filas de Zuy.

AL TERMINAR
- Suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1. Debe decir RESULTADO: OK.
- Reescribe entregas/entrega-2026-12-06-A18a.md: archivos creados y modificados, tabla de piezas por acto (nombre, x, y, w, h, image, D, E, F, G), PNG añadidos, cuentas de skipped antes y después, resultado de la suite y dudas.
- No hagas merge ni push.
```
