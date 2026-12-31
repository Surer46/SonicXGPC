// Cómo habla el núcleo con quien lo llama: avisos (cosas de fuera que no cambian
// la física, anotadas en orden) y cortes (cosas que sí pueden cambiarla y hay
// que ejecutar antes de seguir).
#pragma once
#include <array>
#include <cstddef>
#include <cstdint>

namespace cosmic {

// Quien llama los ejecuta en este orden cuando vuelve la llamada y ANTES de
// atender el corte.
enum class Aviso : int32_t {
	SUENA_SKID, // sound_requested(SampleNames.SKID)
	SUENA_JUMP,
	SUENA_SPIN,
	PARA_SPIN, // sound_stopped(SampleNames.SPIN)
	SUENA_SPINDASH,
	PARA_SPINDASH,
	SUENA_SPINDASH_RELEASE,
	SUENA_DASH,
	CANCELA_CARGA, // character.cancel_charge()
	ATERRIZA, // character.land(p)
	MIRADA_RESET, // PlayerLook.reset_scr(p)
	MIRADA_VUELVE, // PlayerLook.reset_scr_part2(p)
	MIRADA_MIRA, // PlayerLook.lookup(p, input)
	// De aquí en adelante, los de las habilidades (personajes/): solo salen del
	// tick completo y de los ganchos, no de los cortes que usa el juego.
	SUENA_PEELOUT, // sound_requested(PEELOUT_CHARGE_SOUND)
	PARA_PEELOUT, // sound_stopped(PEELOUT_CHARGE_SOUND)
	SUENA_PARED, // WALLJUMP_STICK_SOUND
	SUENA_VUELO, // TailsFlight.SOUND_FLY
	PARA_VUELO,
	SUENA_CANSADO, // TailsFlight.SOUND_TIRED
	PARA_CANSADO,
	SUENA_ESCUDO_FUEGO, // SampleNames.SHIELD_FIRE_DASH
	SUENA_ESCUDO_RAYO,
	SUENA_ESCUDO_BURBUJA,
	// Efectos (effect_requested): miran hacia Avisos::izquierda.
	EFECTO_ESTALLIDO, // PEELOUT_BOOM_EFFECT, sin desfase
	EFECTO_POLVO, // PEELOUT_DUST_EFFECT, desfase (0, PEELOUT_DUST_OFFSET_Y)
	EFECTO_ESTRELLA, // CHAOS_DASH_STAR_EFFECT
	EFECTO_FUEGO, // PlayerShieldMoves.FIRE_EFFECT
	EFECTO_RAYO,
	EFECTO_BURBUJA,
	// Cosas del jugador que el núcleo no tiene.
	REINICIA_RASTRO, // pos_record lleno con EstadoEscudo::rastro_*, índice 0.
			// NO toca horiz_scroll_delay: el núcleo ya lo dejó como queda.
	SUELTA_OBJETO, // standing_on = null
	SUENA_AGARRE, // sonido del agarre a la pared (CLIMB_GRAB_SOUND)
};

struct Avisos {
	std::array<Aviso, 16> lista{};
	std::array<bool, 16> izquierda{}; // hacia dónde mira cada efecto
	// Posición (subpíxeles) al anotar cada aviso, si hay origen.
	std::array<int64_t, 16> x{};
	std::array<int64_t, 16> y{};
	const int64_t *origen_x = nullptr;
	const int64_t *origen_y = nullptr;
	std::size_t cuantos = 0;
	bool desbordado = false; // algo no cupo: CTest lo prohíbe

	void anota(Aviso a, bool mira_izquierda = false) {
		if (cuantos < lista.size()) {
			izquierda[cuantos] = mira_izquierda;
			x[cuantos] = origen_x != nullptr ? *origen_x : 0;
			y[cuantos] = origen_y != nullptr ? *origen_y : 0;
			lista[cuantos++] = a;
		} else {
			desbordado = true;
		}
	}
	void limpia() { cuantos = 0; }
	// Player._restart_sound.
	void reinicia(Aviso para, Aviso suena) {
		anota(para);
		anota(suena);
	}
};

enum class Corte : int32_t {
	SIGUE, // solo dentro del núcleo: la función no se quedó con el tick
	FIN, // el movimiento del tick ha terminado
	MATAR, // PlayerHealth.kill(p); después, *_sigue
	RAMPA, // PlayerRamps.try_ramp(p); solo si devuelve false, suelo_sigue
	ACCION, // character.air_action(p, input); después, aire_sigue
};

// Lo que una función cortada necesita para seguir. Quien llama lo guarda sin
// tocarlo entre una parte y otra.
struct Tramo {
	enum class Fase : int32_t { NADA, MOVER, ASENTAR, SPINDASH, ACCION, CAER };
	Fase fase = Fase::NADA;
	int64_t x0 = 0;
	int64_t y0 = 0;
	int64_t angulo0 = 0;
	int64_t hundido0 = 0;
	int64_t dx = 0;
	int64_t dy = 0;
	bool tope_rodar = false; // cap_roll_xsp
	bool impulsado = false; // AirStep.POWERED
};

} // namespace cosmic
