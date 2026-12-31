// La parte del tick que va del movimiento a los rebotes y velocidades propias
// (Player.step), con el personaje dentro, para cruzar una sola vez.
#pragma once
#include <cstdint>
#include "personajes/tick.h"

namespace cosmic {

enum class Modo : int64_t { SUELO, RODAR, AIRE };

// desde_*: la posición antes de moverse (PlayerTerrain.keep_center_out).
// sigue: retoma con el mismo Tramo tras un corte MATAR o RAMPA.
// Con MATAR y RAMPA faltan los pasos de después: tras RAMPA con try_ramp en
// true, quien llama hace rebound_after_move y speed_after_move.
Corte paso_jugador(Personaje &quien, Turno &t, Tramo &tr, Modo modo, bool sigue, int64_t desde_x, int64_t desde_y);

} // namespace cosmic
