#include "personajes/tails.h"
#include "md_trig.h"

namespace cosmic {
using namespace constantes;

InicioAire Tails::empieza_aire(Turno &t) {
	if (!vuelo.activo) {
		return InicioAire::SIGUE;
	}
	vuelo.paso(t);
	return InicioAire::IMPULSADO;
}

void Tails::accion_aire(Turno &t) {
	vuelo.intenta(t);
}

void Tails::cambio_aire(Turno &t) {
	if (vuelo.activo) {
		vuelo.cae_en_bola(t);
	}
}

void Tails::al_aterrizar(Turno &t) {
	vuelo.para(t);
	vuelo.lanzado = false;
}

void Tails::cancela(Turno &t) {
	vuelo.para(t);
	vuelo.lanzado = true;
}

void Tails::cancela_perdidos(Turno &t) {
	if (t.d.muerto || t.d.herido || t.c.drowning || t.c.grounded || t.c.on_object || t.d.en_rampa || t.d.colgado
			|| t.c.in_roll_tunnel) {
		vuelo.para(t);
	}
}

void Tails::reinicia(Turno &t) {
	vuelo.para(t);
	vuelo.lanzado = false;
}

bool Tails::golpea_desde_abajo(const Turno &t, int64_t x, int64_t y) const {
	if (!vuelo.activo || t.a.bajo_agua) {
		return false;
	}
	const int64_t angulo = calc_angle(t.c.pixel_x() - x, t.c.pixel_y() - y);
	return ((angulo - TAILS_HIT_SECTOR_START) & 0xFF) < TAILS_HIT_SECTOR_WIDTH;
}

Pose Tails::pose(const Turno &t) const {
	return vuelo.pose(t);
}

bool Tails::sube(const Turno &t) const {
	return vuelo.sube(t.c);
}

UsoCambio Tails::uso_cambio() const {
	return vuelo.activo ? UsoCambio::CANCELA_VUELO : UsoCambio::NINGUNO;
}

} // namespace cosmic
