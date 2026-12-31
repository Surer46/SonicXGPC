#include "personajes/peelout.h"

namespace cosmic {
using namespace constantes;

// _looking_up
static bool mirando_arriba(const Cuerpo &c, const Entrada &e) {
	if (e.left || e.right) {
		return false;
	}
	if (!c.grounded || c.rolling || c.spindash || c.ducking || c.move_lock != 0 || c.gsp != 0 || c.balance != 0) {
		return false;
	}
	if (((c.ground_angle + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK) != 0) {
		return false;
	}
	return e.up && !e.down;
}

bool Peelout::intenta(Turno &t) {
	if (!t.e.jump_pressed || !mirando_arriba(t.c, t.e)) {
		return false;
	}
	activo = true;
	contador = 0;
	t.v.reinicia(Aviso::PARA_PEELOUT, Aviso::SUENA_PEELOUT);
	return true;
}

Corte Peelout::paso(Turno &t, Tramo &tr) {
	Cuerpo &c = t.c;
	contador += 1;
	c.gsp = 0;
	c.xsp = 0;
	if (contador == PEELOUT_CHARGE_TICKS + 1) {
		t.v.anota(Aviso::SUENA_DASH);
		t.v.anota(Aviso::EFECTO_ESTALLIDO, c.facing_left);
	}
	if (!t.e.up) {
		const bool sale = contador > PEELOUT_CHARGE_TICKS;
		cancela();
		if (sale) {
			c.gsp = c.facing_left ? -PEELOUT_SPEED : PEELOUT_SPEED;
		}
	} else if (contador > PEELOUT_DUST_MIN_TICKS) {
		t.v.anota(Aviso::EFECTO_POLVO, c.facing_left);
	}
	t.v.anota(Aviso::MIRADA_VUELVE);
	if (limite_nivel(c, t.a)) {
		tr.fase = Tramo::Fase::SPINDASH; // como el spindash: falta AnglePos
		return Corte::MATAR;
	}
	pos_angulo(t.mapa, c);
	return Corte::FIN;
}

void Peelout::cancela() {
	activo = false;
	contador = 0;
}

} // namespace cosmic
