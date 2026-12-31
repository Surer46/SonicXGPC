// Cambiadores de capa propios del mapa (PlayerTerrain.layer_switchers).
#pragma once
#include <cstdint>
#include <vector>
#include "cuerpo.h"

namespace cosmic::estado {

// LevelCollisionMap.SwitcherKind.
enum class TipoCambiador : int32_t { A_A, A_B, ALTERNA };

struct Cambiador {
	int64_t x = 0;
	int64_t y = 0;
	int64_t ancho = 0;
	int64_t alto = 0;
	TipoCambiador tipo = TipoCambiador::A_A;
};

// dentro: 1 por cambiador si el centro estaba dentro el frame anterior.
void cambia_capa(Cuerpo &c, const std::vector<Cambiador> &lista, std::vector<uint8_t> &dentro);

} // namespace cosmic::estado
