// Sensores de terreno del jugador (player_sensors.gd). Leen el mapa y escriben
// las ranuras de ángulo y los ángulos cruzados del cuerpo. La capa es la suya.
#pragma once
#include <cstdint>
#include "cuerpo.h"
#include "terreno.h"

namespace cosmic {

inline constexpr int64_t RANURA_PRIMARIA = 0;
inline constexpr int64_t RANURA_SECUNDARIA = 1;

// Vector3i de los pares de sensores: (más cercano, otro, ángulo).
struct Par {
	int64_t cerca = 0;
	int64_t lejos = 0;
	int64_t angulo = 0;
};

Par mas_cercano(int64_t d_primario, int64_t d_secundario, int64_t si_marcado, const Cuerpo &c);

Par par_suelo(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y);
Par par_techo(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y);
Par par_derecha(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y);
Par par_izquierda(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y);
int64_t pared_derecha_aire(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py);
int64_t pared_izquierda_aire(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py);

int64_t sensor_suelo(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba);
int64_t sensor_techo(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba);
int64_t sensor_pared_derecha(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba);
int64_t sensor_pared_izquierda(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba);
int64_t sensor(const Mapa &mapa, Cuerpo &c, bool vertical, int64_t a_lo_largo, int64_t a_traves, int64_t paso,
		bool volteado, int64_t ranura, bool arriba);

} // namespace cosmic
