#include "personajes/paso.h"
#include "jugador_terreno.h"

namespace cosmic {

static Corte mueve(Personaje &quien, Turno &t, Tramo &tr, Modo modo, bool sigue) {
	if (sigue) {
		return tick_sigue(quien, t, tr, modo == Modo::AIRE);
	}
	if (modo == Modo::AIRE) {
		return tick_aire(quien, t, tr);
	}
	return modo == Modo::RODAR ? tick_rodar(quien, t, tr) : tick_suelo(quien, t, tr);
}

Corte paso_jugador(Personaje &quien, Turno &t, Tramo &tr, Modo modo, bool sigue, int64_t desde_x, int64_t desde_y) {
	const Corte r = mueve(quien, t, tr, modo, sigue);
	if (r == Corte::FIN) {
		centro_fuera(t.mapa, t.c, desde_x, desde_y);
		quien.rebote_despues(t);
		quien.velocidad_despues(t);
	}
	return r;
}

} // namespace cosmic
