// Reparto del desplazamiento de un tick en subpasos (player_substeps.gd). La
// división entera trunca hacia cero, igual que en GDScript.
#pragma once
#include <algorithm>
#include <cstdint>
#include <cstdlib>
#include "constantes.h"

namespace cosmic {

inline int64_t numero_subpasos(int64_t vx, int64_t vy) {
	const int64_t mayor = std::max(std::llabs(vx), std::llabs(vy));
	if (mayor <= constantes::SUBSTEP_MAX_SUB) {
		return 1;
	}
	return (mayor + constantes::SUBSTEP_MAX_SUB - 1) / constantes::SUBSTEP_MAX_SUB;
}

inline int64_t tramo_subpaso(int64_t total, int64_t i, int64_t pasos) {
	return (total * (i + 1)) / pasos - (total * i) / pasos;
}

} // namespace cosmic
