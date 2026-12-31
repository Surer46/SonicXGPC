#include "estado/hielo.h"
#include "constantes.h"
#include "estado/salud.h"
#include "movimiento_aire.h"

namespace cosmic::estado {

void hielo_congela(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoHielo &h, EstadoSalud &s,
		const EstadoSuper &sp, bool presentando, AvisosEstado &v) {
	h.frozen = true;
	if (salud_puede_herir(s, sp, presentando)) {
		hielo_retroceso(mapa, c, a, h, s, v);
	}
}

void hielo_retroceso(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoHielo &h, EstadoSalud &s,
		AvisosEstado &v) {
	if (s.dead || s.hurt) {
		return;
	}
	// Antes que hurt: así el retroceso no suena a daño.
	h.ice_knocked = true;
	salud_pon_herido(s, h, true, v);
	Avisos av;
	posa(mapa, c, a, av);
	traduce_avisos(av, v);
	c.grounded = false;
	c.xsp = c.facing_left ? constantes::ICE_KNOCK_X_VEL : -constantes::ICE_KNOCK_X_VEL;
	c.ysp = constantes::ICE_KNOCK_Y_VEL;
	c.gsp = 0;
}

void hielo_descongela(EstadoHielo &h) {
	if (!h.frozen) {
		return;
	}
	h.frozen = false;
}

} // namespace cosmic::estado
