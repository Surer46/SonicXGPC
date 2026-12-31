"""Genera nucleo/md_trig_tablas.h desde md_trig.gd (no editar a mano)."""
import re
from pathlib import Path
R = Path(__file__).resolve().parents[1]
gd = (R.parent / "port/engine/simulation/math/md_trig.gd").read_text(encoding="utf8")
out = ["// Generado por herramientas/genera_tablas.py. No editar.", "#pragma once", "#include <cstdint>", "", "namespace cosmic {"]
for name, size in (("SINE", 256), ("ANGLE_DATA", 257)):
    nums = [int(n) for n in re.findall(r"-?\d+", re.search(rf"const {name} := \[(.*?)\]", gd, re.S).group(1))]
    assert len(nums) == size, (name, len(nums))
    out.append(f"inline constexpr int16_t {name}[{size}] = {{")
    out += ["\t" + ", ".join(map(str, nums[i:i + 16])) + "," for i in range(0, size, 16)]
    out.append("};")
out.append("} // namespace cosmic")
(R / "nucleo/md_trig_tablas.h").write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
