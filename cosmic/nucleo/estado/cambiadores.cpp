#include "estado/cambiadores.h"

namespace cosmic::estado {

void cambia_capa(Cuerpo &c, const std::vector<Cambiador> &lista, std::vector<uint8_t> &dentro) {
	// LevelCollisionMap.Layer.
	constexpr int64_t CAPA_A = 0;
	constexpr int64_t CAPA_B = 1;
	if (dentro.size() != lista.size()) {
		dentro.assign(lista.size(), 0);
	}
	const int64_t px = c.pixel_x();
	const int64_t py = c.pixel_y();
	for (std::size_t i = 0; i < lista.size(); i++) {
		const Cambiador &r = lista[i];
		const bool esta = px >= r.x && px < r.x + r.ancho && py >= r.y && py < r.y + r.alto;
		if (esta) {
			if (r.tipo == TipoCambiador::A_A) {
				c.capa = CAPA_A;
			} else if (r.tipo == TipoCambiador::A_B) {
				c.capa = CAPA_B;
			} else if (dentro[i] == 0) {
				c.capa = c.capa == CAPA_A ? CAPA_B : CAPA_A;
			}
		}
		dentro[i] = esta ? 1 : 0;
	}
}

} // namespace cosmic::estado
