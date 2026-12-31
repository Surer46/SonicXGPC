// Relación del jugador con el suelo, las paredes y el techo (player_terrain.gd).
// Fuera quedan wall_sensor_rect (GDScript), y los cambiadores del mapa
// (estado/cambiadores.h) y el equilibrio sobre un objeto (personajes/paso.cpp).
#pragma once
#include <cstdint>
#include "cuerpo.h"
#include "sensores.h"
#include "terreno.h"

namespace cosmic {

struct Punto {
	int64_t x = 0;
	int64_t y = 0;
};

struct Sonda {
	int64_t distancia = 0;
	bool hay_celda = false;
};

// update_balance. Sobre un objeto deja balance a 0: esa rama es de GDScript.
void equilibrio(const Mapa &mapa, Cuerpo &c);
Sonda sonda_suelo(const Mapa &mapa, const Cuerpo &c, int64_t sy, int64_t sx);
bool centro_en_solido(const Mapa &mapa, const Cuerpo &c);
bool solido_jugador(const Mapa &mapa, const Cuerpo &c, int64_t px, int64_t py);
bool cabe_de_pie(const Mapa &mapa, Cuerpo &c);
bool empuja_abajo(const Mapa &mapa, Cuerpo &c, int64_t pixeles);
bool centro_fuera(const Mapa &mapa, Cuerpo &c, int64_t desde_x_sub, int64_t desde_y_sub);
bool aparta_del_borde(const Mapa &mapa, Cuerpo &c);
int64_t distancia_pared_en(const Mapa &mapa, Cuerpo &c, int64_t lado, int64_t y);
int64_t distancia_pared(const Mapa &mapa, Cuerpo &c, int64_t lado);
void paredes_en_suelo(const Mapa &mapa, Cuerpo &c);
bool suelo_llega_al_sensor(const Mapa &mapa, Cuerpo &c, Punto sensor_empuje);
void golpe_pared(Cuerpo &c);
int64_t sitio_delante(const Mapa &mapa, Cuerpo &c, int64_t prueba, bool con_velocidad);
Punto punto_empuje(int64_t prueba, int64_t en_x_sub, int64_t en_y_sub);
int64_t sitio_pared(const Mapa &mapa, Cuerpo &c, int64_t dir);
int64_t redondea_cuadrante(int64_t a);
bool pos_angulo(const Mapa &mapa, Cuerpo &c); // angle_pos
void prueba_otro_cuadrante(const Mapa &mapa, Cuerpo &c, int64_t angulo, int64_t modo);
bool pos_angulo_en(const Mapa &mapa, Cuerpo &c, int64_t modo);
int64_t angulo_sonic(Cuerpo &c, int64_t d_primario, int64_t d_secundario);
int64_t separacion_angulo(const Cuerpo &c, int64_t angulo);
int64_t sitio_arriba(const Mapa &mapa, Cuerpo &c, int64_t a);
Par suelo_bajo_pies(const Mapa &mapa, Cuerpo &c); // check_floor(p)
int64_t con_signo(int64_t v); // sbyte

} // namespace cosmic
