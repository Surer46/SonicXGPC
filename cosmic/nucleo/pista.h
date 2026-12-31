// Pista a mucha velocidad (track_follow.gd) y Obj01_Traction
// (PlayerGround.traction).
#pragma once
#include <array>
#include <cstdint>
#include "cuerpo.h"
#include "terreno.h"

namespace cosmic {

// Lo que guarda _save. Los ángulos cruzados NO: quedan como los dejen los pasos.
struct Guardado {
	int64_t x_sub, y_sub, ground_angle, xsp, ysp;
	bool grounded, pushing;
	std::array<int64_t, 2> ranuras;
	int64_t gsp;
};

void traccion(Cuerpo &c);
Guardado guarda(const Cuerpo &c);
void restaura(Cuerpo &c, const Guardado &s);
bool sigue_en_pista(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t gsp0);
bool curva_delante(const Mapa &mapa, Cuerpo &c);
bool curva_hasta_suelo(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t gsp0, int64_t suelo_y);
bool camina_hasta_curva(const Mapa &mapa, Cuerpo &c, int64_t pasos, int64_t max_pasos, int64_t angulo0, int64_t suelo_y);
int64_t pasos_del_tick(const Cuerpo &c);
int64_t cuenta_pasos(const Cuerpo &c, int64_t paso);
bool camina_fino_dentro(const Mapa &mapa, Cuerpo &c, int64_t angulo0, int64_t extra);
bool camina(const Mapa &mapa, Cuerpo &c, int64_t pasos, int64_t cuantos);
void pon_velocidad(Cuerpo &c);
bool hacia_dentro(const Cuerpo &c, int64_t angulo0);
bool acaba_empinada(int64_t angulo0, int64_t angulo1);

} // namespace cosmic
