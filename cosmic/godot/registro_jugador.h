// Registro del jugador: el tick entero de Sonic (personajes/paso.h) en un solo
// cruce (CosmicPlayer). Sin cálculo. Lo incluye registro.cpp después del
// registro del terreno, del que usa el empaquetado.
#pragma once
#include "personajes/paso.h"
#include "personajes/sonic.h"
#include <godot_cpp/classes/ref.hpp>

namespace {

// Lo que no está en el cuerpo ni en los ajustes. El mismo orden que Field en
// port/engine/simulation/player/moves/cosmic_sonic.gd. Hasta TOTAL_ESTADO va y
// vuelve; el resto solo se lee.
enum CampoJugador : int64_t {
	PEEL_ACTIVO = 0,
	PEEL_CONTADOR,
	CHAOS_CONTADOR,
	CHAOS_DISPARADO,
	PARED_PEGADO,
	PARED_CONTADOR,
	PARED_LADO,
	PARED_HUECO,
	ESCUDO_MOVIMIENTO,
	ESCUDO_USADO,
	ESCUDO_REBOTE,
	RASTRO_X,
	RASTRO_Y,
	HERIDO,
	MUERTO,
	FUERA,
	SIN_VIDAS,
	VIDAS,
	CUENTA_REINICIO,
	ANILLOS,
	ESCUDO,
	INVULNERABLE,
	INVENCIBLE,
	TIEMPO_INVENCIBLE,
	ZAPATILLAS_PUESTAS,
	TIEMPO_ZAPATILLAS,
	PLUMA_PUESTA,
	TIEMPO_PLUMA,
	SUPER,
	SUPER_TRANSFORMA,
	SUPER_ANILLO,
	BAJO_EL_AGUA,
	AHOGANDOSE,
	AIRE,
	RELOJ_AIRE,
	RELOJ_NUMERO,
	RELOJ_AHOGO,
	CONGELADO,
	HIELO_RETROCEDE,
	SESGO_CAMARA,
	RETRASO_MIRAR,
	MIRAR_MUEVE,
	GIRA_BARRA,
	ARRASTRADO,
	RESPIRANDO,
	PARPADEO,
	DESDE_X,
	DESDE_Y,
	TOTAL_ESTADO,
	PRESENTANDO = TOTAL_ESTADO,
	BORDE_VISTA,
	SUPER_PERMITIDO,
	CONTROL_QUITADO,
	TICKS_TRANSFORMA,
	BOTON_SUPER,
	HAY_AGUA,
	NIVEL_AGUA,
	HAY_OBJETO,
	OBJETO_X,
	OBJETO_ANCHO,
	BORDE_IZQUIERDO_CAMARA,
	BORDE_DERECHO_CAMARA,
	CAMARA_ARRIBA,
	TICK,
	TOTAL_JUGADOR
};

// Cada suceso: código, valor, x_sub, y_sub, izquierda.
constexpr int64_t CAMPOS_SUCESO = 5;

void lee_jugador(const PackedInt64Array &e, cosmic::Sonic &q, cosmic::Estado &s, cosmic::Mundo &w, cosmic::Datos &d) {
	const int64_t *p = e.ptr();
	q.peelout.activo = p[PEEL_ACTIVO] != 0;
	q.peelout.contador = p[PEEL_CONTADOR];
	q.chaos.contador = p[CHAOS_CONTADOR];
	q.chaos.disparado = p[CHAOS_DISPARADO] != 0;
	q.pared.pegado = p[PARED_PEGADO] != 0;
	q.pared.contador = p[PARED_CONTADOR];
	q.pared.lado = p[PARED_LADO];
	q.pared.hueco = p[PARED_HUECO];
	q.escudos.movimiento = static_cast<cosmic::Escudos::Movimiento>(p[ESCUDO_MOVIMIENTO]);
	q.escudos.usado = p[ESCUDO_USADO] != 0;
	q.escudos.rebote_pendiente = p[ESCUDO_REBOTE] != 0;
	q.escudos.rastro_x = p[RASTRO_X];
	q.escudos.rastro_y = p[RASTRO_Y];
	s.salud.hurt = p[HERIDO] != 0;
	s.salud.dead = p[MUERTO] != 0;
	s.salud.gone = p[FUERA] != 0;
	s.salud.game_over = p[SIN_VIDAS] != 0;
	s.salud.lives = p[VIDAS];
	s.salud.restart_countdown = p[CUENTA_REINICIO];
	s.salud.rings = p[ANILLOS];
	s.salud.shield = p[ESCUDO];
	s.salud.invulnerable_time = p[INVULNERABLE];
	s.salud.invincible = p[INVENCIBLE] != 0;
	s.salud.invincibility_time = p[TIEMPO_INVENCIBLE];
	s.salud.speed_shoes = p[ZAPATILLAS_PUESTAS] != 0;
	s.salud.speedshoes_time = p[TIEMPO_ZAPATILLAS];
	s.salud.feather = p[PLUMA_PUESTA] != 0;
	s.salud.feather_time = p[TIEMPO_PLUMA];
	s.super.active = p[SUPER] != 0;
	s.super.transform_ticks = p[SUPER_TRANSFORMA];
	s.super.ring_ticks = p[SUPER_ANILLO];
	s.agua.underwater = p[BAJO_EL_AGUA] != 0;
	s.agua.drowning = p[AHOGANDOSE] != 0;
	s.agua.air_left = p[AIRE];
	s.agua.air_timer = p[RELOJ_AIRE];
	s.agua.air_number_timer = p[RELOJ_NUMERO];
	s.agua.drown_timer = p[RELOJ_AHOGO];
	s.hielo.frozen = p[CONGELADO] != 0;
	s.hielo.ice_knocked = p[HIELO_RETROCEDE] != 0;
	s.mirada.camera_bias_offset = p[SESGO_CAMARA];
	s.mirada.look_delay_counter = p[RETRASO_MIRAR];
	s.mirada.look_moves_camera = p[MIRAR_MUEVE] != 0;
	s.bar_spin = p[GIRA_BARRA] != 0;
	s.sliding = p[ARRASTRADO] != 0;
	s.breathing_ticks = p[RESPIRANDO];
	s.blink_time = p[PARPADEO];
	s.desde_x = p[DESDE_X];
	s.desde_y = p[DESDE_Y];
	w.presentando = p[PRESENTANDO] != 0;
	w.death_view_bottom = p[BORDE_VISTA];
	w.super_allowed = p[SUPER_PERMITIDO] != 0;
	w.control_locked = p[CONTROL_QUITADO] != 0;
	w.transform_ticks = p[TICKS_TRANSFORMA];
	w.super_pressed = p[BOTON_SUPER] != 0;
	w.hay_agua = p[HAY_AGUA] != 0;
	w.nivel_agua = p[NIVEL_AGUA];
	w.hay_objeto = p[HAY_OBJETO] != 0;
	w.objeto_x = p[OBJETO_X];
	w.objeto_ancho = p[OBJETO_ANCHO];
	d.borde_izquierdo = p[BORDE_IZQUIERDO_CAMARA] != 0;
	d.borde_derecho = p[BORDE_DERECHO_CAMARA] != 0;
	d.camara_arriba = p[CAMARA_ARRIBA];
	d.tick = p[TICK];
}

void escribe_jugador(const cosmic::Sonic &q, const cosmic::Estado &s, int64_t *p) {
	p[PEEL_ACTIVO] = q.peelout.activo ? 1 : 0;
	p[PEEL_CONTADOR] = q.peelout.contador;
	p[CHAOS_CONTADOR] = q.chaos.contador;
	p[CHAOS_DISPARADO] = q.chaos.disparado ? 1 : 0;
	p[PARED_PEGADO] = q.pared.pegado ? 1 : 0;
	p[PARED_CONTADOR] = q.pared.contador;
	p[PARED_LADO] = q.pared.lado;
	p[PARED_HUECO] = q.pared.hueco;
	p[ESCUDO_MOVIMIENTO] = static_cast<int64_t>(q.escudos.movimiento);
	p[ESCUDO_USADO] = q.escudos.usado ? 1 : 0;
	p[ESCUDO_REBOTE] = q.escudos.rebote_pendiente ? 1 : 0;
	p[RASTRO_X] = q.escudos.rastro_x;
	p[RASTRO_Y] = q.escudos.rastro_y;
	p[HERIDO] = s.salud.hurt ? 1 : 0;
	p[MUERTO] = s.salud.dead ? 1 : 0;
	p[FUERA] = s.salud.gone ? 1 : 0;
	p[SIN_VIDAS] = s.salud.game_over ? 1 : 0;
	p[VIDAS] = s.salud.lives;
	p[CUENTA_REINICIO] = s.salud.restart_countdown;
	p[ANILLOS] = s.salud.rings;
	p[ESCUDO] = s.salud.shield;
	p[INVULNERABLE] = s.salud.invulnerable_time;
	p[INVENCIBLE] = s.salud.invincible ? 1 : 0;
	p[TIEMPO_INVENCIBLE] = s.salud.invincibility_time;
	p[ZAPATILLAS_PUESTAS] = s.salud.speed_shoes ? 1 : 0;
	p[TIEMPO_ZAPATILLAS] = s.salud.speedshoes_time;
	p[PLUMA_PUESTA] = s.salud.feather ? 1 : 0;
	p[TIEMPO_PLUMA] = s.salud.feather_time;
	p[SUPER] = s.super.active ? 1 : 0;
	p[SUPER_TRANSFORMA] = s.super.transform_ticks;
	p[SUPER_ANILLO] = s.super.ring_ticks;
	p[BAJO_EL_AGUA] = s.agua.underwater ? 1 : 0;
	p[AHOGANDOSE] = s.agua.drowning ? 1 : 0;
	p[AIRE] = s.agua.air_left;
	p[RELOJ_AIRE] = s.agua.air_timer;
	p[RELOJ_NUMERO] = s.agua.air_number_timer;
	p[RELOJ_AHOGO] = s.agua.drown_timer;
	p[CONGELADO] = s.hielo.frozen ? 1 : 0;
	p[HIELO_RETROCEDE] = s.hielo.ice_knocked ? 1 : 0;
	p[SESGO_CAMARA] = s.mirada.camera_bias_offset;
	p[RETRASO_MIRAR] = s.mirada.look_delay_counter;
	p[MIRAR_MUEVE] = s.mirada.look_moves_camera ? 1 : 0;
	p[GIRA_BARRA] = s.bar_spin ? 1 : 0;
	p[ARRASTRADO] = s.sliding ? 1 : 0;
	p[RESPIRANDO] = s.breathing_ticks;
	p[PARPADEO] = s.blink_time;
	p[DESDE_X] = s.desde_x;
	p[DESDE_Y] = s.desde_y;
}

} // namespace

class CosmicPlayer : public RefCounted {
	GDCLASS(CosmicPlayer, RefCounted)

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("paso_sonic", "terreno", "cuerpo", "jugador", "entrada", "ajustes", "entrar", "tramo"),
				&CosmicPlayer::paso_sonic);
	}

public:
	// tramo: vacío al empezar el tick; tras el corte RAMPA, la vuelta anterior.
	// Devuelve la vuelta de un movimiento y detrás: el bloque del jugador
	// (TOTAL_JUGADOR), registra, x, y, cuántos sucesos y los sucesos.
	PackedInt64Array paso_sonic(const Ref<CosmicTerrain> &terreno, const PackedInt64Array &cuerpo, const PackedInt64Array &jugador,
			int64_t entrada, const PackedInt64Array &ajustes, int64_t entrar, const PackedInt64Array &tramo) const {
		if (terreno.is_null() || mal_medidas(cuerpo, ajustes) || jugador.size() < TOTAL_JUGADOR) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(cuerpo);
		cosmic::Sonic quien;
		cosmic::Estado s;
		cosmic::Mundo w;
		cosmic::Datos d;
		lee_jugador(jugador, quien, s, w, d);
		cosmic::Tramo t = tramo.size() >= TOTAL_VUELTA ? lee_tramo(tramo) : cosmic::Tramo();
		const cosmic::Vuelta r = cosmic::paso_jugador(quien, terreno->datos(), c, lee_entrada(entrada), lee_ajustes(ajustes), d, s, w, t,
				static_cast<cosmic::Entrar>(entrar));
		PackedInt64Array salida = vuelta(c, static_cast<int64_t>(r.corte), cosmic::Avisos(), t);
		const int64_t sucesos = static_cast<int64_t>(r.sucesos.size());
		salida.resize(TOTAL_VUELTA + TOTAL_JUGADOR + 4 + sucesos * CAMPOS_SUCESO);
		int64_t *p = salida.ptrw() + TOTAL_VUELTA;
		escribe_jugador(quien, s, p);
		p += TOTAL_JUGADOR;
		*p++ = r.registra ? 1 : 0;
		*p++ = r.registro_x;
		*p++ = r.registro_y;
		*p++ = sucesos;
		for (const cosmic::Suceso &x : r.sucesos) {
			*p++ = x.codigo;
			*p++ = x.valor;
			*p++ = x.x_sub;
			*p++ = x.y_sub;
			*p++ = x.izquierda ? 1 : 0;
		}
		return salida;
	}
};
