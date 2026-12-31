// Chaos dash de Sonic (sonic_chaos_dash.gd).
#pragma once
#include <cstdint>
#include "personajes/personaje.h"

namespace cosmic {

struct ChaosDash {
	int64_t contador = 0;
	bool disparado = false; // fired

	bool impulsando(const Turno &t) const; // is_boosting
	void paso(Turno &t); // step
	void reinicia(); // reset
};

} // namespace cosmic
