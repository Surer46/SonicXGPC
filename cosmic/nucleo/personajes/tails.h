// Ficha de Tails (tails_moves.gd).
#pragma once
#include "personajes/personaje.h"
#include "personajes/vuelo.h"

namespace cosmic {

class Tails : public Personaje {
public:
	Vuelo vuelo;

	InicioAire empieza_aire(Turno &t) override;
	void accion_aire(Turno &t) override;
	void cambio_aire(Turno &t) override;
	void al_aterrizar(Turno &t) override;
	void cancela(Turno &t) override;
	void cancela_perdidos(Turno &t) override;
	void cambia_escudo(Turno &) override {} // el vuelo no depende del escudo
	void reinicia(Turno &t) override;
	bool golpea_desde_abajo(const Turno &t, int64_t x, int64_t y) const override;
	Pose pose(const Turno &t) const override;
	bool sube(const Turno &t) const override;
	bool usa_cambio() const override { return true; }
	UsoCambio uso_cambio() const override;
};

} // namespace cosmic
