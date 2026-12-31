// Ficha de Knuckles (knuckles_moves.gd): planea, cae, se desliza, se agarra a
// las paredes y trepa. No tiene habilidades de escudo.
#pragma once
#include "knuckles/escalada.h"
#include "knuckles/planeo.h"
#include "personajes/personaje.h"

namespace cosmic {

class Knuckles : public Personaje {
public:
	Planeo planeo;
	Escalada pared;

	InicioAire empieza_aire(Turno &t) override;
	bool inicio_cortado() const override { return cortado != Cortado::NADA; }
	void sigue_inicio(Turno &t) override;
	void accion_aire(Turno &t) override;
	void al_aterrizar(Turno &t) override;
	void cancela(Turno &t) override;
	void cancela_perdidos(Turno &t) override;
	void cambia_escudo(Turno &) override {} // el planeo no depende del escudo
	void reinicia(Turno &t) override;
	bool golpea_desde_abajo(const Turno &, int64_t, int64_t) const override { return planeo.ataca(); }
	bool rompe_monitores() const override { return planeo.ataca(); }
	Pose pose(const Turno &) const override;
	int64_t cuadro_pose() const override { return pared.cuadro_pose(); }
	Punto desfase_pose() const override { return pared.resto(); }
	int64_t lado_pared() const override;
	int64_t angulo_planeo() const override { return planeo.giro; }

private:
	enum class Cortado { NADA, PLANEO, PARED };
	Cortado cortado = Cortado::NADA;
};

} // namespace cosmic
