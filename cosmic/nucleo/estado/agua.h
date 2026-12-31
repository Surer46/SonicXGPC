// Agua y aire del jugador (player_water.gd).
// breathing_ticks es solo dibujo (player_animator.gd) y no está aquí.
#pragma once
#include <cstdint>
#include "constantes.h"
#include "cuerpo.h"
#include "estado/avisos_estado.h"
#include "estado/hielo.h"
#include "estado/salud.h"

namespace cosmic::estado {

struct EstadoAgua {
	bool underwater = false;
	bool drowning = false;
	int64_t air_left = constantes::AIR_START;
	int64_t air_timer = 0; // _air_timer (obj0a_timer)
	int64_t air_number_timer = 0; // _air_number_timer
	int64_t drown_timer = 0; // _drown_timer
};

void agua_actualiza(Cuerpo &c, EstadoAgua &ag, EstadoSalud &s, bool hay_agua, int64_t nivel_y,
		AvisosEstado &v); // water
void agua_cuenta_aire(Cuerpo &c, EstadoAgua &ag, EstadoSalud &s, AvisosEstado &v); // air_countdown
void agua_ahoga(Cuerpo &c, EstadoAgua &ag, AvisosEstado &v); // drown
bool agua_puede_respirar(const EstadoAgua &ag, const EstadoSalud &s, const EstadoHielo &h); // can_breathe
void agua_respira(Cuerpo &c, EstadoAgua &ag, AvisosEstado &v); // breathe

} // namespace cosmic::estado
