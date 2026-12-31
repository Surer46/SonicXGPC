// Los ganchos del tick donde interviene el personaje (character_moves.gd). La base
// no añade habilidades; cada personaje es una subclase con su propio estado.
#pragma once
#include <cstdint>
#include "avisos.h"
#include "cuerpo.h"
#include "entrada.h"
#include "jugador_terreno.h"
#include "movimiento_aire.h"
#include "terreno.h"

namespace cosmic {

// PlayerHealth.SHIELD_*.
enum class Escudo : int64_t { NINGUNO, NORMAL, FUEGO, RAYO, AGUA };

// CharacterMoves.Pose.
enum class Pose : int32_t { NADA, PARED, PEELOUT, VUELO, VUELO_CANSADO, NADO, NADO_CANSADO, PLANEO, CAIDA_PLANEO,
		DESLIZA, CAE_DE_PIE, SE_LEVANTA, AGARRADO, SUBE, BAJA, BORDE };

// CharacterMoves.SwapUse.
enum class UsoCambio : int32_t { NINGUNO, CANCELA_VUELO };

// Lo del jugador y de los objetos que leen las habilidades y no está en Cuerpo
// ni en Ajustes. Quien llama lo rellena antes de cada llamada.
struct Datos {
	bool muerto = false; // dead
	bool herido = false; // hurt
	bool invencible = false; // invincible
	bool colgado = false; // is_hanging()
	bool en_rampa = false; // ramp != null
	bool es_knuckles = false; // KnuxRock.is_knuckles(p)
	// wall_edge_query con PlayerTerrain.wall_sensor_rect de cada lado, tomado
	// antes del tick (false sin función).
	bool borde_izquierdo = false;
	bool borde_derecho = false;
	Escudo escudo = Escudo::NINGUNO; // shield
	int64_t camara_arriba = 0; // camera_top
	int64_t tick = 0; // frame_count
};

// Sonido del agarre a la pared (CLIMB_GRAB_SOUND): el siguiente al último de
// Aviso.
inline constexpr Aviso SUENA_AGARRE = static_cast<Aviso>(static_cast<int32_t>(Aviso::SUELTA_OBJETO) + 1);

// Los ajustes del camino completo: la caja de una habilidad la restaura su
// al_aterrizar, no el atajo del núcleo que usan los cortes.
inline Ajustes sin_atajo(const Ajustes &a) {
	Ajustes r = a;
	r.caja_al_aterrizar = false;
	return r;
}

struct Turno {
	const Mapa &mapa;
	Cuerpo &c;
	const Entrada &e;
	const Ajustes &a;
	const Datos &d;
	Avisos &v;
};

class Personaje {
public:
	virtual ~Personaje() = default;

	// ground_action. SIGUE: no se queda con el tick. FIN o MATAR: sí (tras MATAR,
	// tick_sigue).
	virtual Corte accion_suelo(Turno &, Tramo &) { return Corte::SIGUE; }
	virtual InicioAire empieza_aire(Turno &) { return InicioAire::SIGUE; } // air_begin
	// air_begin parado en un MATAR: tras matar, sigue_inicio lo termina.
	virtual bool inicio_cortado() const { return false; }
	virtual void sigue_inicio(Turno &) {}
	virtual void accion_aire(Turno &) {} // air_action
	virtual void cambio_aire(Turno &) {} // swap_action
	virtual void al_aterrizar(Turno &) {} // land
	virtual void rebote_antes(Turno &) {} // rebound_before_move
	virtual void rebote_despues(Turno &) {} // rebound_after_move
	virtual void velocidad_despues(Turno &) {} // speed_after_move
	virtual void cancela_perdidos(Turno &) {} // cancel_lost_states
	virtual void corta_carga() {} // cancel_charge
	virtual void cancela(Turno &) {} // cancel
	virtual void cambia_escudo(Turno &t) { cancela(t); } // shield_changed
	virtual void reinicia(Turno &) {} // reset

	virtual Escudo escudo_en_curso_de() const { return Escudo::NINGUNO; }
	// shield_move(): PlayerShieldMoves.Move.
	virtual int64_t movimiento_escudo() const { return 0; }
	virtual bool impulsando(const Turno &) const { return false; } // is_boosting
	// hits_from_below, con el centro del enemigo en (x, y).
	virtual bool golpea_desde_abajo(const Turno &, int64_t, int64_t) const { return false; }
	virtual bool rompe_monitores() const { return false; } // breaks_monitors
	virtual Pose pose(const Turno &) const { return Pose::NADA; }
	virtual int64_t angulo_planeo() const { return 0; } // glide_angle
	virtual bool sube(const Turno &) const { return false; } // rising
	virtual int64_t cuadro_pose() const { return 0; } // pose_frame
	virtual Punto desfase_pose() const { return {}; } // pose_offset
	virtual int64_t ticks_pose() const { return 0; } // pose_ticks
	virtual int64_t lado_pared() const { return 0; } // wall_side
	virtual int64_t hueco_pared() const { return 0; } // wall_gap
	virtual bool usa_cambio() const { return false; } // has_swap_use
	virtual UsoCambio uso_cambio() const { return UsoCambio::NINGUNO; } // swap_use
};

// Pasa al turno los avisos de una función del núcleo, atendiendo en su sitio los
// que son del personaje (ATERRIZA y CANCELA_CARGA).
inline void reparte(Personaje &quien, Turno &t, const Avisos &propios) {
	for (std::size_t i = 0; i < propios.cuantos; i++) {
		if (propios.lista[i] == Aviso::ATERRIZA) {
			quien.al_aterrizar(t);
		} else if (propios.lista[i] == Aviso::CANCELA_CARGA) {
			quien.corta_carga();
		} else {
			t.v.anota(propios.lista[i], propios.izquierda[i]);
		}
	}
}

} // namespace cosmic
