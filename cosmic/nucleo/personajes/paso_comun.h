// Lo que comparten el tick (paso.cpp) y las órdenes (orden.cpp): el jugador en
// curso, los ganchos de sus avisos y la lista de sucesos. Privado de esos dos.
#pragma once
#include "personajes/paso.h"

namespace cosmic::interno {

using estado::AvisoEstado;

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
			case AvisoEstado::PIERDE_ANILLOS:
				// Los anillos saltan desde donde está ahora, antes de posarse.
				recoge();
				return;
			case AvisoEstado::REINICIA_TABLA: estado::tabla_reinicia(s.tabla); return;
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
		d.colgado = s.barra.colgado();
		d.en_rampa = s.rampa.indice != -1;
		a.bajo_agua = s.agua.underwater;
		a.zapatillas = s.salud.speed_shoes;
		a.super_activo = s.super.active;
		a.pluma = s.salud.feather;
		a.tabla = s.tabla.riding;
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

	estado::DatosSalud datos_salud() const {
		return { w.presentando, s.agua.drowning, w.death_view_bottom };
	}
};

} // namespace cosmic::interno
