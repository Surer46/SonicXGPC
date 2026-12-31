#include "sensores.h"

namespace cosmic {
using namespace constantes;

Par mas_cercano(int64_t d_primario, int64_t d_secundario, int64_t si_marcado, const Cuerpo &c) {
	int64_t a = c.ranuras[RANURA_SECUNDARIA];
	int64_t cerca = d_secundario;
	int64_t lejos = d_primario;
	if (d_secundario > d_primario) {
		a = c.ranuras[RANURA_PRIMARIA];
		cerca = d_primario;
		lejos = d_secundario;
	}
	if (a == FLAGGED_ANGLE) {
		a = si_marcado;
	}
	return Par{ cerca, lejos, a };
}

Par par_suelo(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y) {
	const int64_t sy = py + radio_y;
	const int64_t dr = sensor_suelo(mapa, c, px + radio_x, sy, RANURA_PRIMARIA, true);
	const int64_t dl = sensor_suelo(mapa, c, px - radio_x, sy, RANURA_SECUNDARIA, true);
	return mas_cercano(dr, dl, 0, c);
}

Par par_techo(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y) {
	const int64_t sy = py - radio_y;
	const int64_t dr = sensor_techo(mapa, c, px + radio_x, sy, RANURA_PRIMARIA, false);
	const int64_t dl = sensor_techo(mapa, c, px - radio_x, sy, RANURA_SECUNDARIA, false);
	return mas_cercano(dr, dl, ANGLE_HALF_TURN, c);
}

Par par_derecha(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y) {
	const int64_t sx = px + radio_y;
	const int64_t dr = sensor_pared_derecha(mapa, c, sx, py - radio_x, RANURA_PRIMARIA, false);
	const int64_t dl = sensor_pared_derecha(mapa, c, sx, py + radio_x, RANURA_SECUNDARIA, false);
	return mas_cercano(dr, dl, ANGLE_QUADRANT_MASK, c);
}

Par par_izquierda(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py, int64_t radio_x, int64_t radio_y) {
	const int64_t sx = px - radio_y;
	const int64_t dr = sensor_pared_izquierda(mapa, c, sx, py - radio_x, RANURA_PRIMARIA, false);
	const int64_t dl = sensor_pared_izquierda(mapa, c, sx, py + radio_x, RANURA_SECUNDARIA, false);
	return mas_cercano(dr, dl, ANGLE_RIGHT_ANGLE, c);
}

int64_t pared_derecha_aire(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py) {
	return sensor_pared_derecha(mapa, c, px + PUSH_SENSOR_DISTANCE, py, RANURA_PRIMARIA, false);
}

int64_t pared_izquierda_aire(const Mapa &mapa, Cuerpo &c, int64_t px, int64_t py) {
	return sensor_pared_izquierda(mapa, c, px - PUSH_SENSOR_DISTANCE, py, RANURA_PRIMARIA, false);
}

int64_t sensor_suelo(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba) {
	return sensor(mapa, c, true, sy, sx, TILE_SIZE, false, ranura, arriba);
}

int64_t sensor_techo(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba) {
	return sensor(mapa, c, true, sy ^ TILE_MASK, sx, -TILE_SIZE, true, ranura, arriba);
}

int64_t sensor_pared_derecha(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba) {
	return sensor(mapa, c, false, sx, sy, TILE_SIZE, false, ranura, arriba);
}

int64_t sensor_pared_izquierda(const Mapa &mapa, Cuerpo &c, int64_t sx, int64_t sy, int64_t ranura, bool arriba) {
	return sensor(mapa, c, false, sx ^ TILE_MASK, sy, -TILE_SIZE, true, ranura, arriba);
}

int64_t sensor(const Mapa &mapa, Cuerpo &c, bool vertical, int64_t a_lo_largo, int64_t a_traves, int64_t paso,
		bool volteado, int64_t ranura, bool arriba) {
	const std::size_t r = static_cast<std::size_t>(ranura);
	const Mirada m{ c.capa, vertical, volteado, arriba };
	int64_t angulo = c.ranuras[r];
	const int64_t d = busca_suelo(mapa, m, a_lo_largo, a_traves, paso, angulo);
	c.ranuras[r] = angulo;
	c.cruzados[r] = FLAGGED_ANGLE;
	if (angulo == FLAGGED_ANGLE) {
		int64_t cruzado = FLAGGED_ANGLE;
		if (altura_vista(mapa, m, a_lo_largo, a_traves, cruzado) == 0) {
			c.cruzados[r] = cruzado;
		}
	}
	return d;
}

} // namespace cosmic
