#include "terreno.h"
#include "constantes.h"

namespace cosmic {
using namespace constantes;

static bool valida_celda(const int32_t *v, Celda &out) {
	for (std::size_t k = 0; k < 16; k++) {
		if (v[k] < -TILE_SIZE || v[k] > TILE_SIZE || v[16 + k] < -TILE_SIZE || v[16 + k] > TILE_SIZE) {
			return false;
		}
		out.alturas[k] = static_cast<int8_t>(v[k]);
		out.anchos[k] = static_cast<int8_t>(v[16 + k]);
	}
	if (v[32] < 0 || v[32] > 255 || v[33] < 0 || v[33] > 1) {
		return false;
	}
	out.angulo = static_cast<uint8_t>(v[32]);
	out.solo_arriba = v[33] == 1;
	return true;
}

bool Mapa::cargar(int64_t ancho, int64_t alto, const std::vector<int32_t> &paleta,
		const std::vector<int32_t> &capa_a, const std::vector<int32_t> &capa_b) {
	if (ancho <= 0 || alto <= 0 || paleta.size() % VALORES_POR_CELDA != 0) {
		return false;
	}
	const std::size_t total = static_cast<std::size_t>(ancho * alto);
	if (capa_a.size() != total || capa_b.size() != total) {
		return false;
	}
	std::vector<Celda> nueva(paleta.size() / VALORES_POR_CELDA);
	for (std::size_t i = 0; i < nueva.size(); i++) {
		if (!valida_celda(&paleta[i * VALORES_POR_CELDA], nueva[i])) {
			return false;
		}
	}
	const int64_t n = static_cast<int64_t>(nueva.size());
	for (const auto *capa : { &capa_a, &capa_b }) {
		for (const int32_t indice : *capa) {
			if (indice < CELDA_VACIA || indice >= n) {
				return false;
			}
		}
	}
	ancho_ = ancho;
	alto_ = alto;
	paleta_ = std::move(nueva);
	capa_a_ = capa_a;
	capa_b_ = capa_b;
	return true;
}

bool Mapa::pon_celda(int64_t capa, int64_t cx, int64_t cy, int64_t indice) {
	if (cx < 0 || cy < 0 || cx >= ancho_ || cy >= alto_ || indice < CELDA_VACIA
			|| indice >= static_cast<int64_t>(paleta_.size())) {
		return false;
	}
	(capa == 0 ? capa_a_ : capa_b_)[static_cast<std::size_t>(cy * ancho_ + cx)] = static_cast<int32_t>(indice);
	return true;
}

int64_t Mapa::agrega_celda(const std::array<int32_t, VALORES_POR_CELDA> &datos) {
	Celda c;
	if (!valida_celda(datos.data(), c)) {
		return -1;
	}
	paleta_.push_back(c);
	return static_cast<int64_t>(paleta_.size() - 1);
}

const Celda *Mapa::celda(int64_t capa, int64_t cx, int64_t cy) const {
	if (cx < 0 || cy < 0 || cx >= ancho_ || cy >= alto_) {
		return nullptr;
	}
	const int32_t indice = (capa == 0 ? capa_a_ : capa_b_)[static_cast<std::size_t>(cy * ancho_ + cx)];
	return indice == CELDA_VACIA ? nullptr : &paleta_[static_cast<std::size_t>(indice)];
}

const Celda *Mapa::celda_en(int64_t capa, int64_t px, int64_t py) const {
	return celda(capa, px >> TILE_SHIFT, py >> TILE_SHIFT);
}

int64_t Mapa::altura_en(int64_t capa, int64_t px, int64_t py) const {
	const Celda *c = celda_en(capa, px, py);
	return c == nullptr ? 0 : c->alturas[static_cast<std::size_t>(px & TILE_MASK)];
}

bool Mapa::solido_en(int64_t px, int64_t py) const {
	const int64_t h = altura_en(0, px, py);
	const int64_t fila = py & TILE_MASK;
	if (h > 0) {
		return fila >= TILE_SIZE - h;
	}
	return h < 0 && fila < -h;
}

int64_t altura_vista(const Mapa &mapa, const Mirada &m, int64_t a_lo_largo, int64_t a_traves, int64_t &angulo) {
	const Celda *c = m.vertical ? mapa.celda_en(m.capa, a_traves, a_lo_largo)
								: mapa.celda_en(m.capa, a_lo_largo, a_traves);
	if (c == nullptr || (!m.arriba && c->solo_arriba)) {
		return 0;
	}
	angulo = c->angulo;
	const std::size_t i = static_cast<std::size_t>(a_traves & TILE_MASK);
	const int64_t h = m.vertical ? c->alturas[i] : c->anchos[i];
	return m.volteado ? -h : h;
}

int64_t busca_suelo_vecina(const Mapa &mapa, const Mirada &m, int64_t a_lo_largo, int64_t a_traves, int64_t &angulo, bool delante) {
	const int64_t h = altura_vista(mapa, m, a_lo_largo, a_traves, angulo);
	const int64_t c = a_lo_largo & TILE_MASK;
	if (h == 0) {
		return TILE_MASK - c;
	}
	if (h > 0) {
		return TILE_MASK - (h + c);
	}
	if (c + h >= 0 && !(delante && (m.vertical || m.arriba))) {
		return TILE_MASK - c;
	}
	return -c - 1;
}

int64_t busca_suelo(const Mapa &mapa, const Mirada &m, int64_t a_lo_largo, int64_t a_traves, int64_t paso, int64_t &angulo) {
	const int64_t h = altura_vista(mapa, m, a_lo_largo, a_traves, angulo);
	const int64_t c = a_lo_largo & TILE_MASK;
	if (h > 0 && h != TILE_SIZE) {
		return TILE_MASK - (h + c);
	}
	if (h == 0 || (h < 0 && c + h >= 0)) {
		return busca_suelo_vecina(mapa, m, a_lo_largo + paso, a_traves, angulo, true) + TILE_SIZE;
	}
	return busca_suelo_vecina(mapa, m, a_lo_largo - paso, a_traves, angulo, false) - TILE_SIZE;
}

int64_t distancia_objeto(const Mapa &mapa, int64_t capa, int64_t x, int64_t y, int64_t radio_y) {
	int64_t angulo = 0;
	return busca_suelo(mapa, Mirada{ capa, true, false, true }, y + radio_y, x, TILE_SIZE, angulo);
}

} // namespace cosmic
