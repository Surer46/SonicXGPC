// Avisos propios de los módulos de estado (cosmic/nucleo/estado/). Mantiene
// intacto cosmic/nucleo/avisos.h y traduce los avisos de movimiento_* cuando
// hace falta. Quien llama ejecuta los avisos en este orden.
#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
#include "avisos.h"

namespace cosmic::estado {

enum class AvisoEstado : int32_t {
	// Sonidos (sound_requested / sound_stopped).
	SUENA_SKID,
	SUENA_JUMP,
	SUENA_SPIN,
	PARA_SPIN,
	SUENA_SPINDASH,
	PARA_SPINDASH,
	SUENA_SPINDASH_RELEASE,
	SUENA_DASH,
	SUENA_HURT,
	SUENA_HURT_AGUA,
	SUENA_SALPICADURA,
	SUENA_ESCUDO_APAGADO,
	SUENA_AIRE_CAMPANAS,
	SUENA_AHOGO,
	SUENA_RESPIRAR,
	SUENA_TABLA_CAIDA,
	SUENA_BARRA_AGARRE,
	// Efectos y señales sin física.
	EFECTO_ESCUDO_APAGADO, // lleva izquierda
	SALPICADURA_ENTRA, // water_splash(true)
	SALPICADURA_SALE, // water_splash(false)
	AVISO_AIRE, // air_warning()
	CUENTA_AIRE, // air_countdown(valor)
	AHOGADO, // drowned()
	SUPER_INICIO, // transform_started()
	SUPER_FIN, // transform_finished()
	SUPER_REVIERTE, // reverted()
	// Acciones externas sobre el nivel o el personaje.
	PIERDE_ANILLOS, // level.spill_rings(x, y, valor)
	CANCELA_CARGA, // character.cancel_charge()
	CANCELA_PERSONAJE, // character.cancel()
	REINICIA_PERSONAJE, // character.reset(p)
	CANCELA_HABILIDAD_ESCUDO, // p.cancel_shield_move()
	REINICIA_HABILIDADES, // p.reset_abilities()
	SUELTA_OBJETO, // standing_on = null
	ATERRIZA, // character.land(p)
	REINICIA_TABLA, // board.reset()
	CAMBIA_ESCUDO, // character.shield_changed()
};

struct RegistroAviso {
	AvisoEstado tipo = AvisoEstado::SUENA_SKID;
	int64_t valor = 0;
	int64_t x = 0;
	int64_t y = 0;
	bool izquierda = false;
};

// Quien lleva el personaje dentro oye cada aviso en el momento de anotarse, para
// llamar a sus ganchos en el mismo punto que player.gd.
struct Oyente {
	virtual void aviso(AvisoEstado a) = 0;
};

struct AvisosEstado {
	std::array<RegistroAviso, 24> lista{};
	std::size_t cuantos = 0;
	Oyente *oyente = nullptr;
	bool desbordado = false; // algo no cupo: CTest lo prohíbe
	bool desconocido = false; // traduce_avisos recibió un aviso que no sabe pasar

	void anota(AvisoEstado a, int64_t valor = 0, int64_t x = 0, int64_t y = 0, bool izquierda = false) {
		if (cuantos < lista.size()) {
			lista[cuantos++] = RegistroAviso{ a, valor, x, y, izquierda };
		} else {
			desbordado = true;
		}
		if (oyente != nullptr) {
			oyente->aviso(a);
		}
	}

	void limpia() { cuantos = 0; }
};

struct Mirada;
void mirada_reset(Mirada &m);
void mirada_vuelve(Mirada &m);

// Pasa los avisos de movimiento_* a AvisosEstado. Los de mirada se aplican
// directamente a m si no es nulo.
inline void traduce_avisos(const Avisos &de, AvisosEstado &a, Mirada *m = nullptr) {
	for (std::size_t i = 0; i < de.cuantos; i++) {
		switch (de.lista[i]) {
			case Aviso::SUENA_SKID: a.anota(AvisoEstado::SUENA_SKID); break;
			case Aviso::SUENA_JUMP: a.anota(AvisoEstado::SUENA_JUMP); break;
			case Aviso::SUENA_SPIN: a.anota(AvisoEstado::SUENA_SPIN); break;
			case Aviso::PARA_SPIN: a.anota(AvisoEstado::PARA_SPIN); break;
			case Aviso::SUENA_SPINDASH: a.anota(AvisoEstado::SUENA_SPINDASH); break;
			case Aviso::PARA_SPINDASH: a.anota(AvisoEstado::PARA_SPINDASH); break;
			case Aviso::SUENA_SPINDASH_RELEASE: a.anota(AvisoEstado::SUENA_SPINDASH_RELEASE); break;
			case Aviso::SUENA_DASH: a.anota(AvisoEstado::SUENA_DASH); break;
			case Aviso::CANCELA_CARGA: a.anota(AvisoEstado::CANCELA_CARGA); break;
			case Aviso::ATERRIZA: a.anota(AvisoEstado::ATERRIZA); break;
			case Aviso::MIRADA_RESET:
				if (m != nullptr) {
					mirada_reset(*m);
				}
				break;
			case Aviso::MIRADA_VUELVE:
				if (m != nullptr) {
					mirada_vuelve(*m);
				}
				break;
			case Aviso::SUELTA_OBJETO: a.anota(AvisoEstado::SUELTA_OBJETO); break;
			case Aviso::MIRADA_MIRA: break; // necesita la entrada: no sale de estos caminos
			default: a.desconocido = true; break;
		}
	}
}

} // namespace cosmic::estado
