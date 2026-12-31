#include "estado/rampas.h"
#include <algorithm>
#include <cstdlib>
#include "constantes.h"
#include "md_trig.h"
#include "movimiento_aire.h"
#include "movimiento_rodar.h"
#include "movimiento_suelo.h"
#include "pista.h"

namespace cosmic::estado {

namespace {

int64_t bsearch_upper(const std::vector<int64_t> &vec, int64_t valor) {
	auto it = std::upper_bound(vec.begin(), vec.end(), valor);
	return static_cast<int64_t>(it - vec.begin());
}

void rampa_fuerza_rodar(Cuerpo &c, const RampaDatos &r) {
	if (r.fuerza_rodar() && !c.rolling) {
		empieza_a_rodar(c);
	}
}

void rampa_deja(Cuerpo &c, EstadoRampa &er, bool a_suelo) {
	er.indice = -1;
	if (!a_suelo) {
		c.grounded = false;
		c.jumping = false;
	}
}

void rampa_sale(Cuerpo &c, EstadoRampa &er, const RampaDatos &r, int64_t en, int64_t sobra, bool a_suelo) {
	const bool horizontal = r.es_sacacorchos_horizontal();
	er.pos = en;
	rampa_coloca(c, er, r);
	if (horizontal) {
		c.x_sub += sobra;
	} else {
		c.x_sub += (sobra * cos_md(c.ground_angle)) >> constantes::SUBPIXEL_SHIFT;
		c.y_sub += (sobra * sin_md(c.ground_angle)) >> constantes::SUBPIXEL_SHIFT;
	}
	rampa_deja(c, er, a_suelo);
}

void rampa_comprueba_suelta(Cuerpo &c, EstadoRampa &er, const RampaDatos &r) {
	if (c.grounded && r.se_suelta_lento() && std::llabs(c.gsp) < constantes::SLOPE_REPEL_MIN_SPEED) {
		rampa_deja(c, er, false);
	} else if (!c.grounded) {
		er.indice = -1;
	}
}

void paso_sacacorchos(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, EstadoRampa &er,
		const RampaDatos &r, Mirada &m, EstadoSalud &s, EstadoSuper &sp, const DatosSalud &ds, AvisosEstado &v) {
	if (c.move_lock == 0) {
		if (e.left) {
			anda_izquierda(c, a);
		}
		if (e.right) {
			anda_derecha(c, a);
		}
	}
	if (c.rolling) {
		para_si_quieto(mapa, c);
		mirada_vuelve(m);
	} else {
		mirada_reset(m);
		Avisos av;
		rueda(c, e, av);
		traduce_avisos(av, v, &m);
	}
	if (!r.acepta(c.gsp)) {
		traccion(c);
		rampa_deja(c, er, false);
		c.x_sub += c.xsp;
		c.y_sub += c.ysp;
		return;
	}
	er.pos += c.gsp;
	const int64_t span = r.longitud_horizontal();
	if (er.pos > span) {
		rampa_sale(c, er, r, span, er.pos - span, r.fin_es_suelo());
		return;
	} else if (er.pos < 0) {
		rampa_sale(c, er, r, 0, er.pos, r.inicio_es_suelo());
		return;
	}
	rampa_coloca(c, er, r);
	if (limite_nivel(c, a)) {
		salud_mata(mapa, c, a, s, sp, ds, v);
	}
	if (c.move_lock != 0) {
		c.move_lock -= 1;
	}
}

// CorkscrewRamp.entry_for: la distancia sobre la trayectoria, o -1.
int64_t rampa_entrada(const Cuerpo &c, const RampaDatos &r) {
	const int64_t puntos = static_cast<int64_t>(r.xs.size());
	const int64_t radius = c.height_radius + 1;
	int64_t along = -1;
	if (r.tipo == TipoRampa::CORKSCREW_COLLISION) {
		if (!r.acepta(c.gsp)) {
			return -1;
		}
		if (((c.ground_angle + constantes::ANGLE_QUADRANT_ROUND) & constantes::ANGLE_QUADRANT_MASK) != 0) {
			return -1;
		}
		along = c.pixel_x() - r.xs.front();
		if (c.gsp >= 0) {
			if (along < 0 || along >= puntos - 1) {
				return -1;
			}
		} else if (along <= 0 || along > puntos - 1) {
			return -1;
		}
		if (std::llabs(c.pixel_y() - (r.ys[static_cast<std::size_t>(along)] - radius)) > constantes::RAMP_ENTRY_TOLERANCE) {
			return -1;
		}
		return std::clamp(c.x_sub - (r.xs.front() << constantes::SUBPIXEL_SHIFT), int64_t{ 0 }, r.longitud_horizontal());
	}
	int64_t wall = 0;
	int64_t side = 0;
	if (r.tipo == TipoRampa::SPEED_RAMP && c.gsp > 0) {
		wall = constantes::RAMP_RIGHT_WALL_ANGLE;
		side = -1;
		along = r.ys.front() - c.pixel_y();
	} else if (r.tipo == TipoRampa::SPEED_RAMP_MIRROR && c.gsp < 0) {
		wall = constantes::RAMP_LEFT_WALL_ANGLE;
		side = 1;
		along = c.pixel_y() - r.ys.front();
	} else {
		return -1;
	}
	if (std::llabs(((c.ground_angle - wall + constantes::ANGLE_HALF_TURN) & 0xFF) - constantes::ANGLE_HALF_TURN)
			> constantes::RAMP_WALL_ANGLE_SPREAD) {
		return -1;
	}
	if (along < 0 || along >= puntos - 1) {
		return -1;
	}
	// Solo por el extremo que toca el terreno.
	const int64_t from_ground = r.tipo == TipoRampa::SPEED_RAMP ? along : puntos - 1 - along;
	if (from_ground > puntos / constantes::RAMP_SIDE_ENTRY_DIVISOR || from_ground == 0) {
		return -1;
	}
	if (std::llabs(c.pixel_x() - (r.xs[static_cast<std::size_t>(along)] + side * radius)) > constantes::RAMP_ENTRY_TOLERANCE) {
		return -1;
	}
	return r.cum[static_cast<std::size_t>(along)];
}

} // namespace

bool rampa_busca(const Cuerpo &c, const std::vector<RampaDatos> &rampas, int32_t &indice, int64_t &pos) {
	for (std::size_t i = 0; i < rampas.size(); i++) {
		const int64_t s = rampa_entrada(c, rampas[i]);
		if (s >= 0) {
			indice = static_cast<int32_t>(i);
			pos = s;
			return true;
		}
	}
	return false;
}

bool RampaDatos::es_sacacorchos_horizontal() const {
	return tipo == TipoRampa::CORKSCREW_COLLISION;
}

int64_t RampaDatos::longitud() const {
	return cum.back();
}

int64_t RampaDatos::longitud_horizontal() const {
	return (xs.back() - xs.front()) << constantes::SUBPIXEL_SHIFT;
}

bool RampaDatos::acepta(int64_t gsp) const {
	if (tipo == TipoRampa::CORKSCREW_COLLISION) {
		return std::llabs(gsp) >= constantes::CORKSCREW_MIN_SPEED;
	}
	if (tipo == TipoRampa::SPEED_RAMP_LONG) {
		return gsp >= constantes::RAMP_LONG_MIN_SPEED;
	}
	return true;
}

bool RampaDatos::permite_salto() const {
	return tipo == TipoRampa::CORKSCREW_COLLISION;
}

bool RampaDatos::fuerza_rodar() const {
	return tipo == TipoRampa::SPEED_RAMP || tipo == TipoRampa::SPEED_RAMP_MIRROR
			|| tipo == TipoRampa::SPEED_RAMP_LONG;
}

bool RampaDatos::se_suelta_lento() const {
	return tipo == TipoRampa::SPEED_RAMP || tipo == TipoRampa::SPEED_RAMP_MIRROR;
}

bool RampaDatos::inicio_es_suelo() const {
	return tipo == TipoRampa::CORKSCREW_COLLISION || tipo == TipoRampa::SPEED_RAMP;
}

bool RampaDatos::fin_es_suelo() const {
	return tipo == TipoRampa::CORKSCREW_COLLISION || tipo == TipoRampa::SPEED_RAMP_MIRROR;
}

int64_t RampaDatos::tramo_en(int64_t s) const {
	const int64_t max_i = static_cast<int64_t>(cum.size()) - 2;
	return std::clamp(bsearch_upper(cum, s) - 1, int64_t{ 0 }, max_i);
}

void RampaDatos::punto_en(int64_t s, int64_t &px, int64_t &py) const {
	const std::size_t i = static_cast<std::size_t>(tramo_en(s));
	const int64_t x0 = xs[i] * (int64_t{ 1 } << constantes::SUBPIXEL_SHIFT);
	const int64_t y0 = ys[i] * (int64_t{ 1 } << constantes::SUBPIXEL_SHIFT);
	const int64_t dx = (xs[i + 1] - xs[i]) * (int64_t{ 1 } << constantes::SUBPIXEL_SHIFT);
	const int64_t dy = (ys[i + 1] - ys[i]) * (int64_t{ 1 } << constantes::SUBPIXEL_SHIFT);
	const int64_t seg = cum[i + 1] - cum[i];
	const int64_t t = std::clamp(s - cum[i], int64_t{ 0 }, seg);
	px = x0 + dx * t / seg;
	py = y0 + dy * t / seg;
}

int64_t RampaDatos::angulo_en(int64_t s) const {
	const std::size_t i = static_cast<std::size_t>(tramo_en(s));
	return (s - cum[i] > cum[i + 1] - s) ? angles[i + 1] : angles[i];
}

void RampaDatos::punto_en_x(int64_t x_rel, int64_t &px, int64_t &py) const {
	const int64_t s = std::clamp(x_rel, int64_t{ 0 }, longitud_horizontal());
	const int64_t x_sub = (xs.front() << constantes::SUBPIXEL_SHIFT) + s;
	const int64_t max_i = static_cast<int64_t>(xs.size()) - 2;
	const std::size_t i = static_cast<std::size_t>(
			std::clamp(bsearch_upper(xs, x_sub >> constantes::SUBPIXEL_SHIFT) - 1, int64_t{ 0 }, max_i));
	const int64_t x0 = xs[i] << constantes::SUBPIXEL_SHIFT;
	const int64_t x1 = xs[i + 1] << constantes::SUBPIXEL_SHIFT;
	const int64_t t = std::clamp(x_sub - x0, int64_t{ 0 }, x1 - x0);
	px = x_sub;
	py = (ys[i] << constantes::SUBPIXEL_SHIFT) + (((ys[i + 1] - ys[i]) << constantes::SUBPIXEL_SHIFT) * t / (x1 - x0));
}

int64_t RampaDatos::angulo_en_x(int64_t x_rel) const {
	const int64_t s = std::clamp(x_rel, int64_t{ 0 }, longitud_horizontal());
	const int64_t x_sub = (xs.front() << constantes::SUBPIXEL_SHIFT) + s;
	const int64_t max_i = static_cast<int64_t>(xs.size()) - 2;
	const std::size_t i = static_cast<std::size_t>(
			std::clamp(bsearch_upper(xs, x_sub >> constantes::SUBPIXEL_SHIFT) - 1, int64_t{ 0 }, max_i));
	const int64_t x0 = xs[i] << constantes::SUBPIXEL_SHIFT;
	const int64_t x1 = xs[i + 1] << constantes::SUBPIXEL_SHIFT;
	return (x_sub - x0 > x1 - x_sub) ? angles[i + 1] : angles[i];
}

void rampa_coloca(Cuerpo &c, const EstadoRampa &er, const RampaDatos &r) {
	int64_t px = 0;
	int64_t py = 0;
	const int64_t radius = c.height_radius + 1;
	if (r.es_sacacorchos_horizontal()) {
		const int64_t s = std::clamp(er.pos, int64_t{ 0 }, r.longitud_horizontal());
		r.punto_en_x(s, px, py);
		c.ground_angle = r.angulo_en_x(s);
		c.x_sub = px;
		c.y_sub = py - (radius << constantes::SUBPIXEL_SHIFT);
		traccion(c);
		return;
	}
	const int64_t s = std::clamp(er.pos, int64_t{ 0 }, r.longitud());
	r.punto_en(s, px, py);
	c.ground_angle = r.angulo_en(s);
	c.x_sub = px + sin_md(c.ground_angle) * radius;
	c.y_sub = py - cos_md(c.ground_angle) * radius;
	traccion(c);
}

bool rampa_intenta(Cuerpo &c, const Ajustes &a, EstadoRampa &er, const std::vector<RampaDatos> &rampas,
		int32_t entrada_indice, int64_t entrada_pos, AvisosEstado &v) {
	(void)a;
	(void)v;
	if (!a.mira_rampas || c.on_object || entrada_indice < 0
			|| static_cast<std::size_t>(entrada_indice) >= rampas.size()) {
		return false;
	}
	const RampaDatos &r = rampas[static_cast<std::size_t>(entrada_indice)];
	er.indice = entrada_indice;
	er.pos = entrada_pos;
	c.pushing = false;
	rampa_fuerza_rodar(c, r);
	rampa_coloca(c, er, r);
	if (r.es_sacacorchos_horizontal()) {
		if (c.move_lock != 0) {
			c.move_lock -= 1;
		}
	} else {
		repele_pendiente(c);
		rampa_comprueba_suelta(c, er, r);
	}
	return true;
}

void rampa_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, EstadoRampa &er,
		const std::vector<RampaDatos> &rampas, Mirada &m, EstadoSalud &s, EstadoSuper &sp,
		const DatosSalud &ds, AvisosEstado &v) {
	if (er.indice < 0 || static_cast<std::size_t>(er.indice) >= rampas.size()) {
		return;
	}
	const RampaDatos &r0 = rampas[static_cast<std::size_t>(er.indice)];
	if (e.jump_pressed && r0.permite_salto()) {
		Avisos av;
		const bool salto = salta(mapa, c, a, av);
		traduce_avisos(av, v, &m);
		if (salto) {
			er.indice = -1;
			return;
		}
	}
	if (r0.es_sacacorchos_horizontal()) {
		paso_sacacorchos(mapa, c, e, a, er, r0, m, s, sp, ds, v);
		return;
	}
	if (c.rolling) {
		repele_rodando(c);
		friccion_de_rodar(c, e, a);
		para_si_quieto(mapa, c);
		mirada_vuelve(m);
	} else {
		resiste_pendiente(c);
		if (c.move_lock == 0) {
			if (e.left) {
				anda_izquierda(c, a);
			}
			if (e.right) {
				anda_derecha(c, a);
			}
		}
		if (!e.left && !e.right) {
			friccion(c, a);
		}
		mirada_reset(m);
		Avisos av;
		rueda(c, e, av);
		traduce_avisos(av, v, &m);
	}
	if (!r0.acepta(c.gsp)) {
		traccion(c);
		rampa_deja(c, er, false);
		c.x_sub += c.xsp;
		c.y_sub += c.ysp;
		return;
	}
	er.pos += c.gsp;
	if (er.pos > r0.longitud()) {
		if (r0.indice_next >= 0 && static_cast<std::size_t>(r0.indice_next) < rampas.size()
				&& rampas[static_cast<std::size_t>(r0.indice_next)].acepta(c.gsp)) {
			er.pos -= r0.longitud();
			er.indice = r0.indice_next;
			rampa_fuerza_rodar(c, rampas[static_cast<std::size_t>(er.indice)]);
		} else {
			rampa_sale(c, er, r0, r0.longitud(), er.pos - r0.longitud(), r0.fin_es_suelo());
			return;
		}
	} else if (er.pos < 0) {
		if (r0.indice_prev >= 0 && static_cast<std::size_t>(r0.indice_prev) < rampas.size()
				&& rampas[static_cast<std::size_t>(r0.indice_prev)].acepta(c.gsp)) {
			er.indice = r0.indice_prev;
			const RampaDatos &rp = rampas[static_cast<std::size_t>(er.indice)];
			er.pos += rp.longitud();
			rampa_fuerza_rodar(c, rp);
		} else {
			rampa_sale(c, er, r0, 0, er.pos, r0.inicio_es_suelo());
			return;
		}
	}
	const RampaDatos &ra = rampas[static_cast<std::size_t>(er.indice)];
	rampa_coloca(c, er, ra);
	if (limite_nivel(c, a)) {
		salud_mata(mapa, c, a, s, sp, ds, v);
	}
	repele_pendiente(c);
	rampa_comprueba_suelta(c, er, ra);
}

} // namespace cosmic::estado
