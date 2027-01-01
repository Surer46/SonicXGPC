// Lee una referencia guardada (cosmic/referencias/, formato en
// herramientas/graba_referencias.gd) y rehace el volcado del que salió.
#pragma once
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>

// Los enteros en zigzag y varint de un .ref. Vacío: no se pudo leer.
inline std::vector<int32_t> lee_enteros(const std::string &ruta) {
	std::ifstream f(ruta, std::ios::binary);
	const std::vector<char> bytes{ std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>() };
	std::vector<int32_t> r;
	uint32_t z = 0;
	int giro = 0;
	for (const char b : bytes) {
		z |= static_cast<uint32_t>(b & 0x7F) << giro;
		giro += 7;
		if ((b & 0x80) == 0) {
			r.push_back(static_cast<int32_t>((z >> 1) ^ (0U - (z & 1U))));
			z = 0;
			giro = 0;
		}
	}
	return r;
}

// <carpeta>/<módulo>_<acto>.ref: cabecera, el mapa de <carpeta>/mapa_<acto>.ref y
// los casos. false: falta la referencia o su mapa.
inline bool lee_referencia(const char *ruta, std::vector<int32_t> &d) {
	const std::string completa = ruta;
	const std::size_t barra = completa.find_last_of("/\\");
	const std::size_t guion = completa.rfind('_');
	const std::vector<int32_t> casos = lee_enteros(completa);
	std::vector<int32_t> mapa;
	if (barra != std::string::npos && guion != std::string::npos) {
		mapa = lee_enteros(completa.substr(0, barra + 1) + "mapa" + completa.substr(guion));
	}
	if (casos.empty() || mapa.empty() || casos[0] < 0 || static_cast<std::size_t>(casos[0]) >= casos.size()) {
		std::printf("falta la referencia %s o su mapa\n", ruta);
		return false;
	}
	const auto resto = casos.begin() + 1 + casos[0];
	d.assign(casos.begin() + 1, resto);
	d.insert(d.end(), mapa.begin(), mapa.end());
	d.insert(d.end(), resto, casos.end());
	return true;
}
