#include "personajes/paso.h"
#include "estado/tabla.h"
#include "jugador_terreno.h"

namespace cosmic {

namespace {

using estado::AvisoEstado;

// Un tick en curso: las mismas piezas que Player.step, en su orden.
struct Paso final : estado::Oyente {
	Personaje &quien;
	Cuerpo &c;
	Ajustes a;
	Datos d;
	Estado &s;
	const Mundo &w;
	Tramo &tr;
	Avisos movimiento;
	estado::AvisosEstado estados;
	Turno t;
	Vuelta out;

	Paso(Personaje &p_quien, const Mapa &mapa, Cuerpo &p_c, const Entrada &e, const Ajustes &p_a, const Datos &p_d,
			Estado &p_s, const Mundo &p_w, Tramo &p_tr) :
			quien(p_quien), c(p_c), a(p_a), d(p_d), s(p_s), w(p_w), tr(p_tr), t{ mapa, c, e, a, d, movimiento } {
		movimiento.origen_x = &c.x_sub;
		movimiento.origen_y = &c.y_sub;
		estados.oyente = this;
	}

	// Los ganchos que en GDScript corren a mitad de la función que avisa.
	// Ven los ajustes de ese momento: kill() ya revirtió Super al aterrizar.
	// Lo anterior al gancho se recoge antes: lo que él haga suena detrás.
	void aviso(AvisoEstado tipo) override {
		switch (tipo) {
			case AvisoEstado::ATERRIZA:
			case AvisoEstado::CANCELA_CARGA:
			case AvisoEstado::CAMBIA_ESCUDO:
			case AvisoEstado::CANCELA_PERSONAJE:
			case AvisoEstado::CANCELA_HABILIDAD_ESCUDO:
			case AvisoEstado::REINICIA_PERSONAJE:
			case AvisoEstado::REINICIA_HABILIDADES: break;
			default: return;
		}
		recoge();
		refresca();
		switch (tipo) {
			case AvisoEstado::ATERRIZA: quien.al_aterrizar(t); break;
			case AvisoEstado::CANCELA_CARGA: quien.corta_carga(); break;
			case AvisoEstado::CAMBIA_ESCUDO: quien.cambia_escudo(t); break;
			case AvisoEstado::CANCELA_PERSONAJE:
			case AvisoEstado::CANCELA_HABILIDAD_ESCUDO: quien.cancela(t); break;
			default: quien.reinicia(t); break;
		}
		recoge();
	}

	// Lo que Datos y Ajustes toman del estado, que cambia a mitad del tick.
	void refresca() {
		c.drowning = s.agua.drowning;
		d.muerto = s.salud.dead;
		d.herido = s.salud.hurt;
		d.invencible = s.salud.invincible;
		d.escudo = static_cast<Escudo>(s.salud.shield);
		a.bajo_agua = s.agua.underwater;
		a.zapatillas = s.salud.speed_shoes;
		a.super_activo = s.super.active;
		a.pluma = s.salud.feather;
		// La caja la restaura al_aterrizar, que aquí sí corre (personaje.h).
		a.caja_al_aterrizar = false;
	}

	// Pasa a la lista única lo anotado desde la vez anterior. Cada paso anota en
	// una sola de las dos colas.
	void recoge() {
		for (std::size_t i = 0; i < movimiento.cuantos; i++) {
			out.sucesos.push_back({ SUCESO_MOVIMIENTO + static_cast<int64_t>(movimiento.lista[i]), 0, movimiento.x[i],
					movimiento.y[i], movimiento.izquierda[i] });
		}
		movimiento.limpia();
		for (std::size_t i = 0; i < estados.cuantos; i++) {
			const estado::RegistroAviso &r = estados.lista[i];
			out.sucesos.push_back({ static_cast<int64_t>(r.tipo), r.valor, c.x_sub, c.y_sub, r.izquierda });
		}
		estados.limpia();
	}

	void registra() {
		out.registra = true;
		out.registro_x = c.pixel_x();
		out.registro_y = c.pixel_y();
	}

	estado::DatosSalud datos_salud() const {
		return { w.presentando, s.agua.drowning, w.death_view_bottom };
	}

	// _cancel_lost_states. Colgado y en rampa no llegan aquí.
	void cancela_perdidos() {
		refresca();
		quien.cancela_perdidos(t);
		recoge();
		if (s.salud.dead || s.agua.drowning) {
			estado::super_revierte(s.super, estados);
			recoge();
		}
		const bool fuera = s.salud.dead || s.salud.hurt || s.agua.drowning;
		if (fuera) {
			s.bar_spin = false;
		}
		if (s.salud.dead || s.agua.drowning) {
			s.sliding = false;
		}
	}

	// Rutinas 4, 6 y 8.
	void rutina() {
		c.balance = 0;
		c.spring_launched = false;
		s.blink_time = 0;
		s.breathing_ticks = 0;
		refresca();
		const bool fuera_ya = s.salud.gone;
		estado::salud_paso_rutina(t.mapa, c, a, s.salud, s.super, s.hielo, s.mirada, datos_salud(), estados, t.e);
		recoge();
		if (!fuera_ya) {
			registra();
		}
		out.corte = Salir::RUTINA;
	}

	void boton_super() {
		estado::DatosSuper ds;
		ds.super_allowed = w.super_allowed;
		ds.rings = s.salud.rings;
		ds.hurt = s.salud.hurt;
		ds.dead = s.salud.dead;
		ds.drowning = s.agua.drowning;
		ds.frozen = s.hielo.frozen;
		ds.control_locked = w.control_locked;
		ds.transform_ticks_personaje = w.transform_ticks;
		ds.shield_move = quien.movimiento_escudo();
		estado::super_usa_boton(s.super, c, ds, w.super_pressed, estados);
		recoge();
	}

	// Sigue tras los cortes hasta FIN o RAMPA. MATAR es PlayerHealth.kill.
	Corte atiende(Corte r, bool en_aire) {
		recoge();
		while (r == Corte::MATAR) {
			estado::salud_mata(t.mapa, c, a, s.salud, s.super, datos_salud(), estados);
			recoge();
			refresca();
			r = tick_sigue(quien, t, tr, en_aire);
			recoge();
		}
		return r;
	}

	Corte mueve() {
		s.desde_x = c.x_sub;
		s.desde_y = c.y_sub;
		if (a.tabla) {
			estado::tabla_conduce(c);
		}
		refresca();
		if (!c.grounded) {
			return atiende(tick_aire(quien, t, tr), true);
		}
		return atiende(c.rolling ? tick_rodar(quien, t, tr) : tick_suelo(quien, t, tr), false);
	}

	void despues_de_mover(bool en_rampa) {
		if (!en_rampa) {
			centro_fuera(t.mapa, c, s.desde_x, s.desde_y);
		}
		refresca();
		quien.rebote_despues(t);
		quien.velocidad_despues(t);
		recoge();
	}

	void equilibra() {
		c.drowning = s.agua.drowning;
		equilibrio(t.mapa, c);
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

	// Obj01_Display, Sonic_RecordPos, Sonic_Water, Obj0A y el equilibrio.
	void cierra() {
		s.blink_time = (s.salud.dead || s.salud.hurt) ? 0 : s.salud.invulnerable_time;
		estado::salud_temporizadores(s.salud);
		estado::super_gasta(s.super, s.salud.rings, estados);
		recoge();
		registra();
		estado::agua_actualiza(c, s.agua, s.salud, w.hay_agua, w.nivel_agua, estados);
		recoge();
		if (s.breathing_ticks > 0) {
			const bool corta = s.salud.dead || s.salud.hurt || s.agua.drowning || s.hielo.frozen || !s.agua.underwater;
			s.breathing_ticks = corta ? 0 : s.breathing_ticks - 1;
		}
		estado::agua_cuenta_aire(c, s.agua, s.salud, estados);
		recoge();
		if (c.grounded) {
			c.spring_launched = false;
		}
		if (!c.grounded || c.rolling || c.spindash || c.gsp == 0) {
			c.skidding = false;
		}
		equilibra();
	}

	void entero(Entrar entrar) {
		if (entrar == Entrar::INICIO) {
			cancela_perdidos();
			if (s.salud.dead || s.salud.hurt) {
				rutina();
				return;
			}
			refresca();
			quien.rebote_antes(t);
			recoge();
			boton_super();
			const bool quieto = estado::super_sostiene(s.super, estados);
			recoge();
			if (!s.agua.drowning && !quieto) {
				if (mueve() == Corte::RAMPA) {
					out.corte = Salir::RAMPA;
					return;
				}
				despues_de_mover(false);
			}
		} else {
			refresca();
			if (entrar == Entrar::SIN_RAMPA) {
				const Corte r = tick_sigue(quien, t, tr, false);
				if (atiende(r, false) == Corte::RAMPA) {
					out.corte = Salir::RAMPA;
					return;
				}
			}
			despues_de_mover(entrar == Entrar::EN_RAMPA);
		}
		cierra();
	}
};

} // namespace

Vuelta paso_jugador(Personaje &quien, const Mapa &mapa, Cuerpo &c, const Entrada &e, Ajustes a, Datos d,
		Estado &s, const Mundo &w, Tramo &tr, Entrar entrar) {
	Paso paso(quien, mapa, c, e, a, d, s, w, tr);
	paso.entero(entrar);
	return paso.out;
}

} // namespace cosmic
