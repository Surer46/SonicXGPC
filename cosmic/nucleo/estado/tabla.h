// Estado de la tabla (snowboard) del jugador (player_board.gd).
// pose y _ground_pose son solo dibujo (player_animator.gd) y no están aquí;
// trick_ticks sí afecta a la física y se actualiza en tabla_avanza_truco.
#pragma once
#include <cstdint>
#include "cuerpo.h"
#include "entrada.h"
#include "estado/avisos_estado.h"
#include "terreno.h"

namespace cosmic::estado {

struct EstadoTabla {
	bool riding = false;
	bool fell = false;
	bool dropped = false;
	int64_t trick_ticks = 0;
};

void tabla_reinicia(EstadoTabla &tb); // reset
void tabla_monta(const Mapa &mapa, Cuerpo &c, EstadoTabla &tb, AvisosEstado &v); // mount
Entrada tabla_filtra(const Entrada &e); // filter
int64_t tabla_velocidad(const Cuerpo &c); // speed_of
void tabla_pon_velocidad(Cuerpo &c, int64_t valor); // set_speed
int64_t tabla_grados_pendiente(const Cuerpo &c); // slope_degrees
void tabla_conduce(Cuerpo &c); // ride
void tabla_inicia_truco(Cuerpo &c, EstadoTabla &tb); // start_trick
bool tabla_cae(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoTabla &tb, bool dead, AvisosEstado &v); // fall
void tabla_avanza_truco(const Cuerpo &c, EstadoTabla &tb); // cuenta de trick_ticks en update_pose

} // namespace cosmic::estado
