// Rodar, spindash y túneles de rodar (player_roll.gd).
//
// CÓMO SE LLAMA UN TICK RODANDO (PlayerRoll.roll_step): como el suelo
// (movimiento_suelo.h) sin ground_action: rodar_paso y, tras cada corte,
// suelo_sigue.
//
// comprueba_spindash llamada suelta: Corte::SIGUE = no hay carga ni la empieza
// y no ha hecho nada. Con Corte::MATAR: matar y suelo_sigue.
// entra_en_tunel y sale_del_tunel son de una sola llamada: avisos en orden.
#pragma once
#include "avisos.h"
#include "cuerpo.h"
#include "entrada.h"
#include "terreno.h"

namespace cosmic {

Corte rodar_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v); // roll_step
void rueda(Cuerpo &c, const Entrada &e, Avisos &v); // roll
void empieza_a_rodar(Cuerpo &c); // start_rolling
void empieza_a_rodar_en_superficie(Cuerpo &c); // start_rolling_on_surface
void repele_rodando(Cuerpo &c); // roll_repel
void velocidad_rodando(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Avisos &v); // _roll_speed
void friccion_de_rodar(Cuerpo &c, const Entrada &e, const Ajustes &a); // roll_input_friction
void para_si_quieto(const Mapa &mapa, Cuerpo &c); // roll_stop_if_still
// check_spindash: SIGUE si el tick continúa; FIN o MATAR si se queda con él.
Corte comprueba_spindash(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v);
void entra_en_tunel(Cuerpo &c, Avisos &v); // enter_roll_tunnel
void sale_del_tunel(Cuerpo &c, Avisos &v); // exit_roll_tunnel

} // namespace cosmic
