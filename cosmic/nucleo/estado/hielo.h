// Estado de congelación del jugador (player_freeze.gd).
#pragma once
#include "cuerpo.h"
#include "estado/avisos_estado.h"
#include "terreno.h"

namespace cosmic::estado {

struct EstadoSalud;
struct EstadoSuper;

struct EstadoHielo {
	bool frozen = false;
	bool ice_knocked = false;
};

void hielo_congela(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoHielo &h, EstadoSalud &s,
		const EstadoSuper &sp, bool presentando, AvisosEstado &v); // freeze
void hielo_retroceso(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoHielo &h, EstadoSalud &s,
		AvisosEstado &v); // knock_back
void hielo_descongela(EstadoHielo &h); // thaw

} // namespace cosmic::estado
