// Las funciones sueltas del jugador: cada una, en el mismo orden que en GDScript.
#include "jugador_terreno.h"
#include "movimiento_aire.h"
#include "movimiento_rodar.h"
#include "personajes/paso_comun.h"
#include "pista.h"

namespace cosmic {

namespace {

using interno::Paso;

// Player.reset_abilities.
void reinicia(Paso &p) {
	Estado &s = p.s;
	s.rampa.indice = -1;
	s.rampa.pos = 0;
	p.c.in_roll_tunnel = false;
	estado::tabla_reinicia(s.tabla);
	estado::super_revierte(s.super, p.estados);
	p.recoge();
	p.refresca();
	p.quien.reinicia(p.t);
	p.recoge();
	estado::barra_suelta(s.barra);
	estado::hielo_descongela(s.hielo);
	s.hielo.ice_knocked = false;
	s.bar_spin = false;
	s.sliding = false;
}

// Las que anotan avisos de movimiento: el personaje atiende los suyos.
int64_t mueve(Paso &p, Orden cual, int64_t q, int64_t r) {
	Avisos propios;
	int64_t resultado = 0;
	Cuerpo &c = p.c;
	switch (cual) {
		case Orden::POSA: posa(p.t.mapa, c, p.a, propios); break;
		case Orden::SALTA: resultado = salta(p.t.mapa, c, p.a, propios) ? 1 : 0; break;
		case Orden::ATERRIZA: aterriza(p.t.mapa, c, p.t.e, p.a, q, r, propios); break;
		case Orden::ENTRA_TUNEL: entra_en_tunel(c, propios); break;
		case Orden::SALE_TUNEL: sale_del_tunel(c, propios); break;
		default: break;
	}
	reparte(p.quien, p.t, propios);
	p.recoge();
	return resultado;
}

int64_t ejecuta(Paso &p, Orden cual, int64_t q, int64_t r) {
	Estado &s = p.s;
	Cuerpo &c = p.c;
	const Mapa &mapa = p.t.mapa;
	int64_t resultado = 0;
	switch (cual) {
		case Orden::HIERE:
			estado::salud_hiere(mapa, c, p.a, s.salud, s.super, s.hielo, q, p.datos_salud(), p.estados);
			break;
		case Orden::TOCA_HIERE:
			resultado = estado::salud_toca_hiere(mapa, c, p.a, s.salud, s.super, s.hielo, q, p.datos_salud(), p.estados) ? 1 : 0;
			break;
		case Orden::TOCA_HIERE2:
			resultado = estado::salud_toca_hiere2(mapa, c, p.a, s.salud, s.super, s.hielo, q, p.datos_salud(), p.estados) ? 1 : 0;
			break;
		case Orden::MATA:
			estado::salud_mata(mapa, c, p.a, s.salud, s.super, p.datos_salud(), p.estados);
			break;
		case Orden::REAPARECE:
			estado::salud_reaparece(c, s.salud, s.agua.air_left, s.agua.underwater, s.agua.drowning, q, r, p.estados);
			// salud_reaparece solo lo pide: aquí se hace entero.
			p.recoge();
			reinicia(p);
			c.move_lock = 0;
			c.ground_angle = 0;
			break;
		case Orden::REINICIA: reinicia(p); break;
		case Orden::CONGELA:
			estado::hielo_congela(mapa, c, p.a, s.hielo, s.salud, s.super, p.w.presentando, p.estados);
			break;
		case Orden::RESPIRA:
			s.breathing_ticks = constantes::BREATHE_POSE_TICKS;
			estado::agua_respira(c, s.agua, p.estados);
			break;
		case Orden::AGARRA: estado::barra_agarra(c, s.barra, 0, p.estados); break;
		case Orden::MONTA: estado::tabla_monta(mapa, c, s.tabla, p.estados); break;
		case Orden::CAE_TABLA:
			resultado = estado::tabla_cae(mapa, c, p.a, s.tabla, s.salud.dead, p.estados) ? 1 : 0;
			break;
		case Orden::TRUCO: estado::tabla_inicia_truco(c, s.tabla); break;
		case Orden::RUEDA: empieza_a_rodar(c); break;
		case Orden::RUEDA_EN_SUPERFICIE: empieza_a_rodar_en_superficie(c); break;
		case Orden::TRACCION: traccion(c); break;
		case Orden::SITIO_PARED: {
			const int64_t giro = q > 0 ? constantes::ANGLE_FULL_TURN - constantes::ANGLE_RIGHT_ANGLE
									   : constantes::ANGLE_RIGHT_ANGLE;
			resultado = sitio_delante(mapa, c, (c.ground_angle + giro) & 0xFF, false);
			break;
		}
		case Orden::CANCELA: p.quien.cancela(p.t); break;
		default: resultado = mueve(p, cual, q, r); break;
	}
	p.recoge();
	return resultado;
}

} // namespace

Vuelta orden_jugador(Personaje &quien, const Mapa &mapa, Cuerpo &c, const Entrada &e, Ajustes a, Datos d,
		Estado &s, const Mundo &w, Orden cual, int64_t p, int64_t q) {
	Tramo tr;
	Paso paso(quien, mapa, c, e, a, d, s, w, tr);
	paso.refresca();
	paso.out.resultado = ejecuta(paso, cual, p, q);
	return paso.out;
}

} // namespace cosmic
