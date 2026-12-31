// Compara mapa y sensores con lo que volcó Godot en un acto. Sin tolerancia.
#include "terreno.h"
#include <cstdio>
#include <fstream>
#include <vector>

using namespace cosmic;

static bool rechaza_datos_malos() {
	Mapa m;
	std::vector<int32_t> celda(VALORES_POR_CELDA, 0);
	const std::vector<int32_t> una{ 0 };
	bool bien = m.cargar(1, 1, celda, una, una) && !m.cargar(0, 1, celda, {}, {}) && !m.cargar(1, 1, celda, una, {});
	bien = bien && !m.cargar(1, 1, celda, una, { 1 }) && !m.cargar(1, 1, celda, { -2 }, una);
	for (const auto &[i, v] : { std::pair<std::size_t, int32_t>{ 0, 17 }, { 31, -17 }, { 32, 256 }, { 33, 2 } }) {
		auto mala = celda;
		mala[i] = v;
		bien = bien && !m.cargar(1, 1, mala, una, una);
	}
	bien = bien && m.celda(0, 0, 0) != nullptr && m.pon_celda(0, 0, 0, CELDA_VACIA) && m.celda(0, 0, 0) == nullptr;
	bien = bien && m.celda(1, 0, 0) != nullptr && !m.pon_celda(0, 1, 0, 0) && !m.pon_celda(0, 0, 0, 1);
	std::array<int32_t, VALORES_POR_CELDA> nueva{};
	nueva[0] = 7;
	nueva[16] = -5;
	nueva[32] = 42;
	nueva[33] = 1;
	const int64_t idx = m.agrega_celda(nueva);
	bien = bien && idx == 1 && m.pon_celda(0, 0, 0, idx);
	const Celda *c = m.celda(0, 0, 0);
	bien = bien && c != nullptr && c->alturas[0] == 7 && c->anchos[0] == -5 && c->angulo == 42 && c->solo_arriba;
	for (const auto &[i, v] : { std::pair<std::size_t, int32_t>{ 0, 17 }, { 31, -17 }, { 32, 256 }, { 33, 2 } }) {
		auto mala = nueva;
		mala[i] = v;
		bien = bien && m.agrega_celda(mala) == -1;
	}
	return bien && !m.pon_celda(0, 0, 0, 2);
}

int main(int argc, char **argv) {
	if (argc < 2 || !rechaza_datos_malos()) {
		std::printf("faltan datos o el mapa acepta datos no válidos\n");
		return 2;
	}
	std::ifstream f(argv[1], std::ios::binary | std::ios::ate);
	if (!f) {
		return 2;
	}
	std::vector<int32_t> d(static_cast<std::size_t>(f.tellg()) / 4);
	f.seekg(0);
	f.read(reinterpret_cast<char *>(d.data()), static_cast<std::streamsize>(d.size() * 4));
	auto p = d.begin() + 4;
	const auto toma = [&p](int64_t n) { auto i = p; p += n; return std::vector<int32_t>(i, p); };
	const auto paleta = toma(int64_t{ d[2] } * static_cast<int64_t>(VALORES_POR_CELDA));
	const auto a = toma(int64_t{ d[0] } * d[1]);
	const auto b = toma(int64_t{ d[0] } * d[1]);
	Mapa mapa;
	if (!mapa.cargar(d[0], d[1], paleta, a, b)) {
		return 2;
	}
	int casos = 0, fallos = 0, con_angulo = 0;
	for (; p != d.end(); p += 4, casos++) {
		const int64_t largo = p[0], traves = p[1];
		const int op = p[2], fun = op >> 5;
		const Mirada m{ op & 1, (op & 2) != 0, (op & 8) != 0, (op & 16) != 0 };
		int64_t ang = -7, r = 0;
		if (fun == 3) {
			r = busca_suelo_vecina(mapa, m, largo, traves, ang, (op & 4) != 0);
		} else if (fun == 4) {
			r = altura_vista(mapa, m, largo, traves, ang);
		} else if (fun == 5) {
			const int64_t x = m.vertical ? traves : largo, y = m.vertical ? largo : traves;
			r = distancia_objeto(mapa, m.capa, x, y, 9);
			ang = mapa.altura_en(m.capa, x, y) + (mapa.solido_en(x, y) ? 100 : 0);
		} else {
			r = busca_suelo(mapa, m, largo, traves, (op & 4) != 0 ? 16 : -16, ang);
		}
		con_angulo += ang != -7;
		const int64_t er = (p[3] & 0xFFFF) - 1000, ea = (p[3] >> 16) - 1000;
		if ((r != er || ang != ea) && fallos++ < 10) {
			std::printf("fun %d op %d (%lld, %lld): %lld/%lld; Godot da %lld/%lld\n", fun, op & 31, (long long)largo,
					(long long)traves, (long long)r, (long long)ang, (long long)er, (long long)ea);
		}
	}
	std::printf("%d casos (%d ven terreno), %d diferencias\n", casos, con_angulo, fallos);
	return casos == d[3] && casos >= 40000 && con_angulo > casos / 2 && fallos == 0 ? 0 : 1;
}
