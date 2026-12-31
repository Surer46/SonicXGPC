#include "movimiento_aire.h"
#include <algorithm>
#include "jugador_terreno.h"
#include "md_trig.h"
#include "sensores.h"
#include "subpasos.h"
#include "superficie.h"
#include "velocidades.h"

namespace cosmic {
using namespace constantes;

bool salta(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Avisos &v) {
	const int64_t sitio = sitio_arriba(mapa, c, (c.ground_angle + ANGLE_HALF_TURN) & 0xFF);
	if (sitio < JUMP_MIN_CEILING_ROOM) {
		return false;
	}
	const int64_t normal = (c.ground_angle - ANGLE_RIGHT_ANGLE) & 0xFF;
	int64_t fuerza = a.super_activo ? a.fuerza_salto_super : a.fuerza_salto;
	if (a.bajo_agua) {
		fuerza = a.fuerza_salto_agua;
	}
	c.xsp += (cos_md(normal) * fuerza) >> SUBPIXEL_SHIFT;
	c.ysp += (sin_md(normal) * fuerza) >> SUBPIXEL_SHIFT;
	c.grounded = false;
	c.pushing = false;
	c.jumping = true;
	c.ducking = false;
	v.anota(Aviso::SUENA_JUMP);
	radios_de_pie(c);
	if (c.rolling) {
		c.rolljumping = true;
		return true;
	}
	c.rolling = true;
	radios_rodando(c);
	c.y_sub += bajada_al_rodar(c);
	return true;
}

static Corte cae(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, const Tramo &t, Avisos &v) {
	int64_t dx = t.dx;
	int64_t dy = t.dy;
	const int64_t pasos = numero_subpasos(dx, dy);
	if (!t.impulsado) {
		c.ysp += gravedad_aire(a);
	}
	if (c.ysp > MAX_FALL_SPEED) {
		c.ysp = MAX_FALL_SPEED;
	}
	angulo_de_salto(c);
	if (pasos == 1) {
		const int64_t x0 = c.x_sub;
		c.x_sub += dx;
		c.y_sub += dy;
		choca_en_aire(mapa, c, e, a, x0, v);
		return Corte::FIN;
	}
	for (int64_t i = 0; i < pasos; i++) {
		const int64_t x0 = c.x_sub;
		if (dx != 0) {
			c.x_sub += tramo_subpaso(dx, i, pasos);
		}
		if (dy != 0) {
			c.y_sub += tramo_subpaso(dy, i, pasos);
		}
		choca_en_aire(mapa, c, e, a, x0, v);
		if (c.grounded) {
			break;
		}
		if (c.xsp == 0) {
			dx = 0;
		}
		if (c.ysp == 0) {
			dy = 0;
		}
		if (dx == 0 && dy == 0) {
			break;
		}
	}
	return Corte::FIN;
}

// Desde Sonic_ChgJumpDir hasta capturar la velocidad con la que se mueve.
static Corte tras_la_accion(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v) {
	dirige_en_aire(c, e, a);
	v.anota(Aviso::MIRADA_VUELVE);
	frena_en_la_cima(c);
	if (limite_nivel(c, a)) {
		t.fase = Tramo::Fase::CAER;
		return Corte::MATAR;
	}
	t.dx = c.xsp;
	t.dy = c.ysp;
	return cae(mapa, c, e, a, t, v);
}

Corte aire_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, InicioAire inicio, Tramo &t,
		Avisos &v) {
	if (inicio == InicioAire::TOMADO) {
		return Corte::FIN;
	}
	t.impulsado = inicio == InicioAire::IMPULSADO;
	if (!t.impulsado) {
		altura_de_salto(c, e, a);
		if (inicio != InicioAire::SALTADO && e.jump_pressed) {
			t.fase = Tramo::Fase::ACCION;
			return Corte::ACCION;
		}
	}
	return tras_la_accion(mapa, c, e, a, t, v);
}

Corte aire_sigue(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v) {
	if (t.fase == Tramo::Fase::ACCION) {
		return tras_la_accion(mapa, c, e, a, t, v);
	}
	if (t.fase == Tramo::Fase::CAER) {
		// La velocidad se captura después de matar.
		t.dx = c.xsp;
		t.dy = c.ysp;
		return cae(mapa, c, e, a, t, v);
	}
	return Corte::FIN;
}

int64_t gravedad_aire(const Ajustes &a) {
	if (a.bajo_agua) {
		return a.pluma ? FEATHER_UW_GRAVITY : UW_GRAVITY;
	}
	return a.pluma ? FEATHER_GRAVITY : GRAVITY;
}

void angulo_de_salto(Cuerpo &c) {
	if (c.ground_angle == 0) {
		return;
	}
	if (c.ground_angle < ANGLE_HALF_TURN) {
		c.ground_angle = std::max<int64_t>(c.ground_angle - JUMP_ANGLE_STEP, 0);
	} else {
		c.ground_angle += JUMP_ANGLE_STEP;
		if (c.ground_angle > 0xFF) {
			c.ground_angle = 0;
		}
	}
}

void altura_de_salto(Cuerpo &c, const Entrada &e, const Ajustes &a) {
	if (c.jumping) {
		const int64_t tope = a.bajo_agua ? UW_JUMP_RELEASE_CAP : JUMP_RELEASE_CAP;
		if (c.ysp < -tope && !e.jump_held) {
			c.ysp = -tope;
		}
	} else if (c.ysp < -UP_VEL_CAP) {
		c.ysp = -UP_VEL_CAP;
	}
}

void dirige_en_aire(Cuerpo &c, const Entrada &e, const Ajustes &a) {
	if (c.rolljumping) {
		return;
	}
	const int64_t acel = aceleracion_aire(a);
	const int64_t tope = velocidad_tope(a);
	if (e.left) {
		c.facing_left = true;
		if (c.xsp > -tope) {
			c.xsp = std::max(c.xsp - acel, -tope);
		}
	}
	if (e.right) {
		c.facing_left = false;
		if (c.xsp < tope) {
			c.xsp = std::min(c.xsp + acel, tope);
		}
	}
}

void frena_en_la_cima(Cuerpo &c) {
	if (c.ysp < -AIR_DRAG_YSP_LIMIT || c.ysp >= 0) {
		return;
	}
	const int64_t d = c.xsp >> AIR_DRAG_SHIFT;
	if (d == 0) {
		return;
	}
	if (c.xsp > 0) {
		c.xsp = std::max<int64_t>(c.xsp - d, 0);
	} else {
		const int64_t r = c.xsp - d;
		c.xsp = r < 0 ? r : 0;
	}
}

void choca_en_aire(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, int64_t x0, Avisos &v) {
	const int64_t q = (calc_angle(c.xsp, c.ysp) - ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	if (q == ANGLE_RIGHT_ANGLE) {
		const int64_t dl = pared_izquierda_aire(mapa, c, c.pixel_x(), c.pixel_y());
		if (dl < 0) {
			c.x_sub -= dl * SUBPIXELS_PER_PIXEL;
			c.xsp = 0;
			c.gsp = c.ysp;
			return;
		}
		techo_o_suelo(mapa, c, a, x0, v);
	} else if (q == ANGLE_HALF_TURN) {
		paredes_en_aire(mapa, c);
		const Par techo = par_techo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
		if (techo.cerca < 0) {
			sal_del_techo(mapa, c, -techo.cerca, x0);
			if (((techo.angulo + LANDING_STEEP_OFFSET) & LANDING_STEEP_MASK) == 0 || !transitable(mapa, c, techo.angulo)) {
				c.ysp = 0;
			} else {
				c.ground_angle = techo.angulo;
				posa(mapa, c, a, v);
				c.gsp = techo.angulo < ANGLE_HALF_TURN ? c.ysp : -c.ysp;
			}
		}
	} else if (q == ANGLE_QUADRANT_MASK) {
		const int64_t dr = pared_derecha_aire(mapa, c, c.pixel_x(), c.pixel_y());
		if (dr < 0) {
			c.x_sub += dr * SUBPIXELS_PER_PIXEL;
			c.xsp = 0;
			c.gsp = c.ysp;
			return;
		}
		techo_o_suelo(mapa, c, a, x0, v);
	} else {
		paredes_en_aire(mapa, c);
		const Par suelo = par_suelo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
		if (suelo.cerca >= 0) {
			return;
		}
		const int64_t margen = con_signo(-(con_signo(c.ysp >> SUBPIXEL_SHIFT) + LANDING_SANITY_MARGIN));
		if (con_signo(suelo.cerca) < margen && con_signo(suelo.lejos) < margen) {
			return;
		}
		aterriza(mapa, c, e, a, suelo.cerca, suelo.angulo, v);
	}
}

void paredes_en_aire(const Mapa &mapa, Cuerpo &c) {
	const int64_t dl = pared_izquierda_aire(mapa, c, c.pixel_x(), c.pixel_y());
	if (dl < 0) {
		c.x_sub -= dl * SUBPIXELS_PER_PIXEL;
		c.xsp = 0;
	}
	const int64_t dr = pared_derecha_aire(mapa, c, c.pixel_x(), c.pixel_y());
	if (dr < 0) {
		c.x_sub += dr * SUBPIXELS_PER_PIXEL;
		c.xsp = 0;
	}
}

void sal_del_techo(const Mapa &mapa, Cuerpo &c, int64_t pixeles, int64_t x0) {
	if (!empuja_abajo(mapa, c, pixeles)) {
		c.x_sub = x0;
		c.xsp = 0;
	}
}

void techo_o_suelo(const Mapa &mapa, Cuerpo &c, const Ajustes &a, int64_t x0, Avisos &v) {
	const Par techo = par_techo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
	if (techo.cerca < 0) {
		sal_del_techo(mapa, c, -techo.cerca, x0);
		if (c.ysp < 0) {
			c.ysp = 0;
		}
		return;
	}
	if (c.ysp < 0) {
		return;
	}
	const Par suelo = par_suelo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius);
	if (suelo.cerca >= 0) {
		return;
	}
	int64_t angulo = suelo.angulo;
	if (es_empinada(angulo) && !transitable(mapa, c, angulo)) {
		if (-suelo.cerca > (c.ysp >> SUBPIXEL_SHIFT) + LANDING_SANITY_MARGIN) {
			return;
		}
		angulo = 0;
	}
	c.y_sub += suelo.cerca * SUBPIXELS_PER_PIXEL;
	c.ground_angle = angulo;
	posa(mapa, c, a, v);
	c.ysp = 0;
	c.gsp = c.xsp;
}

void aterriza(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, int64_t distancia, int64_t angulo,
		Avisos &v) {
	if (es_empinada(angulo) && !transitable(mapa, c, angulo)) {
		if (aparta_del_borde(mapa, c)) {
			return;
		}
		angulo = 0;
	}
	c.y_sub += distancia * SUBPIXELS_PER_PIXEL;
	c.ground_angle = angulo;
	posa(mapa, c, a, v);
	if (((angulo + LANDING_STEEP_OFFSET) & LANDING_STEEP_MASK) != 0) {
		c.xsp = 0;
		if (c.ysp > LANDING_STEEP_YSP_CAP) {
			c.ysp = LANDING_STEEP_YSP_CAP;
		}
		c.gsp = angulo < ANGLE_HALF_TURN ? c.ysp : -c.ysp;
		resbala_por_pared(c, e);
	} else if (((angulo + LANDING_SLOPE_OFFSET) & LANDING_SLOPE_MASK) != 0) {
		c.ysp >>= 1;
		c.gsp = angulo < ANGLE_HALF_TURN ? c.ysp : -c.ysp;
	} else {
		c.ysp = 0;
		c.gsp = c.xsp;
	}
}

void resbala_por_pared(Cuerpo &c, const Entrada &e) {
	const bool contra = c.gsp < 0 ? e.right : e.left;
	if (c.gsp == 0 || !contra) {
		return;
	}
	c.move_lock = std::max<int64_t>(c.move_lock, LANDING_WALL_SLIDE_LOCK);
	c.facing_left = c.gsp < 0;
}

void posa(const Mapa &mapa, Cuerpo &c, const Ajustes &a, Avisos &v) {
	if (c.rolling && !c.in_roll_tunnel && cabe_de_pie(mapa, c)) {
		ponte_de_pie(c);
	}
	c.grounded = true;
	c.pushing = false;
	c.jumping = false;
	c.rolljumping = false;
	c.chain_bonus = 0;
	c.spring_launched = false;
	v.anota(Aviso::ATERRIZA);
	if (a.caja_al_aterrizar) {
		restaura_caja(mapa, c);
	}
}

void restaura_caja(const Mapa &mapa, Cuerpo &c) {
	const int64_t crece = c.alto_personaje - c.height_radius;
	if (crece <= 0) {
		return;
	}
	radios_de_pie(c);
	c.y_sub -= crece * SUBPIXELS_PER_PIXEL;
	if (par_techo(mapa, c, c.pixel_x(), c.pixel_y(), c.width_radius, c.height_radius).cerca < 0) {
		c.rolling = true;
		radios_rodando(c);
		c.y_sub += bajada_al_rodar(c);
	}
}

} // namespace cosmic
