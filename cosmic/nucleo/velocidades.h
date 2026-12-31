// Velocidades del momento (player_speeds.gd). Funciones puras sobre los ajustes:
// no hay cortes ni avisos.
#pragma once
#include <cstdint>
#include "cuerpo.h"

namespace cosmic {

int64_t velocidad_tope(const Ajustes &a); // top_speed
int64_t aceleracion(const Ajustes &a); // accel
int64_t frenado(const Ajustes &a); // decel
int64_t friccion_suelo(const Ajustes &a); // friction_value
int64_t aceleracion_aire(const Ajustes &a); // air_accel
int64_t friccion_rodar(const Ajustes &a); // roll_friction

} // namespace cosmic
