// Peel-out de Sonic (sonic_peelout.gd).
#pragma once
#include <cstdint>
#include "personajes/personaje.h"

namespace cosmic {

struct Peelout {
	bool activo = false;
	int64_t contador = 0;

	bool intenta(Turno &t); // try_start
	Corte paso(Turno &t, Tramo &tr); // step: FIN o MATAR
	void cancela();
};

} // namespace cosmic
