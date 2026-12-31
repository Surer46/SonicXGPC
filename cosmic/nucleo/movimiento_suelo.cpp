#include "movimiento_suelo.h"
#include <algorithm>
#include <cstdlib>
#include "jugador_terreno.h"
#include "md_trig.h"
#include "movimiento_aire.h"
#include "movimiento_rodar.h"
#include "pista.h"
#include "sensores.h"
#include "subpasos.h"
#include "velocidades.h"

namespace cosmic {
using namespace constantes;

Corte suelo_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v) {
	const Corte carga = comprueba_spindash(mapa, c, e, a, t, v);
	if (carga != Corte::SIGUE) {
		return carga;
	}
	if (e.jump_pressed && salta(mapa, c, a, v)) {
		return Corte::FIN;
	}
	resiste_pendiente(c);
	anda(mapa, c, e, a, v);
	rueda(c, e, v);
	t.tope_rodar = false;
	if (limite_nivel(c, a)) {
		t.fase = Tramo::Fase::MOVER;
		return Corte::MATAR;
	}
	return mueve_en_suelo(mapa, c, a, t);
}

static void asienta(const Mapa &mapa, Cuerpo &c, const Tramo &t) {
	sigue_suelo(mapa, c, t.x0, t.y0, t.angulo0, t.dx, t.dy, t.tope_rodar);
	suelo_bajo_pared(mapa, c, t.x0, t.y0, t.angulo0);
	guarda_cuerpo(mapa, c, t.x0, t.y0, t.angulo0, t.hundido0);
	repele_pendiente(c);
}

Corte suelo_sigue(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Tramo &t) {
	switch (t.fase) {
		case Tramo::Fase::MOVER:
			return mueve_en_suelo(mapa, c, a, t);
		case Tramo::Fase::ASENTAR:
			asienta(mapa, c, t);
			break;
		case Tramo::Fase::SPINDASH:
			pos_angulo(mapa, c);
			break;
		default:
			break;
	}
	return Corte::FIN;
}

Corte mueve_en_suelo(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Tramo &t) {
	t.x0 = c.x_sub;
	t.y0 = c.y_sub;
	t.angulo0 = c.ground_angle;
	t.hundido0 = hundido_cabeza(mapa, c);
	t.dx = c.xsp;
	t.dy = c.ysp;
	c.x_sub += t.dx;
	c.y_sub += t.dy;
	// try_ramp sale sin consultar nada si va sobre un objeto.
	if (a.mira_rampas && !c.on_object) {
		t.fase = Tramo::Fase::ASENTAR;
		return Corte::RAMPA;
	}
	asienta(mapa, c, t);
	return Corte::FIN;
}

void sigue_suelo(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t dx, int64_t dy,
		bool tope_rodar) {
	const int64_t gsp0 = c.gsp;
	if (pos_angulo(mapa, c)) {
		reintenta_en_subpasos(mapa, c, x0, y0, angulo0, dx, dy, tope_rodar);
	}
	if (!c.grounded || (c.gsp == 0 && gsp0 != 0)) {
		sigue_en_pista(mapa, c, x0, y0, angulo0, gsp0);
	}
}

void reintenta_en_subpasos(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t dx, int64_t dy,
		bool tope_rodar) {
	const int64_t pasos = numero_subpasos(dx, dy);
	c.x_sub = x0;
	c.y_sub = y0;
	c.ground_angle = angulo0;
	int64_t ahora_dx = dx;
	int64_t ahora_dy = dy;
	for (int64_t i = 0; i < pasos; i++) {
		const int64_t buena_x = c.x_sub;
		const int64_t buena_y = c.y_sub;
		const int64_t buen_angulo = c.ground_angle;
		c.x_sub += tramo_subpaso(ahora_dx, i, pasos);
		c.y_sub += tramo_subpaso(ahora_dy, i, pasos);
		const int64_t angulo_previo = c.ground_angle;
		if (pos_angulo(mapa, c)) {
			if (centro_en_solido(mapa, c)) {
				c.x_sub = buena_x;
				c.y_sub = buena_y;
				c.ground_angle = buen_angulo;
				c.gsp = 0;
				c.xsp = 0;
				c.ysp = 0;
				return;
			}
			continue;
		}
		if (!c.grounded) {
			return;
		}
		if (c.ground_angle != angulo_previo) {
			traccion(c);
			if (tope_rodar) {
				c.xsp = std::clamp(c.xsp, -ROLL_X_SPEED_CAP, ROLL_X_SPEED_CAP);
			}
			ahora_dx = c.xsp;
			ahora_dy = c.ysp;
		}
	}
}

void suelo_bajo_pared(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0) {
	if (!c.grounded) {
		return;
	}
	const int64_t modo = redondea_cuadrante(c.ground_angle);
	if (modo != ANGLE_RIGHT_ANGLE && modo != ANGLE_QUADRANT_MASK) {
		return;
	}
	// El sentido lo da gsp: ysp ya puede venir recortada por el propio suelo.
	if (modo == ANGLE_QUADRANT_MASK ? c.gsp >= 0 : c.gsp <= 0) {
		return;
	}
	const int64_t guardada = c.ranuras[RANURA_PRIMARIA];
	const int64_t d = sensor_suelo(mapa, c, c.pixel_x(), c.pixel_y() + c.width_radius, RANURA_PRIMARIA, false);
	c.ranuras[RANURA_PRIMARIA] = guardada;
	if (d >= c.height_radius - c.width_radius) {
		return;
	}
	const int64_t inicio_x = angulo0 >= 0 ? x0 : c.x_sub;
	const int64_t inicio_y = angulo0 >= 0 ? y0 : c.y_sub;
	const int64_t inicio_angulo = angulo0 >= 0 ? angulo0 : c.ground_angle;
	const int64_t suelo_y = c.pixel_y() + c.width_radius + d;
	const bool curva = curva_hasta_suelo(mapa, c, inicio_x, inicio_y, inicio_angulo, c.gsp, suelo_y);
	c.y_sub += (d + c.width_radius - c.height_radius) * SUBPIXELS_PER_PIXEL;
	c.ground_angle = 0;
	if (curva) {
		traccion(c);
		return;
	}
	c.gsp = 0;
	c.xsp = 0;
	c.ysp = 0;
	if (c.rolling) {
		para_si_quieto(mapa, c);
	}
}

void guarda_cuerpo(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t hundido0) {
	if (!recorta_cuerpo(mapa, c, hundido0)) {
		return;
	}
	if (sigue_en_pista(mapa, c, x0, y0, angulo0, c.gsp) && !recorta_cuerpo(mapa, c, hundido0)) {
		return;
	}
	c.x_sub = x0;
	c.y_sub = y0;
	c.ground_angle = angulo0;
	c.grounded = true;
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
	c.pushing = true;
}

bool recorta_cuerpo(const Mapa &mapa, Cuerpo &c, int64_t hundido0) {
	if (!c.grounded || c.on_object || redondea_cuadrante(c.ground_angle) != 0) {
		return false;
	}
	const int64_t hundido = hundido_cabeza(mapa, c);
	return hundido >= c.height_radius - BODY_CLIP_MARGIN && hundido > hundido0;
}

int64_t hundido_cabeza(const Mapa &mapa, Cuerpo &c) {
	const auto guardadas = c.ranuras;
	const Par p = par_techo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
	c.ranuras = guardadas;
	return -p.cerca;
}

void anda(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Avisos &v) {
	actualiza_frenazo(c, e, v);
	if (c.move_lock != 0) {
		v.anota(Aviso::MIRADA_RESET);
	} else {
		if (e.left) {
			anda_izquierda(c, a);
		}
		if (e.right) {
			anda_derecha(c, a);
		}
		if (e.left || e.right) {
			c.ducking = false;
		}
		if (((c.ground_angle + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK) == 0 && c.gsp == 0) {
			equilibrio(mapa, c);
			// equilibrio() deja a 0 lo de un objeto: lo calcula quien llama.
			if (c.on_object && c.grounded && !c.rolling && !c.spindash && !c.drowning) {
				c.balance = a.balance_objeto;
			}
			if (c.balance != 0) {
				c.ducking = false;
				v.anota(Aviso::MIRADA_RESET);
			} else {
				c.ducking = e.down && !e.up;
				v.anota(Aviso::MIRADA_MIRA);
			}
		} else {
			v.anota(Aviso::MIRADA_RESET);
		}
	}
	if (!e.left && !e.right && !a.tabla) {
		friccion(c, a);
	}
	traccion(c);
	paredes_en_suelo(mapa, c);
}

void actualiza_frenazo(Cuerpo &c, const Entrada &e, Avisos &v) {
	const bool contra = (c.gsp > 0 && e.left && !e.right) || (c.gsp < 0 && e.right && !e.left);
	const bool ahora = c.move_lock == 0 && contra && (c.skidding || std::llabs(c.gsp) >= SKID_MIN_SPEED);
	if (ahora && !c.skidding) {
		v.anota(Aviso::SUENA_SKID);
	}
	c.skidding = ahora;
}

void repele_pendiente(Cuerpo &c) {
	if (c.move_lock != 0) {
		c.move_lock -= 1;
		return;
	}
	if (((c.ground_angle + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK) == 0) {
		return;
	}
	if (std::llabs(c.gsp) >= SLOPE_REPEL_MIN_SPEED) {
		return;
	}
	c.gsp = 0;
	c.grounded = false;
	c.move_lock = MOVE_LOCK_FRAMES;
}

void resiste_pendiente(Cuerpo &c) {
	if (((c.ground_angle + SLOPE_RESIST_OFFSET) & 0xFF) >= SLOPE_RESIST_LIMIT) {
		return;
	}
	if (c.gsp == 0) {
		return;
	}
	c.gsp += (sin_md(c.ground_angle) * SLOPE_FACTOR_NORMAL) >> SUBPIXEL_SHIFT;
}

void anda_izquierda(Cuerpo &c, const Ajustes &a) {
	if (c.gsp > 0) {
		c.gsp -= frenado(a);
		if (c.gsp < 0) {
			c.gsp = -DECEL_QUIRK_SPEED;
		}
		return;
	}
	if (!c.facing_left) {
		c.facing_left = true;
		c.pushing = false;
	}
	int64_t g = c.gsp - aceleracion(a);
	if (g <= -velocidad_tope(a)) {
		g += aceleracion(a);
		if (g > -velocidad_tope(a)) {
			g = -velocidad_tope(a);
		}
	}
	c.gsp = g;
}

void anda_derecha(Cuerpo &c, const Ajustes &a) {
	if (c.gsp < 0) {
		c.gsp += frenado(a);
		if (c.gsp >= 0) {
			c.gsp = DECEL_QUIRK_SPEED;
		}
		return;
	}
	if (c.facing_left) {
		c.facing_left = false;
		c.pushing = false;
	}
	int64_t g = c.gsp + aceleracion(a);
	if (g >= velocidad_tope(a)) {
		g -= aceleracion(a);
		if (g < velocidad_tope(a)) {
			g = velocidad_tope(a);
		}
	}
	c.gsp = g;
}

void friccion(Cuerpo &c, const Ajustes &a) {
	if (c.gsp > 0) {
		c.gsp = std::max<int64_t>(c.gsp - friccion_suelo(a), 0);
	} else if (c.gsp < 0) {
		c.gsp = std::min<int64_t>(c.gsp + friccion_suelo(a), 0);
	}
}

} // namespace cosmic
