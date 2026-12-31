#include "pista.h"
#include <algorithm>
#include <cstdlib>
#include "jugador_terreno.h"
#include "md_trig.h"

namespace cosmic {
using namespace constantes;

static int64_t signo(int64_t v) {
	return (v > 0) - (v < 0);
}

void traccion(Cuerpo &c) {
	c.xsp = (c.gsp * cos_md(c.ground_angle)) >> SUBPIXEL_SHIFT;
	c.ysp = (c.gsp * sin_md(c.ground_angle)) >> SUBPIXEL_SHIFT;
}

Guardado guarda(const Cuerpo &c) {
	return Guardado{ c.x_sub, c.y_sub, c.ground_angle, c.xsp, c.ysp, c.grounded, c.pushing, c.ranuras, c.gsp };
}

void restaura(Cuerpo &c, const Guardado &s) {
	c.x_sub = s.x_sub;
	c.y_sub = s.y_sub;
	c.ground_angle = s.ground_angle;
	c.xsp = s.xsp;
	c.ysp = s.ysp;
	c.grounded = s.grounded;
	c.pushing = s.pushing;
	c.ranuras = s.ranuras;
	c.gsp = s.gsp;
}

bool sigue_en_pista(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t gsp0) {
	const Guardado perdido = guarda(c);
	c.x_sub = x0;
	c.y_sub = y0;
	c.ground_angle = angulo0;
	c.gsp = gsp0;
	c.grounded = true;
	const int64_t pasos = pasos_del_tick(c);
	if (pasos > 1) {
		const Guardado inicio = guarda(c);
		bool en_pista = camina(mapa, c, pasos, pasos) && (hacia_dentro(c, angulo0) || acaba_empinada(angulo0, c.ground_angle));
		if (!en_pista) {
			restaura(c, inicio);
			en_pista = camina_fino_dentro(mapa, c, angulo0, 0);
		}
		if (en_pista) {
			pon_velocidad(c);
			return true;
		}
	}
	restaura(c, perdido);
	return false;
}

bool curva_delante(const Mapa &mapa, Cuerpo &c) {
	const int64_t pasos = pasos_del_tick(c);
	if (pasos < 2 || c.on_object) {
		return false;
	}
	const int64_t angulo0 = c.ground_angle;
	Guardado s = guarda(c);
	bool dentro = camina(mapa, c, pasos, pasos + 1) && hacia_dentro(c, angulo0);
	restaura(c, s);
	if (!dentro) {
		s = guarda(c);
		dentro = camina_fino_dentro(mapa, c, angulo0, 1);
		restaura(c, s);
	}
	return dentro;
}

bool curva_hasta_suelo(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t gsp0, int64_t suelo_y) {
	if (c.on_object) {
		return false;
	}
	const Guardado s = guarda(c);
	c.x_sub = x0;
	c.y_sub = y0;
	c.ground_angle = angulo0;
	c.gsp = gsp0;
	c.grounded = true;
	const int64_t pasos = std::max<int64_t>(cuenta_pasos(c, TRACK_FINE_STEP_SUB), 1);
	const int64_t max_pasos = pasos + std::max<int64_t>(suelo_y - (y0 >> SUBPIXEL_SHIFT), 0) + 1;
	const bool curva = camina_hasta_curva(mapa, c, pasos, max_pasos, angulo0, suelo_y);
	restaura(c, s);
	return curva;
}

bool camina_hasta_curva(const Mapa &mapa, Cuerpo &c, int64_t pasos, int64_t max_pasos, int64_t angulo0, int64_t suelo_y) {
	const int64_t sentido = signo(c.gsp);
	for (int64_t i = 0; i < max_pasos; i++) {
		pon_velocidad(c);
		c.x_sub += c.xsp / pasos;
		c.y_sub += c.ysp / pasos;
		const int64_t antes = c.ground_angle;
		if (pos_angulo(mapa, c) || !c.grounded || separacion_angulo(c, antes) > TRACK_MAX_TURN) {
			return false;
		}
		const int64_t giro = con_signo(c.ground_angle - angulo0) * sentido;
		if (giro < 0 && redondea_cuadrante(c.ground_angle) == 0) {
			return true;
		}
		if (c.pixel_y() >= suelo_y) {
			return false;
		}
	}
	return false;
}

int64_t pasos_del_tick(const Cuerpo &c) {
	const bool techo = std::llabs(con_signo(c.ground_angle)) > TRACK_WALL_SLOPE;
	return cuenta_pasos(c, techo ? TRACK_FINE_STEP_SUB : TRACK_STEP_SUB);
}

int64_t cuenta_pasos(const Cuerpo &c, int64_t paso) {
	return (std::llabs(c.gsp) + paso - 1) / paso;
}

bool camina_fino_dentro(const Mapa &mapa, Cuerpo &c, int64_t angulo0, int64_t extra) {
	const int64_t pasos = cuenta_pasos(c, TRACK_FINE_STEP_SUB);
	return camina(mapa, c, pasos, pasos + extra) && hacia_dentro(c, angulo0) && acaba_empinada(angulo0, c.ground_angle);
}

bool camina(const Mapa &mapa, Cuerpo &c, int64_t pasos, int64_t cuantos) {
	for (int64_t i = 0; i < cuantos; i++) {
		pon_velocidad(c);
		c.x_sub += c.xsp / pasos;
		c.y_sub += c.ysp / pasos;
		const int64_t antes = c.ground_angle;
		if (pos_angulo(mapa, c) || !c.grounded || separacion_angulo(c, antes) > TRACK_MAX_TURN) {
			return false;
		}
	}
	return true;
}

void pon_velocidad(Cuerpo &c) {
	traccion(c);
	if (c.rolling) {
		c.xsp = c.xsp < -ROLL_X_SPEED_CAP ? -ROLL_X_SPEED_CAP : (c.xsp > ROLL_X_SPEED_CAP ? ROLL_X_SPEED_CAP : c.xsp);
	}
}

bool hacia_dentro(const Cuerpo &c, int64_t angulo0) {
	const int64_t giro = con_signo(c.ground_angle - angulo0);
	return giro * signo(c.gsp) < 0;
}

bool acaba_empinada(int64_t angulo0, int64_t angulo1) {
	const int64_t pendiente = std::llabs(con_signo(angulo1));
	const int64_t inicio = std::min<int64_t>(std::llabs(con_signo(angulo0)), TRACK_WALL_SLOPE);
	return pendiente > TRACK_STEEP_SLOPE && pendiente >= inicio;
}

} // namespace cosmic
