// Forma de la superficie al aterrizar en un ángulo empinado (player_surface.gd).
// No cambia el cuerpo.
#pragma once
#include <array>
#include <cstdint>
#include "cuerpo.h"
#include "terreno.h"

namespace cosmic {

using Profundidad = std::array<int64_t, static_cast<std::size_t>(constantes::SURFACE_HALF_SAMPLES * 2 + 1)>;

bool es_empinada(int64_t angulo);
bool transitable(const Mapa &mapa, const Cuerpo &c, int64_t angulo);
int64_t doblez(const Profundidad &p, int64_t i);
bool es_bulto(const Profundidad &p, int64_t i, int64_t primero, int64_t ultimo);
bool continua(const Profundidad &p, int64_t siguiente, int64_t desde);
int64_t lanza(const Mapa &mapa, const Cuerpo &c, int64_t cx, int64_t cy, int64_t cs, int64_t sn, int64_t s, int64_t alcance);

} // namespace cosmic
