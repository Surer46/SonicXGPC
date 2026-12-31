#include "knuckles/knuckles.h"

namespace cosmic {

InicioAire Knuckles::empieza_aire(Turno &t) {
	cortado = Cortado::NADA;
	if (pared.estado != Escalada::Estado::NADA) {
		Escalada::Resultado r = Escalada::Resultado::SIGUE_EN_ELLA;
		if (pared.paso(t, r) == Corte::MATAR) {
			cortado = Cortado::PARED;
		} else if (r == Escalada::Resultado::SUELTA) {
			planeo.cae(t);
		}
		return InicioAire::TOMADO;
	}
	if (planeo.estado == Planeo::Estado::NADA) {
		return InicioAire::SIGUE;
	}
	if (planeo.paso(t, pared) == Corte::MATAR) {
		cortado = Cortado::PLANEO;
	}
	return InicioAire::TOMADO;
}

void Knuckles::sigue_inicio(Turno &t) {
	const Cortado donde = cortado;
	cortado = Cortado::NADA;
	if (donde == Cortado::PLANEO) {
		planeo.sigue(t, pared);
	} else if (donde == Cortado::PARED) {
		Escalada::Resultado r = Escalada::Resultado::SIGUE_EN_ELLA;
		pared.sigue(t, r);
		if (r == Escalada::Resultado::SUELTA) {
			planeo.cae(t);
		}
	}
}

void Knuckles::accion_aire(Turno &t) {
	planeo.intenta(t);
}

// Aterrizaje por otro camino (objetos, daño).
void Knuckles::al_aterrizar(Turno &t) {
	planeo.para(t);
	pared.para(t);
}

// Resortes y ahogo: cancel() es stop() con el jugador que planea.
void Knuckles::cancela(Turno &t) {
	planeo.para(t);
	pared.para(t);
}

void Knuckles::cancela_perdidos(Turno &t) {
	planeo.caduca_recuperacion(t);
	const Cuerpo &c = t.c;
	if (t.d.muerto || t.d.herido || c.drowning || c.grounded || c.on_object || t.d.en_rampa || t.d.colgado ||
			c.in_roll_tunnel) {
		planeo.para(t);
		pared.para(t);
	}
}

void Knuckles::reinicia(Turno &t) {
	planeo.reinicia(t.c);
	pared.reinicia(t.c);
}

Pose Knuckles::pose(const Turno &) const {
	return pared.estado != Escalada::Estado::NADA ? pared.pose() : planeo.pose();
}

int64_t Knuckles::lado_pared() const {
	return pared.estado != Escalada::Estado::NADA ? pared.lado : 0;
}

} // namespace cosmic
