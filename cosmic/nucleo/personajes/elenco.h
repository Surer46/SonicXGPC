// Los personajes de un jugador, cada uno con su estado, y cuál se elige. Un
// Elenco por jugador.
#pragma once
#include <cstdint>
#include "personajes/sonic.h"
#include "personajes/tails.h"

namespace cosmic {

enum class Quien : int32_t { SONIC, TAILS, KNUCKLES };

struct Elenco {
	Sonic sonic;
	Tails tails;
	// Sitio de Knuckles: hasta que exista su subclase de Personaje
	// (nucleo/knuckles/), la base, sin habilidades.
	Personaje knuckles;

	Personaje &de(Quien quien) {
		if (quien == Quien::TAILS) {
			return tails;
		}
		if (quien == Quien::KNUCKLES) {
			return knuckles;
		}
		return sonic;
	}
};

} // namespace cosmic
