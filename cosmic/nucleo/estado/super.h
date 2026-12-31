// Forma Super del jugador (player_super.gd).
#pragma once
#include <cstdint>
#include "cuerpo.h"
#include "estado/avisos_estado.h"

namespace cosmic::estado {

struct EstadoSuper {
	bool active = false;
	int64_t transform_ticks = 0;
	int64_t ring_ticks = 0;
};

// Datos que lee try_start desde fuera de EstadoSuper.
struct DatosSuper {
	bool super_allowed = false;
	int64_t rings = 0;
	bool hurt = false;
	bool dead = false;
	bool drowning = false;
	bool frozen = false;
	bool control_locked = false;
	int64_t transform_ticks_personaje = 0; // character.super_transform_ticks
	int64_t shield_move = 0;
};

void super_usa_boton(EstadoSuper &sp, const Cuerpo &c, const DatosSuper &d, bool super_pressed, AvisosEstado &v);
void super_intenta_cancelar(EstadoSuper &sp, const Cuerpo &c, bool super_pressed, AvisosEstado &v);
void super_intenta_iniciar(EstadoSuper &sp, const Cuerpo &c, const DatosSuper &d, bool super_pressed, AvisosEstado &v);
bool super_sostiene(EstadoSuper &sp, AvisosEstado &v); // hold
void super_gasta(EstadoSuper &sp, int64_t &rings, AvisosEstado &v); // spend
void super_revierte(EstadoSuper &sp, AvisosEstado &v); // revert

} // namespace cosmic::estado
