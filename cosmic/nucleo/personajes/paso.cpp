#include "personajes/paso.h"
#include "jugador_terreno.h"
#include "personajes/paso_comun.h"

namespace cosmic {

namespace {

using interno::Paso;

void registra(Paso &p) {
	p.out.registra = true;
	p.out.registro_x = p.c.pixel_x();
	p.out.registro_y = p.c.pixel_y();
}

// _cancel_lost_states.
void cancela_perdidos(Paso &p) {
	Estado &s = p.s;
	p.refresca();
	p.quien.cancela_perdidos(p.t);
	p.recoge();
	if (s.salud.dead || s.agua.drowning) {
		estado::super_revierte(s.super, p.estados);
		p.recoge();
	}
	const bool fuera = s.salud.dead || s.salud.hurt || s.agua.drowning;
	if (s.barra.colgado() && (fuera || p.w.control_locked)) {
		estado::barra_suelta(s.barra);
	}
	if (fuera) {
		s.bar_spin = false;
	}
	if (s.salud.dead || s.agua.drowning) {
		s.sliding = false;
	}
	if (s.rampa.indice != -1 && (fuera || !p.c.grounded || p.c.on_object)) {
		s.rampa.indice = -1;
	}
}

// Rutinas 4, 6 y 8.
void rutina(Paso &p) {
	p.c.balance = 0;
	p.c.spring_launched = false;
	p.s.blink_time = 0;
	p.s.breathing_ticks = 0;
	p.refresca();
	const bool fuera_ya = p.s.salud.gone;
	estado::salud_paso_rutina(p.t.mapa, p.c, p.a, p.s.salud, p.s.super, p.s.hielo, p.s.mirada, p.datos_salud(),
			p.estados, p.t.e);
	p.recoge();
	if (!fuera_ya) {
		registra(p);
	}
	p.out.corte = Salir::RUTINA;
}

void boton_super(Paso &p) {
	const Estado &s = p.s;
	estado::DatosSuper ds;
	ds.super_allowed = p.w.super_allowed;
	ds.rings = s.salud.rings;
	ds.hurt = s.salud.hurt;
	ds.dead = s.salud.dead;
	ds.drowning = s.agua.drowning;
	ds.frozen = s.hielo.frozen;
	ds.control_locked = p.w.control_locked;
	ds.transform_ticks_personaje = p.w.transform_ticks;
	ds.shield_move = p.quien.movimiento_escudo();
	estado::super_usa_boton(p.s.super, p.c, ds, p.w.super_pressed, p.estados);
	p.recoge();
}

// try_ramp con las piezas del nivel.
bool entra_en_rampa(Paso &p) {
	if (!p.a.mira_rampas || p.c.on_object) {
		return false;
	}
	int32_t indice = -1;
	int64_t pos = 0;
	if (!estado::rampa_busca(p.c, *p.w.rampas, indice, pos)) {
		return false;
	}
	return estado::rampa_intenta(p.c, p.a, p.s.rampa, *p.w.rampas, indice, pos, p.estados);
}

// Sigue tras los cortes hasta FIN o RAMPA. MATAR es PlayerHealth.kill.
Corte atiende(Paso &p, Corte r, bool en_aire) {
	p.recoge();
	while (r == Corte::MATAR || (r == Corte::RAMPA && p.w.rampas != nullptr)) {
		if (r == Corte::MATAR) {
			estado::salud_mata(p.t.mapa, p.c, p.a, p.s.salud, p.s.super, p.datos_salud(), p.estados);
		} else if (entra_en_rampa(p)) {
			p.recoge();
			return Corte::FIN;
		}
		p.recoge();
		p.refresca();
		r = tick_sigue(p.quien, p.t, p.tr, en_aire);
		p.recoge();
	}
	return r;
}

Corte mueve(Paso &p) {
	p.s.desde_x = p.c.x_sub;
	p.s.desde_y = p.c.y_sub;
	if (p.a.tabla) {
		estado::tabla_conduce(p.c);
	}
	p.refresca();
	if (!p.c.grounded) {
		return atiende(p, tick_aire(p.quien, p.t, p.tr), true);
	}
	if (p.s.rampa.indice >= 0 && p.w.rampas != nullptr) {
		estado::rampa_paso(p.t.mapa, p.c, p.t.e, p.a, p.s.rampa, *p.w.rampas, p.s.mirada, p.s.salud, p.s.super,
				p.datos_salud(), p.estados);
		p.recoge();
		return Corte::FIN;
	}
	return atiende(p, p.c.rolling ? tick_rodar(p.quien, p.t, p.tr) : tick_suelo(p.quien, p.t, p.tr), false);
}

void despues_de_mover(Paso &p, bool en_rampa) {
	// A257: las rampas mueven por su propio camino.
	if (!en_rampa && p.s.rampa.indice == -1) {
		centro_fuera(p.t.mapa, p.c, p.s.desde_x, p.s.desde_y);
	}
	p.refresca();
	p.quien.rebote_despues(p.t);
	p.quien.velocidad_despues(p.t);
	p.recoge();
}

void equilibra(Paso &p) {
	Cuerpo &c = p.c;
	const Mundo &w = p.w;
	c.drowning = p.s.agua.drowning;
	equilibrio(p.t.mapa, c);
	if (!c.on_object || !w.hay_objeto || !c.grounded || c.rolling || c.spindash || c.drowning || c.move_lock != 0
			|| c.gsp != 0 || ((c.ground_angle + constantes::ANGLE_QUADRANT_ROUND) & constantes::ANGLE_QUADRANT_MASK) != 0) {
		return;
	}
	const int64_t d1 = w.objeto_ancho + c.pixel_x() - w.objeto_x;
	if (d1 < constantes::BALANCE_OBJECT_MARGIN) {
		c.balance = -1;
	} else if (d1 >= w.objeto_ancho * 2 - constantes::BALANCE_OBJECT_MARGIN) {
		c.balance = 1;
	}
}

// Obj01_Display, cambiadores, Sonic_RecordPos, Sonic_Water, Obj0A, el
// equilibrio y el truco de la tabla.
void cierra(Paso &p) {
	Estado &s = p.s;
	Cuerpo &c = p.c;
	s.blink_time = (s.salud.dead || s.salud.hurt) ? 0 : s.salud.invulnerable_time;
	estado::salud_temporizadores(s.salud);
	estado::super_gasta(s.super, s.salud.rings, p.estados);
	p.recoge();
	if (p.w.cambiadores != nullptr && p.w.dentro != nullptr) {
		estado::cambia_capa(c, *p.w.cambiadores, *p.w.dentro);
	}
	registra(p);
	estado::agua_actualiza(c, s.agua, s.salud, p.w.hay_agua, p.w.nivel_agua, p.estados);
	p.recoge();
	if (s.breathing_ticks > 0) {
		const bool corta = s.salud.dead || s.salud.hurt || s.agua.drowning || s.hielo.frozen || !s.agua.underwater;
		s.breathing_ticks = corta ? 0 : s.breathing_ticks - 1;
	}
	estado::agua_cuenta_aire(c, s.agua, s.salud, p.estados);
	p.recoge();
	if (c.grounded) {
		c.spring_launched = false;
	}
	if (!c.grounded || c.rolling || c.spindash || c.gsp == 0) {
		c.skidding = false;
	}
	equilibra(p);
	estado::tabla_avanza_truco(c, s.tabla);
}

void entero(Paso &p, Entrar entrar) {
	Estado &s = p.s;
	if (entrar == Entrar::INICIO) {
		cancela_perdidos(p);
		if (s.salud.dead || s.salud.hurt) {
			rutina(p);
			return;
		}
		p.refresca();
		p.quien.rebote_antes(p.t);
		p.recoge();
		boton_super(p);
		const bool quieto = estado::super_sostiene(s.super, p.estados);
		p.recoge();
		if (s.barra.colgado()) {
			p.refresca();
			estado::barra_paso(p.c, p.t.e, p.a, s.barra, p.estados);
			p.recoge();
		} else if (!s.agua.drowning && !quieto) {
			const bool en_rampa = s.rampa.indice != -1;
			if (mueve(p) == Corte::RAMPA) {
				p.out.corte = Salir::RAMPA;
				return;
			}
			despues_de_mover(p, en_rampa);
		}
	} else {
		p.refresca();
		if (entrar == Entrar::SIN_RAMPA) {
			const Corte r = tick_sigue(p.quien, p.t, p.tr, false);
			if (atiende(p, r, false) == Corte::RAMPA) {
				p.out.corte = Salir::RAMPA;
				return;
			}
		}
		despues_de_mover(p, entrar == Entrar::EN_RAMPA);
	}
	cierra(p);
}

} // namespace

Vuelta paso_jugador(Personaje &quien, const Mapa &mapa, Cuerpo &c, const Entrada &e, Ajustes a, Datos d,
		Estado &s, const Mundo &w, Tramo &tr, Entrar entrar) {
	Paso paso(quien, mapa, c, e, a, d, s, w, tr);
	entero(paso, entrar);
	return paso.out;
}

} // namespace cosmic
