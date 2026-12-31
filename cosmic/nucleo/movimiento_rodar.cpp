#include "movimiento_rodar.h"
#include <algorithm>
#include <cstdlib>
#include "jugador_terreno.h"
#include "md_trig.h"
#include "movimiento_aire.h"
#include "movimiento_suelo.h"
#include "velocidades.h"

namespace cosmic {
using namespace constantes;

Corte rodar_paso(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v) {
	if (e.jump_pressed && salta(mapa, c, a, v)) {
		return Corte::FIN;
	}
	repele_rodando(c);
	velocidad_rodando(mapa, c, e, a, v);
	t.tope_rodar = true;
	if (limite_nivel(c, a)) {
		t.fase = Tramo::Fase::MOVER;
		return Corte::MATAR;
	}
	return mueve_en_suelo(mapa, c, a, t);
}

void rueda(Cuerpo &c, const Entrada &e, Avisos &v) {
	if (e.left || e.right || !e.down) {
		if (c.move_lock == 0) {
			c.ducking = false;
		}
		return;
	}
	if (c.rolling) {
		return;
	}
	if (std::llabs(c.gsp) < ROLL_MIN_SPEED) {
		if (c.move_lock == 0 && (c.gsp != 0 || c.balance == 0)) {
			c.ducking = !e.up;
		}
		return;
	}
	empieza_a_rodar(c);
	v.reinicia(Aviso::PARA_SPIN, Aviso::SUENA_SPIN);
}

// _curl: devuelve lo que hay que mover el centro para que los pies no se muevan.
static int64_t encoge(Cuerpo &c) {
	c.rolling = true;
	c.ducking = false;
	radios_rodando(c);
	return bajada_al_rodar(c);
}

void empieza_a_rodar(Cuerpo &c) {
	c.y_sub += encoge(c);
}

void empieza_a_rodar_en_superficie(Cuerpo &c) {
	const int64_t modo = c.grounded ? redondea_cuadrante(c.ground_angle) : 0;
	const int64_t bajada = encoge(c);
	if (modo == ANGLE_RIGHT_ANGLE) {
		c.x_sub -= bajada;
	} else if (modo == ANGLE_QUADRANT_MASK) {
		c.x_sub += bajada;
	} else if (modo == ANGLE_HALF_TURN) {
		c.y_sub -= bajada;
	} else {
		c.y_sub += bajada;
	}
}

void repele_rodando(Cuerpo &c) {
	if (((c.ground_angle + SLOPE_RESIST_OFFSET) & 0xFF) >= SLOPE_RESIST_LIMIT) {
		return;
	}
	int64_t d = (sin_md(c.ground_angle) * SLOPE_FACTOR_ROLL_DOWN) >> SUBPIXEL_SHIFT;
	if (c.gsp >= 0) {
		if (d < 0) {
			d >>= ROLL_REPEL_UP_SHIFT;
		}
	} else if (d >= 0) {
		d >>= ROLL_REPEL_UP_SHIFT;
	}
	c.gsp += d;
}

// _push_under_low_ceiling
static void empuja_bajo_techo(Cuerpo &c, const Entrada &e) {
	if (c.gsp != 0 || !c.rolling || c.in_roll_tunnel || c.move_lock != 0) {
		return;
	}
	if (e.left != e.right) {
		c.gsp = e.left ? -ROLL_LOW_CEILING_PUSH : ROLL_LOW_CEILING_PUSH;
		c.facing_left = e.left;
	}
}

void velocidad_rodando(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Avisos &v) {
	friccion_de_rodar(c, e, a);
	para_si_quieto(mapa, c);
	empuja_bajo_techo(c, e);
	v.anota(Aviso::MIRADA_VUELVE);
	c.ysp = (c.gsp * sin_md(c.ground_angle)) >> SUBPIXEL_SHIFT;
	c.xsp = std::clamp((c.gsp * cos_md(c.ground_angle)) >> SUBPIXEL_SHIFT, -ROLL_X_SPEED_CAP, ROLL_X_SPEED_CAP);
	paredes_en_suelo(mapa, c);
}

// _roll_left
static void rueda_izquierda(Cuerpo &c) {
	if (c.gsp <= 0) {
		c.facing_left = true;
		return;
	}
	if (c.gsp < ROLL_DECEL) {
		c.gsp = -ROLL_DECEL_QUIRK_SPEED;
	} else {
		c.gsp -= ROLL_DECEL;
	}
}

// _roll_right
static void rueda_derecha(Cuerpo &c) {
	if (c.gsp >= 0) {
		c.facing_left = false;
		return;
	}
	if (c.gsp >= -ROLL_DECEL) {
		c.gsp = ROLL_DECEL_QUIRK_SPEED;
	} else {
		c.gsp += ROLL_DECEL;
	}
}

void friccion_de_rodar(Cuerpo &c, const Entrada &e, const Ajustes &a) {
	if (c.move_lock == 0) {
		if (e.left) {
			rueda_izquierda(c);
		}
		if (e.right) {
			rueda_derecha(c);
		}
	}
	const int64_t roce = friccion_rodar(a);
	if (c.gsp > 0) {
		c.gsp = std::max<int64_t>(c.gsp - roce, 0);
	} else if (c.gsp < 0) {
		c.gsp = std::min<int64_t>(c.gsp + roce, 0);
	}
}

void para_si_quieto(const Mapa &mapa, Cuerpo &c) {
	if (c.gsp == 0 && !c.in_roll_tunnel && cabe_de_pie(mapa, c)) {
		ponte_de_pie(c);
	}
}

Corte comprueba_spindash(const Mapa &mapa, Cuerpo &c, const Entrada &e, const Ajustes &a, Tramo &t, Avisos &v) {
	if (c.spindash) {
		if (!e.down) {
			c.spindash = false;
			empieza_a_rodar(c);
			c.gsp = SPINDASH_BASE_SPEED + SPINDASH_SPEED_STEP * (c.spindash_counter >> SPINDASH_CHARGE_INDEX_SHIFT);
			c.horiz_scroll_delay = SPINDASH_CAMERA_DELAY_BASE - (((c.gsp - SPINDASH_BASE_SPEED) * 2) & SPINDASH_CAMERA_DELAY_MASK);
			if (c.facing_left) {
				c.gsp = -c.gsp;
			}
			v.anota(Aviso::PARA_SPINDASH);
			v.anota(Aviso::SUENA_SPINDASH_RELEASE);
		} else {
			if (c.spindash_counter != 0) {
				c.spindash_counter -= c.spindash_counter >> SPINDASH_DECAY_SHIFT;
			}
			if (e.jump_pressed) {
				c.spindash_counter = std::min<int64_t>(c.spindash_counter + SPINDASH_CHARGE_ADD, SPINDASH_CHARGE_MAX);
				v.reinicia(Aviso::PARA_SPINDASH, Aviso::SUENA_SPINDASH);
			}
		}
		v.anota(Aviso::MIRADA_VUELVE);
	} else {
		if (!c.ducking || !e.jump_pressed) {
			return Corte::SIGUE;
		}
		c.spindash = true;
		c.spindash_counter = 0;
		c.ducking = false;
		v.reinicia(Aviso::PARA_SPINDASH, Aviso::SUENA_SPINDASH);
	}
	if (limite_nivel(c, a)) {
		t.fase = Tramo::Fase::SPINDASH;
		return Corte::MATAR;
	}
	pos_angulo(mapa, c);
	return Corte::FIN;
}

void entra_en_tunel(Cuerpo &c, Avisos &v) {
	c.in_roll_tunnel = true;
	v.anota(Aviso::CANCELA_CARGA);
	c.spindash = false;
	c.spindash_counter = 0;
	c.ducking = false;
	c.skidding = false;
	if (!c.rolling) {
		empieza_a_rodar_en_superficie(c);
	}
	v.anota(Aviso::SUENA_SPINDASH);
}

void sale_del_tunel(Cuerpo &c, Avisos &v) {
	c.in_roll_tunnel = false;
	v.anota(Aviso::SUENA_DASH);
}

} // namespace cosmic
