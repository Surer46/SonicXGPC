// Sacacorchos y rampas del jugador (player_ramps.gd).
// Los datos de cada pieza entran en RampaDatos; el núcleo no conoce CorkscrewRamp.
#pragma once
#include <cstdint>
#include <vector>
#include "cuerpo.h"
#include "entrada.h"
#include "estado/avisos_estado.h"
#include "estado/mirada.h"
#include "estado/salud.h"
#include "estado/super.h"
#include "terreno.h"

namespace cosmic::estado {

enum class TipoRampa : int32_t {
	CORKSCREW_COLLISION = 0,
	SPEED_RAMP = 1,
	SPEED_RAMP_MIRROR = 2,
	SPEED_RAMP_LONG = 3,
};

struct RampaDatos {
	TipoRampa tipo = TipoRampa::CORKSCREW_COLLISION;
	std::vector<int64_t> xs;
	std::vector<int64_t> ys;
	std::vector<int64_t> cum;
	std::vector<int64_t> angles;
	int32_t indice_prev = -1;
	int32_t indice_next = -1;

	bool es_sacacorchos_horizontal() const;
	int64_t longitud() const;
	int64_t longitud_horizontal() const;
	bool acepta(int64_t gsp) const;
	bool permite_salto() const;
	bool fuerza_rodar() const;
	bool se_suelta_lento() const;
	bool inicio_es_suelo() const;
	bool fin_es_suelo() const;
	int64_t tramo_en(int64_t s) const;
	void punto_en(int64_t s, int64_t &px, int64_t &py) const;
	int64_t angulo_en(int64_t s) const;
	void punto_en_x(int64_t x_rel, int64_t &px, int64_t &py) const;
	int64_t angulo_en_x(int64_t x_rel) const;
};

struct EstadoRampa {
	int32_t indice = -1; // -1 = sin rampa
	int64_t pos = 0; // ramp_pos
};

// CorkscrewRamp.find_entry: la primera pieza en la que entra, con la distancia.
bool rampa_busca(const Cuerpo &c, const std::vector<RampaDatos> &rampas, int32_t &indice, int64_t &pos);
bool rampa_intenta(Cuerpo &c, const Ajustes &a, EstadoRampa &er, const std::vector<RampaDatos> &rampas,
		int32_t entrada_indice, int64_t entrada_pos, AvisosEstado &v); // try_ramp
void rampa_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, EstadoRampa &er,
		const std::vector<RampaDatos> &rampas, Mirada &m, EstadoSalud &s, EstadoSuper &sp,
		const DatosSalud &ds, AvisosEstado &v); // ramp_step
void rampa_coloca(Cuerpo &c, const EstadoRampa &er, const RampaDatos &r); // ramp_place

} // namespace cosmic::estado
