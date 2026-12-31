// El tick de suelo, rodar y aire completo, con los ganchos del personaje dentro
// (PlayerGround.ground_step, PlayerRoll.roll_step, PlayerAir.air_step). Los
// cortes de movimiento_*.h siguen valiendo; esto es el camino al lado.
//
// Devuelve FIN, o MATAR o RAMPA, que son de fuera. Entonces quien llama ejecuta
// los avisos, atiende el corte y, como en movimiento_suelo.h, llama a tick_sigue
// con el mismo Tramo (tras RAMPA, solo si try_ramp devuelve false). ACCION y
// ATERRIZA no salen de aquí.
#pragma once
#include "personajes/personaje.h"

namespace cosmic {

Corte tick_suelo(Personaje &quien, Turno &t, Tramo &tr);
Corte tick_rodar(Personaje &quien, Turno &t, Tramo &tr);
Corte tick_aire(Personaje &quien, Turno &t, Tramo &tr);
Corte tick_sigue(Personaje &quien, Turno &t, Tramo &tr, bool en_aire);

} // namespace cosmic
