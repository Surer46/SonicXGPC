// Estado de cámara del jugador (player_look.gd).
#pragma once
#include <array>
#include <cstdint>
#include "constantes.h"
#include "cuerpo.h"
#include "entrada.h"

namespace cosmic::estado {

struct Mirada {
	std::array<int64_t, constantes::POS_RECORD_ENTRIES * 2> pos_record{};
	int64_t pos_record_index = 0;
	int64_t camera_bias_offset = 0;
	int64_t look_delay_counter = 0;
	bool look_moves_camera = true;
	bool registro_listo = false;
};

void mirada_reinicia_registro(Mirada &m, Cuerpo &c); // reset_pos_record
int64_t mirada_x_registrada(const Mirada &m, int64_t n); // recorded_x
void mirada_registra(Mirada &m, const Cuerpo &c); // record_pos
void mirada_vuelve(Mirada &m); // reset_scr_part2
void mirada_reset(Mirada &m); // reset_scr
void mirada_mira(Mirada &m, const Entrada &e); // lookup

} // namespace cosmic::estado
