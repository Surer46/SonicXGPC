"""Compara dos carpetas de huellas (huellas.gd y caidas.gd), antes y después.

Uso: python -I tools/giros/comparar_huellas.py <carpeta_antes> <carpeta_despues>
Cada carpeta lleva giros_*.jsonl, suelo_*.jsonl y caidas_*.jsonl.
"""
import glob
import json
import os
import sys
from collections import Counter

# Resultados que cuentan como fallo.
BAD = ('suelta', 'clava', 'frena', 'atraviesa')
# Los primeros campos de cada línea identifican el recorrido.
KEY_FIELDS = 8


def load(folder, kind):
    """Recorrido -> (huella, (resultado, x, y, gsp, ángulo, tick))."""
    runs = {}
    for path in glob.glob(os.path.join(folder, f'{kind}_*.jsonl')):
        with open(path, encoding='utf8') as lines:
            for line in lines:
                row = json.loads(line)
                runs[tuple(row[:KEY_FIELDS])] = (row[KEY_FIELDS], tuple(row[KEY_FIELDS + 1:]))
    return runs


def report(kind, before, after):
    common = set(before) & set(after)
    changed = [r for r in common if before[r][0] != after[r][0]]
    fixed = [r for r in common if before[r][1][0] in BAD and after[r][1][0] not in BAD]
    new = [r for r in common if before[r][1][0] not in BAD and after[r][1][0] in BAD]
    print(kind, 'recorridos', len(before), len(after),
          'cambian', len(changed), dict(Counter(r[0] for r in changed)),
          '| fallos', sum(v[1][0] in BAD for v in before.values()),
          '->', sum(v[1][0] in BAD for v in after.values()),
          '| arreglados', len(fixed), 'nuevos', len(new))
    for run in sorted(new, key=str)[:12]:
        print('  NUEVO', run, 'antes', before[run][1], 'ahora', after[run][1])
    where = Counter((r[0], before[r][1][1] // 64 * 64, before[r][1][2] // 64 * 64,
                     before[r][1][0]) for r in fixed)
    print('  arreglados en', where.most_common(8))
    others = Counter((r[0], before[r][1][0], after[r][1][0])
                     for r in changed if r not in fixed and r not in new)
    print('  otros cambios', others.most_common(10))


def main():
    for kind in ('giros', 'suelo', 'caidas'):
        before, after = load(sys.argv[1], kind), load(sys.argv[2], kind)
        if after:
            report(kind, before, after)


if __name__ == '__main__':
    main()
