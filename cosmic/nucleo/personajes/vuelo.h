// Vuelo y nado de Tails (tails_flight.gd).
#pragma once
#include <cstdint>
#include "personajes/personaje.h"

namespace cosmic {

struct Vuelo {
	// Muestra en bucle que está sonando (_sound).
	enum class Muestra : int64_t { NINGUNA, VUELO, CANSADO };

	bool activo = false;
	int64_t ticks = 0; // ticks_left
	int64_t aleteo = -1; // flap_ticks
	bool lanzado = false; // launched
	Muestra muestra = Muestra::NINGUNA;

	void intenta(Turno &t); // try_start
	void paso(Turno &t); // step
	void cae_en_bola(Turno &t); // drop_into_ball
	void para(Turno &t); // stop
	Pose pose(const Turno &t) const;
	bool sube(const Cuerpo &c) const; // rising

private:
	void suena(Turno &t); // _update_sound
	void calla(Turno &t); // _stop_sound
};

} // namespace cosmic
