// Trigonometría entera al estilo Mega Drive. Port literal de md_trig.gd.
// Sin nada de Godot: solo se incluye la biblioteca estándar.
#pragma once
#include <cstdint>

namespace cosmic {
// Ángulos de 0 a 255; 256 = 1.0.
int64_t sin_md(int64_t a);
int64_t cos_md(int64_t a);
// Ángulo del vector (x, y), con Y hacia abajo.
int64_t calc_angle(int64_t x, int64_t y);
} // namespace cosmic
