// Registro del jugador: el tick de movimiento de Sonic, con sus habilidades, en
// un solo cruce (CosmicPlayer). Sin cálculo. Lo incluye registro.cpp después de
// CosmicTerrain y del empaquetado del cuerpo, que también usa.
#pragma once
#include "personajes/paso.h"
#include "personajes/sonic.h"
#include <godot_cpp/classes/ref.hpp>

namespace {

// Estado de las habilidades de Sonic y datos del tick que no están en el cuerpo
// ni en los ajustes. El mismo orden que Field en
// port/engine/simulation/player/moves/cosmic_sonic.gd.
enum CampoSonic : int64_t {
	PEEL_ACTIVO = 0,
	PEEL_CONTADOR,
	CHAOS_CONTADOR,
	CHAOS_DISPARADO,
	PARED_PEGADO,
	PARED_CONTADOR,
	PARED_LADO,
	PARED_HUECO,
	ESCUDO_MOVIMIENTO,
	ESCUDO_USADO,
	ESCUDO_REBOTE,
	RASTRO_X,
	RASTRO_Y,
	DATO_MUERTO,
	DATO_HERIDO,
	DATO_INVENCIBLE,
	DATO_BORDE_IZQUIERDO,
	DATO_BORDE_DERECHO,
	DATO_ESCUDO,
	DATO_CAMARA_ARRIBA,
	DATO_TICK,
	TOTAL_SONIC
};

// Se suma al número de un aviso cuyo efecto mira a la izquierda.
constexpr int64_t AVISO_IZQUIERDA = 256;

void lee_sonic(const PackedInt64Array &e, cosmic::Sonic &s, cosmic::Datos &d) {
	const int64_t *p = e.ptr();
	s.peelout.activo = p[PEEL_ACTIVO] != 0;
	s.peelout.contador = p[PEEL_CONTADOR];
	s.chaos.contador = p[CHAOS_CONTADOR];
	s.chaos.disparado = p[CHAOS_DISPARADO] != 0;
	s.pared.pegado = p[PARED_PEGADO] != 0;
	s.pared.contador = p[PARED_CONTADOR];
	s.pared.lado = p[PARED_LADO];
	s.pared.hueco = p[PARED_HUECO];
	s.escudos.movimiento = static_cast<cosmic::Escudos::Movimiento>(p[ESCUDO_MOVIMIENTO]);
	s.escudos.usado = p[ESCUDO_USADO] != 0;
	s.escudos.rebote_pendiente = p[ESCUDO_REBOTE] != 0;
	s.escudos.rastro_x = p[RASTRO_X];
	s.escudos.rastro_y = p[RASTRO_Y];
	d.muerto = p[DATO_MUERTO] != 0;
	d.herido = p[DATO_HERIDO] != 0;
	d.invencible = p[DATO_INVENCIBLE] != 0;
	d.borde_izquierdo = p[DATO_BORDE_IZQUIERDO] != 0;
	d.borde_derecho = p[DATO_BORDE_DERECHO] != 0;
	d.escudo = static_cast<cosmic::Escudo>(p[DATO_ESCUDO]);
	d.camara_arriba = p[DATO_CAMARA_ARRIBA];
	d.tick = p[DATO_TICK];
}

void escribe_sonic(const cosmic::Sonic &s, int64_t *p) {
	p[PEEL_ACTIVO] = s.peelout.activo ? 1 : 0;
	p[PEEL_CONTADOR] = s.peelout.contador;
	p[CHAOS_CONTADOR] = s.chaos.contador;
	p[CHAOS_DISPARADO] = s.chaos.disparado ? 1 : 0;
	p[PARED_PEGADO] = s.pared.pegado ? 1 : 0;
	p[PARED_CONTADOR] = s.pared.contador;
	p[PARED_LADO] = s.pared.lado;
	p[PARED_HUECO] = s.pared.hueco;
	p[ESCUDO_MOVIMIENTO] = static_cast<int64_t>(s.escudos.movimiento);
	p[ESCUDO_USADO] = s.escudos.usado ? 1 : 0;
	p[ESCUDO_REBOTE] = s.escudos.rebote_pendiente ? 1 : 0;
	p[RASTRO_X] = s.escudos.rastro_x;
	p[RASTRO_Y] = s.escudos.rastro_y;
}

} // namespace

class CosmicPlayer : public RefCounted {
	GDCLASS(CosmicPlayer, RefCounted)

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("paso_sonic", "terreno", "estado", "sonic", "entrada", "ajustes", "modo", "desde_x", "desde_y", "tramo"),
				&CosmicPlayer::paso_sonic);
	}

public:
	// tramo: vacío al empezar el tick; tras un corte, la vuelta anterior.
	// Devuelve la vuelta de un movimiento y detrás el bloque de Sonic.
	PackedInt64Array paso_sonic(const Ref<CosmicTerrain> &terreno, const PackedInt64Array &estado, const PackedInt64Array &sonic,
			int64_t entrada, const PackedInt64Array &ajustes, int64_t modo, int64_t desde_x, int64_t desde_y,
			const PackedInt64Array &tramo) const {
		if (terreno.is_null() || mal_medidas(estado, ajustes) || sonic.size() < TOTAL_SONIC) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		const cosmic::Entrada e = lee_entrada(entrada);
		const cosmic::Ajustes a = lee_ajustes(ajustes);
		cosmic::Sonic quien;
		cosmic::Datos d;
		lee_sonic(sonic, quien, d);
		const bool sigue = tramo.size() >= TOTAL_VUELTA;
		cosmic::Tramo t = sigue ? lee_tramo(tramo) : cosmic::Tramo();
		cosmic::Avisos v;
		cosmic::Turno turno{ terreno->datos(), c, e, a, d, v };
		const cosmic::Corte r = cosmic::paso_jugador(quien, turno, t, static_cast<cosmic::Modo>(modo), sigue, desde_x, desde_y);
		PackedInt64Array salida = vuelta(c, static_cast<int64_t>(r), v, t);
		salida.resize(TOTAL_VUELTA + TOTAL_SONIC);
		int64_t *p = salida.ptrw();
		for (std::size_t i = 0; i < v.cuantos; i++) {
			p[AVISOS + i] += v.izquierda[i] ? AVISO_IZQUIERDA : 0;
		}
		escribe_sonic(quien, p + TOTAL_VUELTA);
		return salida;
	}
};
