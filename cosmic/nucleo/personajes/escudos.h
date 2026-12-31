// Habilidades de los escudos de fuego, rayo y burbuja (player_shield_moves.gd).
#pragma once
#include <cstdint>
#include "personajes/personaje.h"

namespace cosmic {

struct Escudos {
	// PlayerShieldMoves.Move.
	enum class Movimiento : int64_t { NINGUNO, FUEGO, RAYO, BURBUJA };

	Movimiento movimiento = Movimiento::NINGUNO;
	bool usado = false; // used
	bool rebote_pendiente = false; // bounce_pending
	// Dónde estaba al reiniciar el rastro (REINICIA_RASTRO).
	int64_t rastro_x = 0;
	int64_t rastro_y = 0;

	void cancela();
	void reinicia(); // reset
	void intenta(Turno &t); // try_start
	void aterriza_con_escudo(); // land
	void rebote_de_fuera(const Cuerpo &c); // check_external_bounce
	void rebota(Turno &t); // bounce
};

} // namespace cosmic
