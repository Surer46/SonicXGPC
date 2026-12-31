// Las colas de avisos no pierden nada en silencio: lo que no cabe y lo que
// traduce_avisos no conoce quedan marcados.
// ctest-datos: ninguno
#include <cstdio>
#include "estado/avisos_estado.h"

int main() {
	using namespace cosmic;
	int fallos = 0;
	const auto pide = [&fallos](bool bien, const char *que) {
		if (!bien) {
			std::printf("FALLA: %s\n", que);
			fallos++;
		}
	};

	Avisos a;
	for (std::size_t i = 0; i < a.lista.size(); i++) {
		a.anota(Aviso::SUENA_JUMP);
	}
	pide(!a.desbordado, "Avisos llena no esta desbordada");
	a.anota(Aviso::SUENA_JUMP);
	pide(a.desbordado, "Avisos marca lo que no cabe");

	estado::AvisosEstado e;
	for (std::size_t i = 0; i < e.lista.size(); i++) {
		e.anota(estado::AvisoEstado::SUENA_JUMP);
	}
	pide(!e.desbordado, "AvisosEstado llena no esta desbordada");
	e.anota(estado::AvisoEstado::SUENA_JUMP);
	pide(e.desbordado, "AvisosEstado marca lo que no cabe");

	Avisos conocidos;
	conocidos.anota(Aviso::ATERRIZA);
	conocidos.anota(Aviso::MIRADA_MIRA);
	conocidos.anota(Aviso::SUELTA_OBJETO);
	estado::AvisosEstado bien;
	estado::traduce_avisos(conocidos, bien);
	pide(!bien.desconocido, "traduce_avisos conoce los avisos de movimiento");

	Avisos de_habilidad;
	de_habilidad.anota(Aviso::SUENA_PEELOUT);
	estado::AvisosEstado mal;
	estado::traduce_avisos(de_habilidad, mal);
	pide(mal.desconocido, "traduce_avisos marca lo que no conoce");

	return fallos == 0 ? 0 : 1;
}
