#include "knuckles/escalada.h"
#include <cstdlib>
#include "knuckles/caja.h"
#include "movimiento_aire.h"
#include "sensores.h"
#include "superficie.h"

namespace cosmic {
using namespace constantes;

static void detiene(Cuerpo &c) {
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
}

// _sense_wall: píxeles libres hasta la pared del lado pedido, a dy del centro.
static int64_t mira_pared(const Mapa &mapa, Cuerpo &c, int64_t lado, int64_t dy) {
	const int64_t sx = c.pixel_x() + lado * c.width_radius;
	const int64_t sy = c.pixel_y() + dy;
	if (lado < 0) {
		return sensor_pared_izquierda(mapa, c, sx, sy, RANURA_PRIMARIA, false);
	}
	return sensor_pared_derecha(mapa, c, sx, sy, RANURA_PRIMARIA, false);
}

// _wall_dist: lo mismo sin cambiar las ranuras de ángulo.
static int64_t pared_a(const Mapa &mapa, Cuerpo &c, int64_t lado, int64_t dy) {
	const auto guardadas = c.ranuras;
	const int64_t d = mira_pared(mapa, c, lado, dy);
	c.ranuras = guardadas;
	return d;
}

// _floor_dist
static int64_t suelo_desde(const Mapa &mapa, Cuerpo &c, int64_t x, int64_t y) {
	const auto guardadas = c.ranuras;
	const int64_t d = sensor_suelo(mapa, c, x, y, RANURA_PRIMARIA, true);
	c.ranuras = guardadas;
	return d;
}

// _is_running_surface: costado de loop, tubo o cuesta por el que se corre.
static bool es_pista(const Mapa &mapa, Cuerpo &c, int64_t lado) {
	const auto guardadas = c.ranuras;
	mira_pared(mapa, c, lado, 0);
	int64_t angulo = c.ranuras[RANURA_PRIMARIA];
	c.ranuras = guardadas;
	const int64_t cardinal = lado > 0 ? ANGLE_QUADRANT_MASK : ANGLE_RIGHT_ANGLE;
	const int64_t separacion = std::llabs(con_signo(angulo - cardinal));
	if (angulo == FLAGGED_ANGLE || separacion >= ANGLE_RIGHT_ANGLE || !es_empinada(angulo)) {
		angulo = cardinal;
	}
	return transitable(mapa, c, angulo);
}

// PlayerAir.reset_on_floor. posa solo avisa ATERRIZA, y ese land() no haría
// nada: la pared ya se dejó. Por eso el aviso se descarta.
static void aterriza_de_pie(Turno &t) {
	Avisos propios;
	posa(t.mapa, t.c, sin_atajo(t.a), propios);
}

bool Escalada::intenta_agarrar(Turno &t, int64_t lado_pedido) {
	Cuerpo &c = t.c;
	if (c.on_object) {
		return false;
	}
	const int64_t arriba = pared_a(t.mapa, c, lado_pedido, -c.width_radius);
	const int64_t abajo = pared_a(t.mapa, c, lado_pedido, c.width_radius);
	int64_t bajada = 0;
	if (arriba != 0 || abajo != 0) {
		// Borde justo por debajo del sensor de arriba: baja hasta él.
		const int64_t encima = c.pixel_y() - CLIMB_WALL_PROBE_Y;
		bajada = suelo_desde(t.mapa, c, c.pixel_x() + lado_pedido * (c.width_radius + 1), encima);
		if (bajada < 0 || bajada >= CLIMB_LEDGE_SNAP_MAX) {
			return false;
		}
	}
	if (es_pista(t.mapa, c, lado_pedido)) {
		return false;
	}
	const int64_t y = c.y_sub;
	c.y_sub += bajada * SUBPIXELS_PER_PIXEL;
	if (centro_en_solido(t.mapa, c) || suelo_bajo_pies(t.mapa, c).cerca < 0) {
		c.y_sub = y;
		return false;
	}
	estado = Estado::TREPA;
	lado = lado_pedido;
	cuadro = 0;
	sentido = 0;
	reloj_cuadro = CLIMB_ANIM_RELOAD;
	x_agarre = c.pixel_x();
	c.facing_left = lado < 0;
	c.jumping = false;
	c.pushing = false;
	c.ground_angle = 0;
	detiene(c);
	t.v.anota(Aviso::SUENA_AGARRE);
	return true;
}

Corte Escalada::paso(Turno &t, Resultado &r) {
	Cuerpo &c = t.c;
	r = Resultado::SIGUE_EN_ELLA;
	if (estado == Estado::BORDE) {
		tick_borde(t);
		return Corte::FIN;
	}
	// Knuckles_Wall_Climb.
	sentido = 0;
	// Algo lo ha empujado fuera de la pared.
	if (c.pixel_x() != x_agarre) {
		r = suelta();
		return Corte::FIN;
	}
	detiene(c);
	if (limite_nivel(c, t.a)) {
		return Corte::MATAR;
	}
	sigue(t, r);
	return Corte::FIN;
}

void Escalada::sigue(Turno &t, Resultado &r) {
	Cuerpo &c = t.c;
	r = Resultado::SIGUE_EN_ELLA;
	if (t.e.up) {
		const int64_t d = pared_a(t.mapa, c, lado, -CLIMB_WALL_PROBE_Y);
		if (d >= CLIMB_LEDGE_GAP) {
			if (empieza_borde(t)) {
				return;
			}
		} else if (d == 0) {
			trepa_arriba(t);
		}
	} else if (t.e.down) {
		if (pared_a(t.mapa, c, lado, CLIMB_WALL_PROBE_Y) != 0) {
			r = suelta();
			return;
		}
		if (baja_al_suelo(t)) {
			return;
		}
		c.y_sub += CLIMB_SPEED_PX * SUBPIXELS_PER_PIXEL;
		sentido = -1;
	} else if (baja_al_suelo(t)) {
		// Suelo que sube hasta él sin pulsar nada.
		return;
	}
	anima();
	if (t.e.jump_pressed) {
		salta_de_pared(c);
	}
}

void Escalada::para(Turno &t) {
	if (estado == Estado::NADA) {
		return;
	}
	estado = Estado::NADA;
	restaura_radios(t.mapa, t.c, t.c.grounded);
}

void Escalada::reinicia(Cuerpo &c) {
	if (estado != Estado::NADA) {
		radios_de_pie(c);
	}
	estado = Estado::NADA;
	lado = 0;
}

Pose Escalada::pose() const {
	switch (estado) {
		case Estado::TREPA:
			if (sentido > 0) {
				return Pose::SUBE;
			}
			if (sentido < 0) {
				return Pose::BAJA;
			}
			return Pose::AGARRADO;
		case Estado::BORDE:
			return Pose::BORDE;
		default:
			return Pose::NADA;
	}
}

int64_t Escalada::cuadro_pose() const {
	switch (estado) {
		case Estado::TREPA:
			return cuadro;
		case Estado::BORDE:
			return paso_borde;
		default:
			return 0;
	}
}

Punto Escalada::resto() const {
	Punto r;
	if (estado != Estado::BORDE) {
		return r;
	}
	for (std::size_t i = static_cast<std::size_t>(paso_borde + 1); i < pasos_borde.size(); i++) {
		r.x += lado * pasos_borde[i].x;
		r.y += pasos_borde[i].y;
	}
	r.y += arreglo_borde;
	return r;
}

Escalada::Resultado Escalada::suelta() {
	estado = Estado::NADA;
	return Resultado::SUELTA;
}

void Escalada::trepa_arriba(Turno &t) {
	Cuerpo &c = t.c;
	sentido = 1;
	const int64_t techo = sensor_techo(t.mapa, c, c.pixel_x(), c.pixel_y() - CLIMB_CEILING_PROBE_Y, RANURA_PRIMARIA,
			false);
	if (techo < 0) {
		c.y_sub -= techo * SUBPIXELS_PER_PIXEL;
		return;
	}
	c.y_sub -= CLIMB_SPEED_PX * SUBPIXELS_PER_PIXEL;
	const int64_t tope = t.d.camara_arriba + CLIMB_TOP_MARGIN_PX;
	if (c.pixel_y() < tope) {
		c.y_sub = (tope * SUBPIXELS_PER_PIXEL) | (c.y_sub & SUBPIXEL_MASK);
	}
}

void Escalada::anima() {
	if (sentido == 0) {
		return;
	}
	reloj_cuadro -= 1;
	if (reloj_cuadro >= 0) {
		return;
	}
	reloj_cuadro = CLIMB_ANIM_RELOAD;
	// posmod.
	cuadro = ((cuadro + sentido) % CLIMB_ANIM_FRAMES + CLIMB_ANIM_FRAMES) % CLIMB_ANIM_FRAMES;
}

bool Escalada::baja_al_suelo(Turno &t) {
	Cuerpo &c = t.c;
	const auto guardadas = c.ranuras;
	const int64_t d = sensor_suelo(t.mapa, c, c.pixel_x(), c.pixel_y() + CLIMB_FLOOR_PROBE_Y, RANURA_PRIMARIA, true);
	const int64_t angulo = c.ranuras[RANURA_PRIMARIA];
	c.ranuras = guardadas;
	if (d >= 0) {
		return false;
	}
	estado = Estado::NADA;
	c.y_sub += d * SUBPIXELS_PER_PIXEL;
	c.ground_angle = angulo == FLAGGED_ANGLE ? 0 : angulo;
	radios_de_pie(c);
	if (distancia_techo(t.mapa, c) < 0) {
		c.rolling = true;
		radios_rodando(c);
		c.y_sub += bajada_al_rodar(c);
	}
	aterriza_de_pie(t);
	return true;
}

void Escalada::salta_de_pared(Cuerpo &c) {
	estado = Estado::NADA;
	c.xsp = -lado * CLIMB_JUMP_XSP;
	c.ysp = CLIMB_JUMP_YSP;
	c.facing_left = lado > 0;
	c.jumping = true;
	c.rolling = true;
	radios_rodando(c);
}

bool Escalada::empieza_borde(Turno &t) {
	Cuerpo &c = t.c;
	if (pasos_borde.empty()) {
		return false;
	}
	const int64_t x = c.x_sub;
	const int64_t y = c.y_sub;
	bool libre = true;
	const Punto ultimo = pasos_borde.back();
	for (const Punto &p : pasos_borde) {
		c.x_sub += (lado * p.x) * SUBPIXELS_PER_PIXEL;
		c.y_sub += p.y * SUBPIXELS_PER_PIXEL;
		if (p.x != ultimo.x || p.y != ultimo.y) {
			libre = libre && !centro_en_solido(t.mapa, c);
		}
	}
	radios_de_pie(c);
	const auto guardadas = c.ranuras;
	const int64_t arreglo = suelo_bajo_pies(t.mapa, c).cerca;
	libre = libre && std::llabs(arreglo) <= CLIMB_LEDGE_FIT_PX;
	if (libre) {
		c.y_sub += arreglo * SUBPIXELS_PER_PIXEL;
		libre = !centro_en_solido(t.mapa, c) && distancia_techo(t.mapa, c) >= 0;
	}
	c.ranuras = guardadas;
	c.x_sub = x;
	c.y_sub = y;
	pon_radios(c, GLIDE_WIDTH_RADIUS, GLIDE_HEIGHT_RADIUS);
	if (!libre) {
		return false;
	}
	estado = Estado::BORDE;
	arreglo_borde = arreglo;
	paso_borde = 0;
	ticks_borde = CLIMB_LEDGE_STEP_TICKS;
	mueve_borde(c);
	return true;
}

void Escalada::tick_borde(Turno &t) {
	Cuerpo &c = t.c;
	detiene(c);
	ticks_borde -= 1;
	if (ticks_borde > 0) {
		return;
	}
	ticks_borde = CLIMB_LEDGE_STEP_TICKS;
	paso_borde += 1;
	mueve_borde(c);
	if (paso_borde < static_cast<int64_t>(pasos_borde.size()) - 1) {
		return;
	}
	estado = Estado::NADA;
	radios_de_pie(c);
	c.y_sub += arreglo_borde * SUBPIXELS_PER_PIXEL;
	c.ground_angle = 0;
	aterriza_de_pie(t);
}

void Escalada::mueve_borde(Cuerpo &c) {
	const std::size_t i = static_cast<std::size_t>(paso_borde);
	if (i >= pasos_borde.size()) {
		return;
	}
	c.x_sub += (lado * pasos_borde[i].x) * SUBPIXELS_PER_PIXEL;
	c.y_sub += pasos_borde[i].y * SUBPIXELS_PER_PIXEL;
}

} // namespace cosmic
