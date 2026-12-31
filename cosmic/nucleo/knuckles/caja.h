// La caja de Knuckles al salir del planeo o de la pared (knuckles_box.gd).
#pragma once
#include <cstdint>
#include "cuerpo.h"
#include "terreno.h"

namespace cosmic {

// restore_radii: vuelta a los radios de pie sin meterse en el terreno. en_suelo:
// los pies se quedan donde están; si no, se queda el centro y sale del suelo o
// del techo que alcance la caja mayor. Donde no cabe de pie, se hace bola.
void restaura_radios(const Mapa &mapa, Cuerpo &c, bool en_suelo);
int64_t distancia_techo(const Mapa &mapa, Cuerpo &c); // ceiling_dist

} // namespace cosmic
