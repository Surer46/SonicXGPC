#include "personajes/sonic.h"

namespace cosmic {

Corte Sonic::accion_suelo(Turno &t, Tramo &tr) {
	if (!(peelout.activo || peelout.intenta(t))) {
		return Corte::SIGUE;
	}
	return peelout.paso(t, tr);
}

InicioAire Sonic::empieza_aire(Turno &t) {
	if (pared.pegado) {
		if (pared.paso(*this, t)) {
			return InicioAire::TOMADO;
		}
		return t.c.jumping ? InicioAire::SALTADO : InicioAire::SIGUE;
	}
	return pared.intenta(t) ? InicioAire::TOMADO : InicioAire::SIGUE;
}

void Sonic::accion_aire(Turno &t) {
	escudos.intenta(t);
}

void Sonic::al_aterrizar(Turno &) {
	escudos.aterriza_con_escudo();
}

void Sonic::rebote_antes(Turno &t) {
	escudos.rebota(t);
	escudos.rebote_de_fuera(t.c);
}

void Sonic::rebote_despues(Turno &t) {
	escudos.rebota(t);
}

void Sonic::velocidad_despues(Turno &t) {
	chaos.paso(t);
}

void Sonic::cancela_perdidos(Turno &t) {
	const bool fuera = t.d.muerto || t.d.herido || t.c.drowning;
	if (peelout.activo && (fuera || !t.c.grounded || t.c.rolling)) {
		peelout.cancela();
	}
	if (pared.pegado && (fuera || t.c.grounded)) {
		pared.suelta(t);
	}
	if (t.d.muerto || t.d.herido) {
		chaos.reinicia();
	}
}

void Sonic::corta_carga() {
	peelout.cancela();
}

void Sonic::cancela(Turno &) {
	escudos.cancela();
}

void Sonic::reinicia(Turno &) {
	peelout.cancela();
	chaos.reinicia();
	pared.reinicia();
	escudos.reinicia();
}

int64_t Sonic::movimiento_escudo() const {
	return static_cast<int64_t>(escudos.movimiento);
}

bool Sonic::impulsando(const Turno &t) const {
	return chaos.impulsando(t);
}

Pose Sonic::pose(const Turno &) const {
	if (pared.pegado) {
		return Pose::PARED;
	}
	return peelout.activo ? Pose::PEELOUT : Pose::NADA;
}

int64_t Sonic::ticks_pose() const {
	return peelout.contador;
}

int64_t Sonic::lado_pared() const {
	return pared.lado;
}

int64_t Sonic::hueco_pared() const {
	return pared.hueco;
}

} // namespace cosmic
