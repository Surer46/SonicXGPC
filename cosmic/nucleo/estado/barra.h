// Colgado de un Rotate Block o de una barra (player_hang.gd).
// El núcleo solo guarda los identificadores que le da quien llama.
#pragma once
#include <cstdint>
#include "cuerpo.h"
#include "entrada.h"
#include "estado/avisos_estado.h"

namespace cosmic::estado {

struct EstadoBarra {
	int32_t wheel_id = -1; // hang_wheel
	int32_t arm = -1; // hang_arm
	int32_t bar_id = -1; // hang_bar

	bool colgado() const { return wheel_id != -1 || bar_id != -1; }
};

void barra_agarra_rueda(Cuerpo &c, EstadoBarra &b, int32_t wheel_id, int32_t arm, AvisosEstado &v); // grab_hang
void barra_agarra(Cuerpo &c, EstadoBarra &b, int32_t bar_id, AvisosEstado &v); // grab_bar
void barra_suelta(EstadoBarra &b); // release_hang
void barra_paso(Cuerpo &c, const Entrada &e, const Ajustes &a, EstadoBarra &b, AvisosEstado &v); // hang_step

} // namespace cosmic::estado
