// Salto de pared de Sonic (sonic_wall_jump.gd).
#pragma once
#include <cstdint>
#include "personajes/personaje.h"

namespace cosmic {

struct SaltoPared {
	bool pegado = false; // stuck
	int64_t contador = 0;
	int64_t lado = 0; // side
	int64_t hueco = 0; // gap

	void reinicia(); // reset
	bool intenta(Turno &t); // try_wall_stick
	// wall_stuck_step. quien: para el aterrizaje al resbalar hasta el suelo.
	bool paso(Personaje &quien, Turno &t);
	void suelta(Turno &t); // release_wall
};

} // namespace cosmic
