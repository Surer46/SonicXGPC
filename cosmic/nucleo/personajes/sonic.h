// Lo exclusivo de Sonic (sonic_moves.gd).
#pragma once
#include "personajes/chaos_dash.h"
#include "personajes/escudos.h"
#include "personajes/peelout.h"
#include "personajes/personaje.h"
#include "personajes/salto_pared.h"

namespace cosmic {

class Sonic : public Personaje {
public:
	Escudos escudos;
	Peelout peelout;
	ChaosDash chaos;
	SaltoPared pared;

	Corte accion_suelo(Turno &t, Tramo &tr) override;
	InicioAire empieza_aire(Turno &t) override;
	void accion_aire(Turno &t) override;
	void al_aterrizar(Turno &t) override;
	void rebote_antes(Turno &t) override;
	void rebote_despues(Turno &t) override;
	void velocidad_despues(Turno &t) override;
	void cancela_perdidos(Turno &t) override;
	void corta_carga() override;
	void cancela(Turno &t) override;
	void reinicia(Turno &t) override;
	int64_t movimiento_escudo() const override;
	bool impulsando(const Turno &t) const override;
	Pose pose(const Turno &t) const override;
	int64_t ticks_pose() const override;
	int64_t lado_pared() const override;
	int64_t hueco_pared() const override;
};

} // namespace cosmic
