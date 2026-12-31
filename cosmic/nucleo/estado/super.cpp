#include "estado/super.h"
#include <algorithm>
#include "constantes.h"

namespace cosmic::estado {

void super_usa_boton(EstadoSuper &sp, const Cuerpo &c, const DatosSuper &d, bool super_pressed, AvisosEstado &v) {
	super_intenta_iniciar(sp, c, d, super_pressed, v);
	super_intenta_cancelar(sp, c, super_pressed, v);
}

void super_intenta_cancelar(EstadoSuper &sp, const Cuerpo &c, bool super_pressed, AvisosEstado &v) {
	if (super_pressed && sp.transform_ticks == 0 && c.jumping && !c.grounded) {
		super_revierte(sp, v);
	}
}

void super_intenta_iniciar(EstadoSuper &sp, const Cuerpo &c, const DatosSuper &d, bool super_pressed, AvisosEstado &v) {
	if (sp.active || !super_pressed || !d.super_allowed) {
		return;
	}
	if (d.rings < constantes::SUPER_MIN_RINGS || !c.jumping || c.grounded || c.ysp < -constantes::SUPER_MAX_RISE_SPEED) {
		return;
	}
	if (d.hurt || d.dead || d.drowning || d.frozen || d.control_locked) {
		return;
	}
	sp.active = true;
	sp.transform_ticks = d.transform_ticks_personaje;
	sp.ring_ticks = constantes::SUPER_RING_TICKS;
	if (d.shield_move != 0) {
		v.anota(AvisoEstado::CANCELA_HABILIDAD_ESCUDO);
	}
	v.anota(AvisoEstado::SUPER_INICIO);
}

bool super_sostiene(EstadoSuper &sp, AvisosEstado &v) {
	if (sp.transform_ticks == 0) {
		return false;
	}
	sp.transform_ticks -= 1;
	if (sp.transform_ticks == 0) {
		v.anota(AvisoEstado::SUPER_FIN);
	}
	return true;
}

void super_gasta(EstadoSuper &sp, int64_t &rings, AvisosEstado &v) {
	if (!sp.active) {
		return;
	}
	sp.ring_ticks -= 1;
	if (sp.ring_ticks == 0) {
		sp.ring_ticks = constantes::SUPER_RING_TICKS;
		rings = std::max(rings - 1, int64_t{ 0 });
	}
	if (rings == 0) {
		super_revierte(sp, v);
	}
}

void super_revierte(EstadoSuper &sp, AvisosEstado &v) {
	if (!sp.active) {
		return;
	}
	sp.active = false;
	sp.transform_ticks = 0;
	sp.ring_ticks = 0;
	v.anota(AvisoEstado::SUPER_REVIERTE);
}

} // namespace cosmic::estado
