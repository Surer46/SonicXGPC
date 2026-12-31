// Salto, aire y aterrizaje (player_air.gd).
//
// CÓMO SE LLAMA UN TICK EN EL AIRE (PlayerAir.air_step):
//   1. Quien llama: si input.swap_pressed, character.swap_action(p). Después
//      inicio = character.air_begin(p, input). Si es TAKEN, el tick termina.
//   2. Rellena Cuerpo, Entrada (la misma que p.last_input) y Ajustes;
//      corte = aire_paso(..., inicio, ...).
//   3. Mientras corte != Corte::FIN:
//        a. Copia el cuerpo al jugador y ejecuta los avisos en orden.
//        b. ACCION: character.air_action(p, input).
//           MATAR: PlayerHealth.kill(p).
//        c. Vuelve a rellenar Cuerpo y Ajustes (caja_al_aterrizar cambia si la
//           acción empieza un planeo), vacía los avisos y
//           corte = aire_sigue(...), con el mismo Tramo.
//   4. Copia el cuerpo al jugador y ejecuta los avisos.
// Sin pulsar salto es una sola llamada.
//
// character.land(p) llega como Aviso::ATERRIZA. Lo único suyo que cambia la
// física a mitad de función (restaurar la caja del planeo) ya lo ha hecho el
// núcleo si caja_al_aterrizar; repetirlo después no mueve nada.
//
// salta, aterriza, posa y choca_en_aire son de una sola llamada (las usan también
// otros archivos): copia el cuerpo y ejecuta los avisos.
// El mapa de colisión tiene que existir.
#pragma once
#include <cstdint>
#include "avisos.h"
#include "cuerpo.h"
#include "entrada.h"
#include "terreno.h"

namespace cosmic {

// CharacterMoves.AirStep.
enum class InicioAire : int32_t { SIGUE, TOMADO, SALTADO, IMPULSADO };

bool salta(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Avisos &v); // jump
Corte aire_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, InicioAire inicio, Tramo &t,
		Avisos &v); // air_step
Corte aire_sigue(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v);
int64_t gravedad_aire(const Ajustes &a); // air_gravity
void angulo_de_salto(Cuerpo &c); // _jump_angle
void altura_de_salto(Cuerpo &c, const Entrada &e, const Ajustes &a); // _jump_height
void dirige_en_aire(Cuerpo &c, const Entrada &e, const Ajustes &a); // chg_jump_dir
void frena_en_la_cima(Cuerpo &c); // jump_peak_decelerate
void choca_en_aire(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, int64_t x0, Avisos &v); // do_level_collision
void paredes_en_aire(const Mapa &mapa, Cuerpo &c); // _air_walls
void sal_del_techo(const Mapa &mapa, Cuerpo &c, int64_t pixeles, int64_t x0); // _push_out_of_ceiling
void techo_o_suelo(const Mapa &mapa, Cuerpo &c, const Ajustes &a, int64_t x0, Avisos &v); // _hit_ceiling_or_floor
void aterriza(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, int64_t distancia, int64_t angulo,
		Avisos &v); // land
void resbala_por_pared(Cuerpo &c, const Entrada &e); // _slide_down_wall
void posa(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Avisos &v); // reset_on_floor
// KnucklesBox.restore_radii con los pies en el suelo: radios de pie sin meterse
// en el techo.
void restaura_caja(const Mapa &mapa, Cuerpo &c);

} // namespace cosmic
