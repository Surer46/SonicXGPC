#include "personajes/tick.h"
#include "movimiento_rodar.h"
#include "movimiento_suelo.h"

namespace cosmic {

Corte tick_suelo(Personaje &quien, Turno &t, Tramo &tr) {
	const Corte suyo = quien.accion_suelo(t, tr);
	if (suyo != Corte::SIGUE) {
		return suyo;
	}
	Avisos propios;
	const Corte r = suelo_paso(t.mapa, t.c, t.e, sin_atajo(t.a), tr, propios);
	reparte(quien, t, propios);
	return r;
}

Corte tick_rodar(Personaje &quien, Turno &t, Tramo &tr) {
	Avisos propios;
	const Corte r = rodar_paso(t.mapa, t.c, t.e, sin_atajo(t.a), tr, propios);
	reparte(quien, t, propios);
	return r;
}

// Ejecuta la habilidad en el aire cada vez que el tick corta para pedirla.
static Corte atiende_accion(Personaje &quien, Turno &t, Tramo &tr, Corte r) {
	while (r == Corte::ACCION) {
		quien.accion_aire(t);
		Avisos propios;
		r = aire_sigue(t.mapa, t.c, t.e, sin_atajo(t.a), tr, propios);
		reparte(quien, t, propios);
	}
	return r;
}

Corte tick_aire(Personaje &quien, Turno &t, Tramo &tr) {
	if (t.e.swap_pressed) {
		quien.cambio_aire(t);
	}
	const InicioAire inicio = quien.empieza_aire(t);
	if (quien.inicio_cortado()) {
		return Corte::MATAR;
	}
	if (inicio == InicioAire::TOMADO) {
		return Corte::FIN;
	}
	Avisos propios;
	const Corte r = aire_paso(t.mapa, t.c, t.e, sin_atajo(t.a), inicio, tr, propios);
	reparte(quien, t, propios);
	return atiende_accion(quien, t, tr, r);
}

Corte tick_sigue(Personaje &quien, Turno &t, Tramo &tr, bool en_aire) {
	if (!en_aire) {
		return suelo_sigue(t.mapa, t.c, sin_atajo(t.a), tr);
	}
	if (quien.inicio_cortado()) {
		quien.sigue_inicio(t);
		return Corte::FIN;
	}
	Avisos propios;
	const Corte r = aire_sigue(t.mapa, t.c, t.e, sin_atajo(t.a), tr, propios);
	reparte(quien, t, propios);
	return atiende_accion(quien, t, tr, r);
}

} // namespace cosmic
