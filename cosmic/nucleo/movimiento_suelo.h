// Movimiento en el suelo (player_ground.gd).
//
// CÓMO SE LLAMA UN TICK EN EL SUELO (PlayerGround.ground_step; rodando vale lo
// mismo con rodar_paso de movimiento_rodar.h y sin el paso 1):
//   1. Quien llama: si character.ground_action(p, input), el tick termina.
//   2. Rellena Cuerpo, Entrada y Ajustes; corte = suelo_paso(...).
//   3. Mientras corte != Corte::FIN:
//        a. Copia el cuerpo al jugador y ejecuta los avisos en orden.
//        b. MATAR: PlayerHealth.kill(p).
//           RAMPA: si PlayerRamps.try_ramp(p) devuelve true, el tick termina.
//        c. Vuelve a rellenar Cuerpo y Ajustes, vacía los avisos y
//           corte = suelo_sigue(...), con el mismo Tramo.
//   4. Copia el cuerpo al jugador y ejecuta los avisos.
// Sin rampas (mira_rampas = false) y sin caer del nivel es una sola llamada.
// El mapa de colisión tiene que existir.
#pragma once
#include <cstdint>
#include "avisos.h"
#include "cuerpo.h"
#include "entrada.h"
#include "terreno.h"

namespace cosmic {

Corte suelo_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v);
// Sigue suelo_paso o rodar_paso después de MATAR o RAMPA.
Corte suelo_sigue(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Tramo &t);
// Desde "var x0 := p.x_sub": mueve y, si no hay que mirar rampas, asienta.
Corte mueve_en_suelo(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Tramo &t);

void sigue_suelo(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t dx, int64_t dy,
		bool tope_rodar); // follow_ground
void reintenta_en_subpasos(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t dx, int64_t dy,
		bool tope_rodar); // ground_substep_retry
// angulo0 = -1: sin posición anterior (usa la actual).
void suelo_bajo_pared(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0); // floor_under_wall
void guarda_cuerpo(const Mapa &mapa, Cuerpo &c, int64_t x0, int64_t y0, int64_t angulo0, int64_t hundido0); // body_clip_guard
bool recorta_cuerpo(const Mapa &mapa, Cuerpo &c, int64_t hundido0); // _clips_body
int64_t hundido_cabeza(const Mapa &mapa, Cuerpo &c); // head_sink
void anda(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Avisos &v); // _move
void actualiza_frenazo(Cuerpo &c, const Entrada &e, Avisos &v); // _update_skid
void repele_pendiente(Cuerpo &c); // slope_repel
void resiste_pendiente(Cuerpo &c); // slope_resist
void anda_izquierda(Cuerpo &c, const Ajustes &a); // move_left
void anda_derecha(Cuerpo &c, const Ajustes &a); // move_right
void friccion(Cuerpo &c, const Ajustes &a);

} // namespace cosmic
