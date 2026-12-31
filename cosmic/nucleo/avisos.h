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
};

struct Avisos {
	std::array<Aviso, 16> lista{};
	std::size_t cuantos = 0;

	// Los de una llamada caben de sobra; lo que no quepa se pierde y CTest falla.
	void anota(Aviso a) {
		if (cuantos < lista.size()) {
			lista[cuantos++] = a;
		}
	}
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
