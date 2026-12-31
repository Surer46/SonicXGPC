#include "superficie.h"
#include <algorithm>
#include <cstdlib>
#include "jugador_terreno.h"
#include "md_trig.h"

namespace cosmic {
using namespace constantes;

static constexpr int64_t SIN_SUELO = -1;

static int64_t en(const Profundidad &p, int64_t i) {
	return p[static_cast<std::size_t>(i)];
}

bool es_empinada(int64_t angulo) {
	return ((angulo + LANDING_STEEP_OFFSET) & 0xFF) >= LANDING_STEEP_MASK;
}

bool transitable(const Mapa &mapa, const Cuerpo &c, int64_t angulo) {
	const int64_t cs = cos_md(angulo);
	const int64_t sn = sin_md(angulo);
	const int64_t cx = c.pixel_x();
	const int64_t cy = c.pixel_y();
	const int64_t alcance = c.height_radius + SURFACE_CAST_EXTRA;
	const int64_t mitad = SURFACE_HALF_SAMPLES;
	Profundidad p{};
	const int64_t n = static_cast<int64_t>(p.size());
	for (int64_t i = 0; i < n; i++) {
		p[static_cast<std::size_t>(i)] = lanza(mapa, c, cx, cy, cs, sn, (i - mitad) * SURFACE_SAMPLE_STEP, alcance);
	}
	// Tramo continuo alrededor del centro (o del sensor de un lado).
	int64_t ancla = SIN_SUELO;
	for (const int64_t off : { int64_t{ 0 }, SURFACE_ANCHOR_SAMPLES, -SURFACE_ANCHOR_SAMPLES }) {
		if (en(p, mitad + off) != SIN_SUELO) {
			ancla = mitad + off;
			break;
		}
	}
	if (ancla == SIN_SUELO) {
		return false;
	}
	int64_t a = ancla;
	while (a > 0 && continua(p, a - 1, a)) {
		a -= 1;
	}
	int64_t b = ancla;
	while (b < n - 1 && continua(p, b + 1, b)) {
		b += 1;
	}
	if (b - a < SURFACE_MIN_SAMPLES) {
		return false;
	}
	const bool exacto = angulo == ANGLE_RIGHT_ANGLE || angulo == ANGLE_QUADRANT_MASK;
	const int64_t k = SURFACE_CONVEX_SPAN;
	for (int64_t i = a + k; i < b - k + 1; i++) {
		const int64_t curva = doblez(p, i);
		const bool bulto = exacto ? curva >= SURFACE_CONVEX_BULGE : es_bulto(p, i, a + k, b - k);
		// Bulto convexo pequeño, o rincón (suelo contra pared) que no es curva.
		if (bulto || curva <= -SURFACE_CORNER_BEND) {
			return false;
		}
	}
	b -= (b - a) & 1;
	const int64_t concavo = exacto ? SURFACE_TUBE_BULGE : SURFACE_CONCAVE_BULGE;
	if (en(p, a) + en(p, b) - 2 * en(p, (a + b) >> 1) <= -concavo) {
		const int64_t bajo = sn > 0 ? b : a;
		return !exacto || en(p, bajo) < en(p, (a + b) >> 1);
	}
	if (exacto) {
		return false;
	}
	// Recta: vale si sus extremos no están uno encima del otro.
	a += 1;
	b -= 1;
	const int64_t xa = (cs * (a - mitad) * SURFACE_SAMPLE_STEP - sn * en(p, a)) >> SUBPIXEL_SHIFT;
	const int64_t xb = (cs * (b - mitad) * SURFACE_SAMPLE_STEP - sn * en(p, b)) >> SUBPIXEL_SHIFT;
	const int64_t apertura = std::llabs(xb - xa);
	if (std::llabs(en(p, a) + en(p, b) - 2 * en(p, (a + b) >> 1)) > SURFACE_STRAIGHT_BEND) {
		return apertura > SURFACE_VERTICAL_SPREAD;
	}
	const int64_t ya = (sn * (a - mitad) * SURFACE_SAMPLE_STEP + cs * en(p, a)) >> SUBPIXEL_SHIFT;
	const int64_t yb = (sn * (b - mitad) * SURFACE_SAMPLE_STEP + cs * en(p, b)) >> SUBPIXEL_SHIFT;
	return apertura * SURFACE_WALL_RATIO > std::llabs(yb - ya);
}

int64_t doblez(const Profundidad &p, int64_t i) {
	return en(p, i - SURFACE_CONVEX_SPAN) + en(p, i + SURFACE_CONVEX_SPAN) - 2 * en(p, i);
}

bool es_bulto(const Profundidad &p, int64_t i, int64_t primero, int64_t ultimo) {
	int64_t suma = 0;
	int64_t cuantos = 0;
	for (int64_t j = std::max(i - 1, primero); j < std::min(i + 1, ultimo) + 1; j++) {
		suma += doblez(p, j);
		cuantos += 1;
	}
	return suma >= SURFACE_CONVEX_BULGE * cuantos;
}

bool continua(const Profundidad &p, int64_t siguiente, int64_t desde) {
	return en(p, siguiente) != SIN_SUELO && std::llabs(en(p, siguiente) - en(p, desde)) <= SURFACE_MAX_STEP;
}

int64_t lanza(const Mapa &mapa, const Cuerpo &c, int64_t cx, int64_t cy, int64_t cs, int64_t sn, int64_t s, int64_t alcance) {
	const int64_t ox = cs * s;
	const int64_t oy = sn * s;
	for (int64_t d = 0; d < alcance + 1; d++) {
		if (solido_jugador(mapa, c, cx + ((ox - sn * d) >> SUBPIXEL_SHIFT), cy + ((oy + cs * d) >> SUBPIXEL_SHIFT))) {
			return d == 0 ? SIN_SUELO : d;
		}
	}
	return SIN_SUELO;
}

} // namespace cosmic
