// Registro del jugador: el tick entero (personajes/paso.h) en un solo cruce
// (CosmicPlayer), con Sonic, Tails o Knuckles. Sin cálculo. Lo incluye
// registro.cpp después del registro del terreno, del que usa el empaquetado.
#pragma once
#include "personajes/elenco.h"
#include "personajes/paso.h"
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

namespace {

// Lo de cualquier personaje que no está en el cuerpo ni en los ajustes. El mismo
// orden que Field en port/engine/simulation/player/moves/cosmic_tick.gd. Hasta
// TOTAL_ESTADO va y vuelve; el resto solo se lee. Detrás va el bloque propio del
// personaje (CampoSonic, CampoTails o CampoKnuckles).
enum CampoJugador : int64_t {
	HERIDO = 0,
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
	RAMPA, // índice en las piezas del nivel; -1 ninguna, -2 una que no está
	RAMPA_POS,
	COLGADO,
	TABLA_MONTADA,
	TABLA_CAIDO,
	TABLA_SOLTADA,
	TABLA_TRUCO,
	TOTAL_ESTADO,
	QUIEN = TOTAL_ESTADO, // cosmic::Quien
	PRESENTANDO,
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
	CAMARA_ARRIBA,
	TICK,
	RAMPAS_PROPIAS, // la consulta de entrada es la de las piezas del terreno
	TOTAL_JUGADOR
};

// Bloque de Sonic (cosmic_sonic.gd). Hasta TOTAL_ESTADO_SONIC va y vuelve.
enum CampoSonic : int64_t {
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
	TOTAL_ESTADO_SONIC,
	BORDE_IZQUIERDO_CAMARA = TOTAL_ESTADO_SONIC,
	BORDE_DERECHO_CAMARA,
	TOTAL_SONIC
};

// Bloque de Tails (cosmic_tails.gd): todo va y vuelve.
enum CampoTails : int64_t {
	VUELO_ACTIVO = 0,
	VUELO_TICKS,
	VUELO_ALETEO,
	VUELO_LANZADO,
	VUELO_MUESTRA,
	TOTAL_TAILS
};

// Bloque de Knuckles (cosmic_knuckles.gd): todo va y vuelve.
enum CampoKnuckles : int64_t {
	PLANEO_ESTADO = 0,
	PLANEO_GIRO,
	PLANEO_RECUPERA,
	TREPA_ESTADO,
	TREPA_LADO,
	TREPA_CUADRO,
	TREPA_SENTIDO,
	TREPA_PASO_BORDE,
	TREPA_X_AGARRE,
	TREPA_RELOJ_CUADRO,
	TREPA_TICKS_BORDE,
	TREPA_ARREGLO_BORDE,
	TOTAL_KNUCKLES
};

// Cada suceso: código, valor, x_sub, y_sub, izquierda.
constexpr int64_t CAMPOS_SUCESO = 5;

void lee_comun(const int64_t *p, cosmic::Estado &s, cosmic::Mundo &w, cosmic::Datos &d) {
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
	s.rampa.indice = static_cast<int32_t>(p[RAMPA]);
	s.rampa.pos = p[RAMPA_POS];
	s.barra.bar_id = p[COLGADO] != 0 ? 0 : -1;
	s.tabla.riding = p[TABLA_MONTADA] != 0;
	s.tabla.fell = p[TABLA_CAIDO] != 0;
	s.tabla.dropped = p[TABLA_SOLTADA] != 0;
	s.tabla.trick_ticks = p[TABLA_TRUCO];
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
	d.camara_arriba = p[CAMARA_ARRIBA];
	d.tick = p[TICK];
}

void escribe_comun(const cosmic::Estado &s, int64_t *p) {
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
	p[RAMPA] = s.rampa.indice;
	p[RAMPA_POS] = s.rampa.pos;
	p[COLGADO] = s.barra.colgado() ? 1 : 0;
	p[TABLA_MONTADA] = s.tabla.riding ? 1 : 0;
	p[TABLA_CAIDO] = s.tabla.fell ? 1 : 0;
	p[TABLA_SOLTADA] = s.tabla.dropped ? 1 : 0;
	p[TABLA_TRUCO] = s.tabla.trick_ticks;
}

void lee_propio(const int64_t *p, cosmic::Sonic &q, cosmic::Datos &d) {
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
	d.borde_izquierdo = p[BORDE_IZQUIERDO_CAMARA] != 0;
	d.borde_derecho = p[BORDE_DERECHO_CAMARA] != 0;
}

void escribe_propio(const cosmic::Sonic &q, int64_t *p) {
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
}

void lee_propio(const int64_t *p, cosmic::Tails &q, cosmic::Datos &) {
	q.vuelo.activo = p[VUELO_ACTIVO] != 0;
	q.vuelo.ticks = p[VUELO_TICKS];
	q.vuelo.aleteo = p[VUELO_ALETEO];
	q.vuelo.lanzado = p[VUELO_LANZADO] != 0;
	q.vuelo.muestra = static_cast<cosmic::Vuelo::Muestra>(p[VUELO_MUESTRA]);
}

void escribe_propio(const cosmic::Tails &q, int64_t *p) {
	p[VUELO_ACTIVO] = q.vuelo.activo ? 1 : 0;
	p[VUELO_TICKS] = q.vuelo.ticks;
	p[VUELO_ALETEO] = q.vuelo.aleteo;
	p[VUELO_LANZADO] = q.vuelo.lanzado ? 1 : 0;
	p[VUELO_MUESTRA] = static_cast<int64_t>(q.vuelo.muestra);
}

void lee_propio(const int64_t *p, cosmic::Knuckles &q, cosmic::Datos &d) {
	q.planeo.estado = static_cast<cosmic::Planeo::Estado>(p[PLANEO_ESTADO]);
	q.planeo.giro = p[PLANEO_GIRO];
	q.planeo.recupera = static_cast<cosmic::Pose>(p[PLANEO_RECUPERA]);
	q.pared.estado = static_cast<cosmic::Escalada::Estado>(p[TREPA_ESTADO]);
	q.pared.lado = p[TREPA_LADO];
	q.pared.cuadro = p[TREPA_CUADRO];
	q.pared.sentido = p[TREPA_SENTIDO];
	q.pared.paso_borde = p[TREPA_PASO_BORDE];
	q.pared.x_agarre = p[TREPA_X_AGARRE];
	q.pared.reloj_cuadro = p[TREPA_RELOJ_CUADRO];
	q.pared.ticks_borde = p[TREPA_TICKS_BORDE];
	q.pared.arreglo_borde = p[TREPA_ARREGLO_BORDE];
	d.es_knuckles = true;
}

void escribe_propio(const cosmic::Knuckles &q, int64_t *p) {
	p[PLANEO_ESTADO] = static_cast<int64_t>(q.planeo.estado);
	p[PLANEO_GIRO] = q.planeo.giro;
	p[PLANEO_RECUPERA] = static_cast<int64_t>(q.planeo.recupera);
	p[TREPA_ESTADO] = static_cast<int64_t>(q.pared.estado);
	p[TREPA_LADO] = q.pared.lado;
	p[TREPA_CUADRO] = q.pared.cuadro;
	p[TREPA_SENTIDO] = q.pared.sentido;
	p[TREPA_PASO_BORDE] = q.pared.paso_borde;
	p[TREPA_X_AGARRE] = q.pared.x_agarre;
	p[TREPA_RELOJ_CUADRO] = q.pared.reloj_cuadro;
	p[TREPA_TICKS_BORDE] = q.pared.ticks_borde;
	p[TREPA_ARREGLO_BORDE] = q.pared.arreglo_borde;
}

// Lo que se le pide al jugador: el tick (entrar, tramo, dentro) o una Orden.
struct Peticion {
	bool es_orden = false;
	cosmic::Orden orden = cosmic::Orden::HIERE;
	int64_t p = 0;
	int64_t q = 0;
	int64_t entrar = 0;
	PackedInt64Array tramo;
	PackedByteArray dentro; // vacío: no usa los cambiadores del mapa
};

} // namespace

class CosmicPlayer : public RefCounted {
	GDCLASS(CosmicPlayer, RefCounted)

	// CLIMB_LEDGE_STEPS, que llega una vez desde GDScript.
	std::vector<cosmic::Punto> pasos_borde;

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("pon_pasos_borde", "pares"), &CosmicPlayer::pon_pasos_borde);
		ClassDB::bind_method(D_METHOD("da_pasos_borde"), &CosmicPlayer::da_pasos_borde);
		ClassDB::bind_method(D_METHOD("paso", "terreno", "cuerpo", "jugador", "entrada", "ajustes", "entrar", "tramo", "dentro"),
				&CosmicPlayer::paso);
		ClassDB::bind_method(D_METHOD("orden", "terreno", "cuerpo", "jugador", "entrada", "ajustes", "cual", "p", "q"),
				&CosmicPlayer::orden);
		ClassDB::bind_static_method("CosmicPlayer", D_METHOD("traccion", "gsp", "angulo"),
				&CosmicPlayer::traccion);
		ClassDB::bind_static_method("CosmicPlayer", D_METHOD("sitio_pared", "terreno", "x_sub", "y_sub", "capa", "angulo", "dir"),
				&CosmicPlayer::sitio_pared);
		ClassDB::bind_static_method("CosmicPlayer", D_METHOD("puede_herir", "banderas", "tiempo_invulnerable"),
				&CosmicPlayer::puede_herir);
		ClassDB::bind_static_method("CosmicPlayer", D_METHOD("puede_respirar", "banderas", "escudo"),
				&CosmicPlayer::puede_respirar);
	}

public:
	// Cruces ligeros: solo los enteros que lee cada función existente del núcleo.
	static Vector2i traccion(int64_t gsp, int64_t angulo) {
		cosmic::Cuerpo c;
		c.gsp = gsp;
		c.ground_angle = angulo;
		cosmic::traccion(c);
		return Vector2i(static_cast<int32_t>(c.xsp), static_cast<int32_t>(c.ysp));
	}

	static int64_t sitio_pared(const Ref<CosmicTerrain> &terreno, int64_t x_sub, int64_t y_sub,
			int64_t capa, int64_t angulo, int64_t dir) {
		if (terreno.is_null()) {
			return 0;
		}
		cosmic::Cuerpo c;
		c.x_sub = x_sub;
		c.y_sub = y_sub;
		c.capa = capa;
		c.ground_angle = angulo;
		return cosmic::sitio_pared(terreno->datos(), c, dir);
	}

	// banderas: bit 0 hurt, 1 dead, 2 invincible, 3 super_active, 4 presentando.
	static bool puede_herir(int64_t banderas, int64_t tiempo_invulnerable) {
		cosmic::estado::EstadoSalud s;
		cosmic::estado::EstadoSuper sp;
		s.hurt = (banderas & 1) != 0;
		s.dead = (banderas & 2) != 0;
		s.invincible = (banderas & 4) != 0;
		sp.active = (banderas & 8) != 0;
		s.invulnerable_time = tiempo_invulnerable;
		const bool presentando = (banderas & 16) != 0;
		return cosmic::estado::salud_puede_herir(s, sp, presentando);
	}

	// banderas: bit 0 dead, 1 drowning, 2 hurt, 3 frozen.
	static bool puede_respirar(int64_t banderas, int64_t escudo) {
		cosmic::estado::EstadoSalud s;
		cosmic::estado::EstadoAgua ag;
		cosmic::estado::EstadoHielo h;
		s.dead = (banderas & 1) != 0;
		ag.drowning = (banderas & 2) != 0;
		s.hurt = (banderas & 4) != 0;
		h.frozen = (banderas & 8) != 0;
		s.shield = escudo;
		return cosmic::estado::agua_puede_respirar(ag, s, h);
	}
	// pares: x, y de cada paso de la subida al borde.
	void pon_pasos_borde(const PackedInt64Array &pares) {
		pasos_borde.clear();
		for (int64_t i = 0; i + 1 < pares.size(); i += 2) {
			pasos_borde.push_back({ pares[i], pares[i + 1] });
		}
	}

	PackedInt64Array da_pasos_borde() const {
		PackedInt64Array pares;
		for (const cosmic::Punto &p : pasos_borde) {
			pares.push_back(p.x);
			pares.push_back(p.y);
		}
		return pares;
	}

	// jugador: el bloque común (TOTAL_JUGADOR) y detrás el del personaje de
	// jugador[QUIEN]. tramo: vacío al empezar el tick; tras el corte RAMPA, la
	// vuelta anterior. dentro: el estado de los cambiadores del mapa, vacío si no
	// los usa. Devuelve la vuelta de un movimiento y detrás: el bloque del jugador
	// entero, registra, x, y, cuántos sucesos, los sucesos y lo que queda de
	// dentro. Vacío si las medidas no cuadran.
	PackedInt64Array paso(const Ref<CosmicTerrain> &terreno, const PackedInt64Array &cuerpo, const PackedInt64Array &jugador,
			int64_t entrada, const PackedInt64Array &ajustes, int64_t entrar, const PackedInt64Array &tramo,
			const PackedByteArray &dentro) {
		Peticion pide;
		pide.entrar = entrar;
		pide.tramo = tramo;
		pide.dentro = dentro;
		return con_personaje(terreno, cuerpo, jugador, entrada, ajustes, pide);
	}

	// Como paso, con una función suelta (cosmic::Orden). En la vuelta, donde el
	// tick deja el corte va el resultado.
	PackedInt64Array orden(const Ref<CosmicTerrain> &terreno, const PackedInt64Array &cuerpo, const PackedInt64Array &jugador,
			int64_t entrada, const PackedInt64Array &ajustes, int64_t cual, int64_t p, int64_t q) {
		Peticion pide;
		pide.es_orden = true;
		pide.orden = static_cast<cosmic::Orden>(cual);
		pide.p = p;
		pide.q = q;
		return con_personaje(terreno, cuerpo, jugador, entrada, ajustes, pide);
	}

private:
	PackedInt64Array con_personaje(const Ref<CosmicTerrain> &terreno, const PackedInt64Array &cuerpo,
			const PackedInt64Array &jugador, int64_t entrada, const PackedInt64Array &ajustes, const Peticion &pide) {
		if (terreno.is_null() || mal_medidas(cuerpo, ajustes) || jugador.size() < TOTAL_JUGADOR) {
			return PackedInt64Array();
		}
		const cosmic::Quien cual = static_cast<cosmic::Quien>(jugador[QUIEN]);
		if (cual == cosmic::Quien::TAILS) {
			cosmic::Tails tails;
			return corre(tails, TOTAL_TAILS, *terreno.ptr(), cuerpo, jugador, entrada, ajustes, pide);
		}
		if (cual == cosmic::Quien::KNUCKLES) {
			cosmic::Knuckles knuckles;
			// Prestados: sin copiar la lista en cada tick.
			knuckles.pared.pasos_borde.swap(pasos_borde);
			PackedInt64Array salida = corre(knuckles, TOTAL_KNUCKLES, *terreno.ptr(), cuerpo, jugador, entrada, ajustes, pide);
			knuckles.pared.pasos_borde.swap(pasos_borde);
			return salida;
		}
		cosmic::Sonic sonic;
		return corre(sonic, TOTAL_SONIC, *terreno.ptr(), cuerpo, jugador, entrada, ajustes, pide);
	}

	template <class Q>
	static PackedInt64Array corre(Q &quien, int64_t propios, const CosmicTerrain &terreno, const PackedInt64Array &cuerpo,
			const PackedInt64Array &jugador, int64_t entrada, const PackedInt64Array &ajustes, const Peticion &pide) {
		const int64_t bloque = TOTAL_JUGADOR + propios;
		if (jugador.size() != bloque) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(cuerpo);
		cosmic::Estado s;
		cosmic::Mundo w;
		cosmic::Datos d;
		lee_comun(jugador.ptr(), s, w, d);
		lee_propio(jugador.ptr() + TOTAL_JUGADOR, quien, d);
		if (jugador[RAMPAS_PROPIAS] != 0) {
			w.rampas = &terreno.rampas();
		}
		std::vector<uint8_t> dentro(pide.dentro.ptr(), pide.dentro.ptr() + pide.dentro.size());
		if (!dentro.empty()) {
			w.cambiadores = &terreno.cambiadores();
			w.dentro = &dentro;
		}
		cosmic::Tramo t = pide.tramo.size() >= TOTAL_VUELTA ? lee_tramo(pide.tramo) : cosmic::Tramo();
		cosmic::Vuelta r;
		if (pide.es_orden) {
			r = cosmic::orden_jugador(quien, terreno.datos(), c, lee_entrada(entrada), lee_ajustes(ajustes), d, s, w,
					pide.orden, pide.p, pide.q);
		} else {
			r = cosmic::paso_jugador(quien, terreno.datos(), c, lee_entrada(entrada), lee_ajustes(ajustes), d, s, w, t,
					static_cast<cosmic::Entrar>(pide.entrar));
		}
		PackedInt64Array salida = vuelta(c, pide.es_orden ? r.resultado : static_cast<int64_t>(r.corte), cosmic::Avisos(), t);
		const int64_t sucesos = static_cast<int64_t>(r.sucesos.size());
		salida.resize(TOTAL_VUELTA + bloque + 4 + sucesos * CAMPOS_SUCESO + static_cast<int64_t>(dentro.size()));
		int64_t *p = salida.ptrw() + TOTAL_VUELTA;
		escribe_comun(s, p);
		escribe_propio(quien, p + TOTAL_JUGADOR);
		p += bloque;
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
		for (const uint8_t esta : dentro) {
			*p++ = esta;
		}
		return salida;
	}
};
