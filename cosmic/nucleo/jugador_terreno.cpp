#include "jugador_terreno.h"
#include <algorithm>
#include <cstdlib>
#include "pista.h"

namespace cosmic {
using namespace constantes;

static int64_t signo(int64_t v) {
	return (v > 0) - (v < 0);
}

void equilibrio(const Mapa &mapa, Cuerpo &c) {
	c.balance = 0;
	if (!c.grounded || c.rolling || c.spindash || c.drowning) {
		return;
	}
	if (c.move_lock != 0 || c.gsp != 0) {
		return;
	}
	if (((c.ground_angle + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK) != 0) {
		return;
	}
	if (c.on_object) {
		return;
	}
	const int64_t pies = c.pixel_y() + c.height_radius;
	const int64_t px = c.pixel_x();
	if (sonda_suelo(mapa, c, pies, px).distancia < BALANCE_MIN_FLOOR_DISTANCE) {
		return;
	}
	if (!sonda_suelo(mapa, c, pies, px + c.width_radius).hay_celda) {
		c.balance = 1;
	} else if (!sonda_suelo(mapa, c, pies, px - c.width_radius).hay_celda) {
		c.balance = -1;
	}
}

Sonda sonda_suelo(const Mapa &mapa, const Cuerpo &c, int64_t sy, int64_t sx) {
	int64_t angulo = -1; // ningún ángulo de celda es negativo
	const int64_t d = busca_suelo(mapa, Mirada{ c.capa, true, false, true }, sy, sx, TILE_SIZE, angulo);
	return Sonda{ d, angulo != -1 };
}

bool centro_en_solido(const Mapa &mapa, const Cuerpo &c) {
	return solido_jugador(mapa, c, c.pixel_x(), c.pixel_y());
}

bool solido_jugador(const Mapa &mapa, const Cuerpo &c, int64_t px, int64_t py) {
	const Celda *t = mapa.celda_en(c.capa, px, py);
	if (t == nullptr || t->solo_arriba) {
		return false;
	}
	const int64_t h = t->alturas[static_cast<std::size_t>(px & TILE_MASK)];
	const int64_t ry = py & TILE_MASK;
	if (h > 0) {
		return ry >= TILE_SIZE - h;
	}
	if (h < 0) {
		return ry < -h;
	}
	return false;
}

bool cabe_de_pie(const Mapa &mapa, Cuerpo &c) {
	const int64_t px = c.pixel_x();
	const int64_t py = c.pixel_y();
	const int64_t arriba = py - c.stand_rise;
	for (int64_t y = arriba - BODY_CLIP_MARGIN; y < py; y++) {
		if (solido_jugador(mapa, c, px, y)) {
			return false;
		}
	}
	const auto guardadas = c.ranuras;
	const Par p = par_techo(mapa, c, px, arriba, c.ancho_personaje, c.alto_personaje);
	c.ranuras = guardadas;
	return -p.cerca < c.alto_personaje - BODY_CLIP_MARGIN;
}

bool empuja_abajo(const Mapa &mapa, Cuerpo &c, int64_t pixeles) {
	int64_t movidos = pixeles;
	if (!centro_en_solido(mapa, c)) {
		const int64_t guardada = c.ranuras[RANURA_PRIMARIA];
		const int64_t sitio = sensor_suelo(mapa, c, c.pixel_x(), c.pixel_y(), RANURA_PRIMARIA, false);
		c.ranuras[RANURA_PRIMARIA] = guardada;
		// clampi de Godot, también con pixeles < 0.
		movidos = sitio < 0 ? 0 : (sitio > pixeles ? pixeles : sitio);
	}
	c.y_sub += movidos * SUBPIXELS_PER_PIXEL;
	return pixeles - movidos < BODY_CLIP_MARGIN;
}

bool centro_fuera(const Mapa &mapa, Cuerpo &c, int64_t desde_x_sub, int64_t desde_y_sub) {
	const int64_t x0 = desde_x_sub >> SUBPIXEL_SHIFT;
	const int64_t y0 = desde_y_sub >> SUBPIXEL_SHIFT;
	const int64_t dx = c.pixel_x() - x0;
	const int64_t dy = c.pixel_y() - y0;
	const int64_t n = std::max(std::llabs(dx), std::llabs(dy));
	if (n == 0 || solido_jugador(mapa, c, x0, y0)) {
		return false;
	}
	Punto libre{ x0, y0 };
	for (int64_t i = 1; i < n + 1; i++) {
		const Punto aqui{ x0 + dx * i / n, y0 + dy * i / n };
		if (!solido_jugador(mapa, c, aqui.x, aqui.y)) {
			libre = aqui;
			continue;
		}
		bool choca_x = aqui.x != libre.x && solido_jugador(mapa, c, aqui.x, libre.y);
		bool choca_y = aqui.y != libre.y && solido_jugador(mapa, c, libre.x, aqui.y);
		if (!choca_x && !choca_y) {
			choca_x = aqui.x != libre.x;
			choca_y = aqui.y != libre.y;
		}
		c.x_sub = (libre.x * SUBPIXELS_PER_PIXEL) | (c.x_sub & SUBPIXEL_MASK);
		c.y_sub = (libre.y * SUBPIXELS_PER_PIXEL) | (c.y_sub & SUBPIXEL_MASK);
		if (choca_x) {
			c.xsp = 0;
		}
		if (choca_y) {
			c.ysp = 0;
		}
		if (c.grounded) {
			c.gsp = 0;
		}
		return true;
	}
	return false;
}

bool aparta_del_borde(const Mapa &mapa, Cuerpo &c) {
	const int64_t guardada = c.ranuras[RANURA_PRIMARIA];
	const int64_t pie = c.pixel_y() + c.height_radius;
	bool apartado = false;
	for (const int64_t lado : { int64_t{ 1 }, int64_t{ -1 } }) {
		const int64_t al_lado = distancia_pared(mapa, c, lado);
		const int64_t borde = distancia_pared_en(mapa, c, lado, pie);
		if (al_lado <= WALL_LEDGE_MAX_WIDTH && borde < 0 && al_lado - borde <= WALL_LEDGE_MAX_WIDTH) {
			c.x_sub += (lado * borde) * SUBPIXELS_PER_PIXEL;
			c.xsp = 0;
			apartado = true;
			break;
		}
	}
	c.ranuras[RANURA_PRIMARIA] = guardada;
	return apartado;
}

int64_t distancia_pared_en(const Mapa &mapa, Cuerpo &c, int64_t lado, int64_t y) {
	if (lado < 0) {
		return pared_izquierda_aire(mapa, c, c.pixel_x(), y);
	}
	return pared_derecha_aire(mapa, c, c.pixel_x(), y);
}

int64_t distancia_pared(const Mapa &mapa, Cuerpo &c, int64_t lado) {
	const int64_t guardada = c.ranuras[RANURA_PRIMARIA];
	const int64_t d = distancia_pared_en(mapa, c, lado, c.pixel_y());
	c.ranuras[RANURA_PRIMARIA] = guardada;
	return d;
}

void paredes_en_suelo(const Mapa &mapa, Cuerpo &c) {
	if (((c.ground_angle + GROUND_WALL_CHECK_OFFSET) & ANGLE_HALF_TURN) != 0) {
		return;
	}
	if (c.gsp == 0) {
		return;
	}
	const int64_t desfase = c.gsp > 0 ? (ANGLE_FULL_TURN - ANGLE_RIGHT_ANGLE) : ANGLE_RIGHT_ANGLE;
	const int64_t prueba = (c.ground_angle + desfase) & 0xFF;
	int64_t d = sitio_delante(mapa, c, prueba, true);
	const int64_t q = (prueba + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	// Solo si d viene del sensor lateral (a 45° exactos puede venir del de suelo).
	const bool lateral = q == redondea_cuadrante(prueba) && (q == ANGLE_RIGHT_ANGLE || q == ANGLE_QUADRANT_MASK);
	Punto s = lateral ? punto_empuje(prueba, c.x_sub + c.xsp, c.y_sub + c.ysp) : Punto{};
	if (d >= 0 || (lateral && suelo_llega_al_sensor(mapa, c, s))) {
		if (!lateral || (prueba & PUSH_SENSOR_FLAT_MASK) != 0) {
			return;
		}
		s.y -= PUSH_SENSOR_FLAT_Y_OFFSET;
		if (q == ANGLE_RIGHT_ANGLE) {
			d = sensor_pared_izquierda(mapa, c, s.x, s.y, RANURA_PRIMARIA, false);
		} else {
			d = sensor_pared_derecha(mapa, c, s.x, s.y, RANURA_PRIMARIA, false);
		}
		if (d >= 0 || suelo_llega_al_sensor(mapa, c, s)) {
			return;
		}
	}
	// A507: el final vertical de una curva cerrada no es un muro.
	if (lateral && curva_delante(mapa, c)) {
		return;
	}
	d *= SUBPIXELS_PER_PIXEL;
	const int64_t empuje_max = WALL_PUSH_OUT_MAX_PX * SUBPIXELS_PER_PIXEL;
	if (q == 0) {
		c.ysp += d;
	} else if (q == ANGLE_RIGHT_ANGLE) {
		const int64_t previo = c.xsp;
		c.xsp -= d;
		if (previo < 0 && c.xsp > empuje_max) {
			c.xsp = 0;
		}
		golpe_pared(c);
	} else if (q == ANGLE_HALF_TURN) {
		c.ysp -= d;
	} else {
		const int64_t previo = c.xsp;
		c.xsp += d;
		if (previo > 0 && c.xsp < -empuje_max) {
			c.xsp = 0;
		}
		golpe_pared(c);
	}
}

bool suelo_llega_al_sensor(const Mapa &mapa, Cuerpo &c, Punto sensor_empuje) {
	int64_t x = c.pixel_x();
	int64_t pie = c.pixel_y() + c.height_radius;
	const int64_t paso = signo(sensor_empuje.x - x);
	const auto guardadas = c.ranuras;
	bool continuo = true;
	int64_t ultima_subida = 0;
	while (continuo && x != sensor_empuje.x) {
		x += paso;
		const int64_t subida = -sensor_suelo(mapa, c, x, pie, RANURA_PRIMARIA, true);
		continuo = subida <= ultima_subida + MAX_CLIMB_PER_COLUMN;
		ultima_subida = std::max<int64_t>(subida, 0);
		pie -= subida;
	}
	c.ranuras = guardadas;
	return continuo && pie < sensor_empuje.y;
}

void golpe_pared(Cuerpo &c) {
	c.gsp = 0;
	c.pushing = true;
}

int64_t sitio_delante(const Mapa &mapa, Cuerpo &c, int64_t prueba, bool con_velocidad) {
	int64_t px = c.x_sub;
	int64_t py = c.y_sub;
	if (con_velocidad) {
		px += c.xsp;
		py += c.ysp;
	}
	px >>= SUBPIXEL_SHIFT;
	py >>= SUBPIXEL_SHIFT;
	c.ranuras[RANURA_PRIMARIA] = prueba;
	c.ranuras[RANURA_SECUNDARIA] = prueba;
	const int64_t q = redondea_cuadrante(prueba);
	// CalcRoomInFront usa lrb_solid en las cuatro direcciones.
	if (q == 0) {
		return sensor_suelo(mapa, c, px, py + FRONT_SENSOR_DISTANCE, RANURA_PRIMARIA, false);
	}
	if (q == ANGLE_HALF_TURN) {
		return sensor_techo(mapa, c, px, py - FRONT_SENSOR_DISTANCE, RANURA_PRIMARIA, false);
	}
	const Punto s = punto_empuje(prueba, c.x_sub + (con_velocidad ? c.xsp : 0), c.y_sub + (con_velocidad ? c.ysp : 0));
	if (q == ANGLE_RIGHT_ANGLE) {
		return sensor_pared_izquierda(mapa, c, s.x, s.y, RANURA_PRIMARIA, false);
	}
	return sensor_pared_derecha(mapa, c, s.x, s.y, RANURA_PRIMARIA, false);
}

Punto punto_empuje(int64_t prueba, int64_t en_x_sub, int64_t en_y_sub) {
	const int64_t lado = redondea_cuadrante(prueba) == ANGLE_RIGHT_ANGLE ? -1 : 1;
	int64_t y = en_y_sub >> SUBPIXEL_SHIFT;
	if ((prueba & PUSH_SENSOR_FLAT_MASK) == 0) {
		y += PUSH_SENSOR_FLAT_Y_OFFSET;
	}
	return Punto{ (en_x_sub >> SUBPIXEL_SHIFT) + lado * PUSH_SENSOR_DISTANCE, y };
}

int64_t sitio_pared(const Mapa &mapa, Cuerpo &c, int64_t dir) {
	const int64_t desfase = dir > 0 ? (ANGLE_FULL_TURN - ANGLE_RIGHT_ANGLE) : ANGLE_RIGHT_ANGLE;
	const auto guardadas = c.ranuras;
	const int64_t d = sitio_delante(mapa, c, (c.ground_angle + desfase) & 0xFF, false);
	c.ranuras = guardadas;
	return d;
}

int64_t redondea_cuadrante(int64_t a) {
	const int64_t neg = a >= ANGLE_HALF_TURN ? 1 : 0;
	int64_t t = 0;
	if (((a + ANGLE_QUADRANT_ROUND) & 0xFF) < ANGLE_HALF_TURN) {
		t = a + neg + ANGLE_QUADRANT_ROUND_LOW;
	} else {
		t = a - neg + ANGLE_QUADRANT_ROUND;
	}
	return t & ANGLE_QUADRANT_MASK;
}

bool pos_angulo(const Mapa &mapa, Cuerpo &c) {
	// Sobre un objeto: ángulos a 0 y sin sensores de suelo.
	if (c.on_object) {
		c.ranuras[RANURA_PRIMARIA] = 0;
		c.ranuras[RANURA_SECUNDARIA] = 0;
		return false;
	}
	const int64_t angulo = c.ground_angle;
	const int64_t modo = redondea_cuadrante(angulo);
	const bool hundido = pos_angulo_en(mapa, c, modo);
	if (!c.grounded && (angulo & ANGLE_DIAGONAL_MASK) == ANGLE_QUADRANT_ROUND) {
		prueba_otro_cuadrante(mapa, c, angulo, modo);
	}
	return hundido;
}

void prueba_otro_cuadrante(const Mapa &mapa, Cuerpo &c, int64_t angulo, int64_t modo) {
	const int64_t angulo_perdido = c.ground_angle;
	const auto ranuras_perdidas = c.ranuras;
	const bool empujaba = c.pushing;
	int64_t otro = (angulo + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	if (otro == modo) {
		otro = (angulo - ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	}
	c.ground_angle = angulo;
	c.grounded = true;
	if (!pos_angulo_en(mapa, c, otro) && c.grounded) {
		return;
	}
	c.ground_angle = angulo_perdido;
	c.ranuras = ranuras_perdidas;
	c.pushing = empujaba;
	c.grounded = false;
}

bool pos_angulo_en(const Mapa &mapa, Cuerpo &c, int64_t modo) {
	c.ranuras[RANURA_PRIMARIA] = SENSOR_ANGLE_INIT;
	c.ranuras[RANURA_SECUNDARIA] = SENSOR_ANGLE_INIT;
	const int64_t px = c.pixel_x();
	const int64_t py = c.pixel_y();
	int64_t d_p = 0;
	int64_t d_s = 0;
	int64_t velocidad = 0;
	if (modo == ANGLE_QUADRANT_MASK) {
		d_p = sensor_pared_derecha(mapa, c, px + c.height_radius, py - c.width_radius, RANURA_PRIMARIA, true);
		d_s = sensor_pared_derecha(mapa, c, px + c.height_radius, py + c.width_radius, RANURA_SECUNDARIA, true);
		velocidad = c.ysp;
	} else if (modo == ANGLE_HALF_TURN) {
		d_p = sensor_techo(mapa, c, px + c.width_radius, py - c.height_radius, RANURA_PRIMARIA, true);
		d_s = sensor_techo(mapa, c, px - c.width_radius, py - c.height_radius, RANURA_SECUNDARIA, true);
		velocidad = c.xsp;
	} else if (modo == ANGLE_RIGHT_ANGLE) {
		d_p = sensor_pared_izquierda(mapa, c, px - c.height_radius, py - c.width_radius, RANURA_PRIMARIA, true);
		d_s = sensor_pared_izquierda(mapa, c, px - c.height_radius, py + c.width_radius, RANURA_SECUNDARIA, true);
		velocidad = c.ysp;
	} else {
		d_p = sensor_suelo(mapa, c, px + c.width_radius, py + c.height_radius, RANURA_PRIMARIA, true);
		d_s = sensor_suelo(mapa, c, px - c.width_radius, py + c.height_radius, RANURA_SECUNDARIA, true);
		velocidad = c.xsp;
	}
	const int64_t dist = angulo_sonic(c, d_p, d_s);
	if (dist == 0) {
		return false;
	}
	if (dist > 0) {
		// mvabs.b del byte alto de la velocidad + 4, tope 14.
		const int64_t tope = std::min<int64_t>(std::llabs(velocidad >> SUBPIXEL_SHIFT) + GROUND_SNAP_SPEED_MARGIN,
				GROUND_SNAP_MAX_DISTANCE);
		if (dist > tope) {
			c.grounded = false;
			c.pushing = false;
			return false;
		}
	} else if (dist < GROUND_SNAP_MIN_DISTANCE) {
		return true;
	}
	// Se ajusta solo la parte entera (el subpíxel se conserva).
	const int64_t d = dist * SUBPIXELS_PER_PIXEL;
	if (modo == ANGLE_QUADRANT_MASK) {
		c.x_sub += d;
	} else if (modo == ANGLE_HALF_TURN) {
		c.y_sub -= d;
	} else if (modo == ANGLE_RIGHT_ANGLE) {
		c.x_sub -= d;
	} else {
		c.y_sub += d;
	}
	return false;
}

int64_t angulo_sonic(Cuerpo &c, int64_t d_primario, int64_t d_secundario) {
	int64_t ranura = RANURA_SECUNDARIA;
	int64_t dist = d_secundario;
	if (d_secundario > d_primario) {
		ranura = RANURA_PRIMARIA;
		dist = d_primario;
	}
	int64_t elegido = c.ranuras[static_cast<std::size_t>(ranura)];
	const int64_t cardinal = (c.ground_angle + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	if (elegido == FLAGGED_ANGLE) {
		const int64_t cruzado = c.cruzados[static_cast<std::size_t>(ranura)];
		if (separacion_angulo(c, cruzado) < separacion_angulo(c, cardinal)) {
			elegido = cruzado;
		}
	}
	if (elegido == FLAGGED_ANGLE) {
		c.ground_angle = cardinal;
		return dist;
	}
	const int64_t separacion = separacion_angulo(c, elegido);
	// A485: más de 90 grados es la otra cara de una pista fina, no la que pisa.
	if (separacion > ANGLE_RIGHT_ANGLE) {
		return dist;
	}
	c.ground_angle = separacion >= ANGLE_SNAP_THRESHOLD ? cardinal : elegido;
	return dist;
}

int64_t separacion_angulo(const Cuerpo &c, int64_t angulo) {
	int64_t dif = (angulo - c.ground_angle) & 0xFF;
	if (dif >= ANGLE_HALF_TURN) {
		dif = (-dif) & 0xFF;
	}
	return dif;
}

int64_t sitio_arriba(const Mapa &mapa, Cuerpo &c, int64_t a) {
	c.ranuras[RANURA_PRIMARIA] = a;
	c.ranuras[RANURA_SECUNDARIA] = a;
	const int64_t q = (a + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	if (q == ANGLE_RIGHT_ANGLE) {
		return par_izquierda(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius).cerca;
	}
	if (q == ANGLE_HALF_TURN) {
		return par_techo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius).cerca;
	}
	if (q == ANGLE_QUADRANT_MASK) {
		return par_derecha(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius).cerca;
	}
	return par_suelo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius).cerca;
}

Par suelo_bajo_pies(const Mapa &mapa, Cuerpo &c) {
	return par_suelo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
}

int64_t con_signo(int64_t v) {
	return ((v & 0xFF) ^ 0x80) - 0x80;
}

} // namespace cosmic
