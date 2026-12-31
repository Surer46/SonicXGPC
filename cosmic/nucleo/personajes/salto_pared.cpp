#include "personajes/salto_pared.h"
#include "sensores.h"

namespace cosmic {
using namespace constantes;

void SaltoPared::reinicia() {
	pegado = false;
	contador = 0;
	lado = 0;
	hueco = 0;
}

bool SaltoPared::intenta(Turno &t) {
	Cuerpo &c = t.c;
	if (!c.jumping || !t.e.jump_pressed) {
		return false;
	}
	const int64_t di = distancia_pared(t.mapa, c, -1);
	const int64_t dd = distancia_pared(t.mapa, c, 1);
	const bool izquierda = di <= WALLJUMP_SENSOR_MARGIN && !t.d.borde_izquierdo;
	const bool derecha = dd <= WALLJUMP_SENSOR_MARGIN && !t.d.borde_derecho;
	if (!izquierda && !derecha) {
		return false;
	}
	lado = derecha ? 1 : -1;
	hueco = derecha ? dd : di;
	c.facing_left = !derecha;
	pegado = true;
	contador = WALLJUMP_STICK_TICKS;
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
	t.v.anota(Aviso::SUENA_PARED);
	return true;
}

// _wall_leap
static void salta_de_pared(SaltoPared &pared, Turno &t, int64_t sentido) {
	Cuerpo &c = t.c;
	pared.suelta(t);
	c.xsp = sentido * WALLJUMP_LEAP_XSP;
	c.ysp = WALLJUMP_LEAP_YSP;
	c.jumping = true;
	c.rolljumping = false;
	if (!c.rolling) {
		c.rolling = true;
		radios_rodando(c);
		c.y_sub += bajada_al_rodar(c);
	}
	t.v.anota(Aviso::SUENA_JUMP);
}

bool SaltoPared::paso(Personaje &quien, Turno &t) {
	Cuerpo &c = t.c;
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
	const int64_t di = distancia_pared(t.mapa, c, -1);
	const int64_t dd = distancia_pared(t.mapa, c, 1);
	const bool izquierda = di <= WALLJUMP_SENSOR_MARGIN;
	const bool derecha = dd <= WALLJUMP_SENSOR_MARGIN;
	if (izquierda) {
		lado = -1;
		hueco = di;
		c.facing_left = true;
	}
	if (derecha) {
		lado = 1;
		hueco = dd;
		c.facing_left = false;
	}
	const int64_t quedan = contador;
	if (quedan >= 1 && quedan <= WALLJUMP_LEAP_MAX_COUNTER && t.e.jump_pressed && (izquierda || derecha)) {
		salta_de_pared(*this, t, derecha ? -1 : 1);
		return false;
	}
	if (quedan > 0) {
		contador -= 1;
		c.y_sub += WALLJUMP_SLIDE_SPEED;
		const Par suelo = par_suelo(t.mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
		if (suelo.cerca < 0) {
			suelta(t);
			Avisos propios;
			aterriza(t.mapa, c, t.e, t.a, suelo.cerca, suelo.angulo, propios);
			reparte(quien, t, propios);
			return true;
		}
	}
	if (contador == 0 || (!izquierda && !derecha)) {
		suelta(t);
		return false;
	}
	t.v.anota(Aviso::MIRADA_VUELVE);
	return true;
}

void SaltoPared::suelta(Turno &t) {
	t.c.jumping = false;
	reinicia();
}

} // namespace cosmic
