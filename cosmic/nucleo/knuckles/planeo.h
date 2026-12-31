// Planeo, caída tras el planeo y deslizamiento (knuckles_glide.gd).
#pragma once
#include <cstdint>
#include "knuckles/escalada.h"
#include "personajes/personaje.h"

namespace cosmic {

struct Planeo {
	enum class Estado : int64_t { NADA, PLANEA, CAE, DESLIZA };

	Estado estado = Estado::NADA;
	int64_t giro = 0; // turn
	Pose recupera = Pose::NADA; // recover

	void intenta(Turno &t); // try_start
	// step. MATAR: quien llama mata y llama a sigue.
	Corte paso(Turno &t, Escalada &pared);
	void sigue(Turno &t, Escalada &pared);
	void para(Turno &t); // stop
	void caduca_recuperacion(const Turno &t); // expire_recover
	void reinicia(Cuerpo &c); // reset
	bool ataca() const; // attacking
	Pose pose() const;
	void cae(Turno &t); // fall

private:
	// La función cortada en su level_bound.
	enum class Resto { NADA, PLANEA, CAE, DESLIZA };
	Resto resto = Resto::NADA;

	Corte planea(Turno &t, Escalada &pared); // _glide_step
	void planea_sigue(Turno &t, Escalada &pared);
	void velocidad(Turno &t); // _glide_speed
	void gira(const Entrada &e); // _turn
	void toca_suelo(Turno &t); // _hit_floor
	void toca_pared(Turno &t, Escalada &pared); // _hit_wall
	void para_en_suelo(Turno &t); // _stop_on_floor
	Corte cae_paso(Turno &t); // _fall_step
	void cae_sigue(Turno &t);
	Corte desliza(Turno &t); // _slide_step
	void desliza_sigue(Turno &t);
	void levanta(Turno &t); // _get_up
	void recupera_con(Turno &t, Pose vista); // _recover
};

} // namespace cosmic
