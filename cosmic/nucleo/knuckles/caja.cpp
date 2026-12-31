#include "knuckles/caja.h"
#include "jugador_terreno.h"
#include "movimiento_aire.h"
#include "sensores.h"

namespace cosmic {
using namespace constantes;

int64_t distancia_techo(const Mapa &mapa, Cuerpo &c) {
	return par_techo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius).cerca;
}

// _fit: saca la caja del suelo y del techo en los que se haya hundido alcance px
// como mucho. false si sigue dentro de alguno.
static bool encaja(const Mapa &mapa, Cuerpo &c, int64_t alcance) {
	int64_t suelo = suelo_bajo_pies(mapa, c).cerca;
	if (suelo < 0 && suelo >= -alcance) {
		c.y_sub += suelo * SUBPIXELS_PER_PIXEL;
	}
	int64_t techo = distancia_techo(mapa, c);
	if (techo < 0 && techo >= -alcance) {
		empuja_abajo(mapa, c, -techo);
	}
	suelo = suelo_bajo_pies(mapa, c).cerca;
	techo = distancia_techo(mapa, c);
	return (suelo >= 0 || suelo < -alcance) && (techo >= 0 || techo < -alcance);
}

void restaura_radios(const Mapa &mapa, Cuerpo &c, bool en_suelo) {
	// Con los pies en el suelo es lo mismo que hace el núcleo al aterrizar.
	if (en_suelo) {
		restaura_caja(mapa, c);
		return;
	}
	const int64_t crece = c.alto_personaje - c.height_radius;
	if (crece <= 0) {
		return;
	}
	radios_de_pie(c);
	if (encaja(mapa, c, crece)) {
		return;
	}
	c.rolling = true;
	radios_rodando(c);
	encaja(mapa, c, crece);
}

} // namespace cosmic
