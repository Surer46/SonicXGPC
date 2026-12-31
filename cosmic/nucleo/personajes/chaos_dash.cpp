#include "personajes/chaos_dash.h"
#include <algorithm>
#include <cstdlib>
#include "pista.h"

namespace cosmic {
using namespace constantes;

bool ChaosDash::impulsando(const Turno &t) const {
	return disparado && !(t.d.muerto || t.d.herido || t.c.drowning);
}

void ChaosDash::paso(Turno &t) {
	Cuerpo &c = t.c;
	if (t.a.tabla) {
		reinicia();
		return;
	}
	const int64_t b = c.grounded ? c.gsp : c.xsp;
	if (std::llabs(b) >= CHAOS_DASH_MIN_SPEED) {
		contador += 1;
	} else {
		reinicia();
	}
	if (contador <= CHAOS_DASH_TICKS) {
		return;
	}
	if (!disparado) {
		disparado = true;
		const int64_t impulso = std::max<int64_t>(std::llabs(b) * CHAOS_DASH_MULT_NUM / CHAOS_DASH_MULT_DEN,
				CHAOS_DASH_SPEED);
		const int64_t con_sentido = b >= 0 ? impulso : -impulso;
		if (c.grounded) {
			c.gsp = con_sentido;
			traccion(c);
			if (c.rolling) {
				c.xsp = std::clamp(c.xsp, -ROLL_X_SPEED_CAP, ROLL_X_SPEED_CAP);
			}
		} else {
			c.xsp = con_sentido;
		}
		t.v.anota(Aviso::SUENA_DASH);
		t.v.anota(Aviso::EFECTO_ESTALLIDO, c.facing_left);
	}
	if (t.d.tick % CHAOS_DASH_STAR_INTERVAL_TICKS == 0) {
		t.v.anota(Aviso::EFECTO_ESTRELLA, c.facing_left);
	}
}

void ChaosDash::reinicia() {
	contador = 0;
	disparado = false;
}

} // namespace cosmic
