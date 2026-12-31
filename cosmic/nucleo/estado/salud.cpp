#include "estado/salud.h"
#include <algorithm>
#include "movimiento_aire.h"

namespace cosmic::estado {

namespace {

bool bajo_fondo(const Ajustes &a, const Cuerpo &c, int64_t margen) {
	return c.pixel_y() > a.borde_inferior + margen;
}

bool bajo_vista(const DatosSalud &d, const Cuerpo &c, int64_t margen) {
	return d.death_view_bottom != -1 && c.pixel_y() > d.death_view_bottom + margen;
}

void reinicia_en_aire(const Mapa &mapa, Cuerpo &c, const Ajustes &a, AvisosEstado &v) {
	Avisos av;
	posa(mapa, c, a, av);
	traduce_avisos(av, v);
	c.grounded = false;
}

} // namespace

void salud_pon_herido(EstadoSalud &s, const EstadoHielo &h, bool valor, AvisosEstado &v) {
	const bool fue_golpe = valor && !s.hurt && !h.ice_knocked;
	s.hurt = valor;
	if (fue_golpe) {
		v.anota(AvisoEstado::SUENA_HURT);
	}
}

void salud_pon_muerto(EstadoSalud &s, const Ajustes &a, bool drowning, bool valor, AvisosEstado &v) {
	const bool murio = valor && !s.dead;
	s.dead = valor;
	if (murio && !drowning) {
		v.anota(a.bajo_agua ? AvisoEstado::SUENA_HURT_AGUA : AvisoEstado::SUENA_HURT);
	}
}

void salud_pon_escudo(EstadoSalud &s, int64_t valor, AvisosEstado &v) {
	if (valor != s.shield) {
		v.anota(AvisoEstado::CANCELA_PERSONAJE);
	}
	s.shield = valor;
}

bool salud_puede_herir(const EstadoSalud &s, const EstadoSuper &sp, bool presentando) {
	return !(s.hurt || s.dead || s.invincible || sp.active || s.invulnerable_time != 0 || presentando);
}

void salud_hiere(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, int64_t src_x, const DatosSalud &d, AvisosEstado &v) {
	if (s.dead || s.hurt || sp.active || d.presentando) {
		return;
	}
	if (h.frozen) {
		hielo_retroceso(mapa, c, a, h, s, v);
		return;
	}
	if (s.shield != EstadoSalud::ESCUDO_NINGUNO) {
		salud_pon_escudo(s, EstadoSalud::ESCUDO_NINGUNO, v);
	} else if (s.rings == 0) {
		salud_mata(mapa, c, a, s, sp, d, v);
		return;
	} else {
		const int64_t count = std::min(s.rings, constantes::LOST_RINGS_MAX);
		s.rings = 0;
		v.anota(AvisoEstado::PIERDE_ANILLOS, count, c.pixel_x(), c.pixel_y());
	}
	salud_pon_herido(s, h, true, v);
	reinicia_en_aire(mapa, c, a, v);
	if (a.bajo_agua) {
		c.ysp = constantes::UW_HURT_Y_VEL;
		c.xsp = -constantes::UW_HURT_X_VEL;
	} else {
		c.ysp = constantes::HURT_Y_VEL;
		c.xsp = -constantes::HURT_X_VEL;
	}
	if (c.pixel_x() >= src_x) {
		c.xsp = -c.xsp;
	}
	c.gsp = 0;
	s.invulnerable_time = constantes::INVULNERABLE_TIME;
}

bool salud_toca_hiere2(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, int64_t src_x, const DatosSalud &d, AvisosEstado &v) {
	if (!salud_puede_herir(s, sp, d.presentando)) {
		return false;
	}
	c.y_sub -= c.ysp;
	salud_hiere(mapa, c, a, s, sp, h, src_x, d, v);
	return true;
}

bool salud_toca_hiere(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, int64_t src_x, const DatosSalud &d, AvisosEstado &v) {
	if (!salud_puede_herir(s, sp, d.presentando)) {
		return false;
	}
	salud_hiere(mapa, c, a, s, sp, h, src_x, d, v);
	return true;
}

void salud_mata(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		const DatosSalud &d, AvisosEstado &v) {
	if (s.dead || d.presentando) {
		return;
	}
	salud_pon_escudo(s, EstadoSalud::ESCUDO_NINGUNO, v);
	s.invincible = false;
	s.speed_shoes = false;
	s.feather = false;
	s.hurt = false;
	salud_pon_muerto(s, a, d.drowning, true, v);
	super_revierte(sp, v);
	reinicia_en_aire(mapa, c, a, v);
	c.ysp = constantes::DEATH_Y_VEL;
	c.xsp = 0;
	c.gsp = 0;
}

void salud_paso_rutina(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, Mirada &m, const DatosSalud &d, AvisosEstado &v, const Entrada &e) {
	if (s.gone) {
		salud_paso_fuera(s);
		return;
	}
	if (s.dead) {
		if (bajo_fondo(a, c, constantes::DEATH_GONE_MARGIN) || bajo_vista(d, c, constantes::DEATH_GONE_MARGIN)) {
			salud_gasta_vida(s);
		}
		c.x_sub += c.xsp;
		c.y_sub += c.ysp;
		c.ysp += constantes::DEATH_GRAVITY;
		mirada_registra(m, c);
		return;
	}
	// _hurt_step
	c.x_sub += c.xsp;
	c.y_sub += c.ysp;
	c.ysp += a.bajo_agua ? constantes::UW_HURT_GRAVITY : constantes::HURT_GRAVITY;
	if (bajo_fondo(a, c, constantes::LEVEL_BOUND_BOTTOM_MARGIN)) {
		salud_mata(mapa, c, a, s, sp, d, v);
	} else {
		Avisos av;
		choca_en_aire(mapa, c, e, a, c.x_sub, av);
		traduce_avisos(av, v, &m);
		if (c.grounded) {
			c.xsp = 0;
			c.ysp = 0;
			c.gsp = 0;
			salud_pon_herido(s, h, false, v);
			s.invulnerable_time = h.ice_knocked ? 0 : constantes::INVULNERABLE_TIME;
			h.ice_knocked = false;
			c.spindash = false;
		}
	}
	if (limite_nivel(c, a)) {
		salud_mata(mapa, c, a, s, sp, d, v);
	}
	mirada_registra(m, c);
}

void salud_temporizadores(EstadoSalud &s) {
	if (s.invulnerable_time > 0) {
		s.invulnerable_time -= 1;
	}
	if (s.invincible && s.invincibility_time > 0) {
		s.invincibility_time -= 1;
		if (s.invincibility_time == 0) {
			s.invincible = false;
		}
	}
	if (s.speed_shoes && s.speedshoes_time > 0) {
		s.speedshoes_time -= 1;
		if (s.speedshoes_time == 0) {
			s.speed_shoes = false;
		}
	}
	if (s.feather && s.feather_time > 0) {
		s.feather_time -= 1;
		if (s.feather_time == 0) {
			s.feather = false;
		}
	}
}

void salud_da_invencibilidad(EstadoSalud &s) {
	s.invincible = true;
	s.invincibility_time = constantes::INVINCIBILITY_TIME;
}

void salud_da_zapatillas(EstadoSalud &s) {
	s.speed_shoes = true;
	s.speedshoes_time = constantes::SPEEDSHOES_TIME;
}

void salud_da_pluma(EstadoSalud &s) {
	s.feather = true;
	s.feather_time = constantes::FEATHER_TIME;
}

void salud_reaparece(Cuerpo &c, EstadoSalud &s, int64_t &air_left, bool &underwater, bool &drowning,
		int64_t x, int64_t y, AvisosEstado &v) {
	s.dead = false;
	s.gone = false;
	s.hurt = false;
	drowning = false;
	c.fell_out = false;
	s.time_over = false;
	s.restart_countdown = 0;
	s.rings = 0;
	salud_pon_escudo(s, EstadoSalud::ESCUDO_NINGUNO, v);
	s.invulnerable_time = 0;
	s.invincible = false;
	s.invincibility_time = 0;
	s.speed_shoes = false;
	s.speedshoes_time = 0;
	s.feather = false;
	s.feather_time = 0;
	underwater = false;
	air_left = constantes::AIR_START;
	c.on_object = false;
	v.anota(AvisoEstado::SUELTA_OBJETO);
	if (c.rolling) {
		c.rolling = false;
		radios_de_pie(c);
	}
	c.grounded = true;
	c.jumping = false;
	c.rolljumping = false;
	c.pushing = false;
	c.ducking = false;
	c.spindash = false;
	c.spindash_counter = 0;
	v.anota(AvisoEstado::REINICIA_HABILIDADES);
	c.move_lock = 0;
	c.ground_angle = 0;
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
	c.x_sub = x << constantes::SUBPIXEL_SHIFT;
	c.y_sub = y << constantes::SUBPIXEL_SHIFT;
}

void salud_gasta_vida(EstadoSalud &s) {
	s.gone = true;
	s.restart_countdown = constantes::RESTART_COUNTDOWN;
	s.lives -= 1;
	if (s.lives <= 0) {
		s.lives = 0;
		s.game_over = true;
		s.restart_countdown = 0;
	}
}

void salud_paso_fuera(EstadoSalud &s) {
	if (s.restart_countdown > 0) {
		s.restart_countdown -= 1;
	}
}

bool salud_necesita_reaparecer(const EstadoSalud &s) {
	return s.gone && !s.game_over && s.restart_countdown == 0;
}

} // namespace cosmic::estado
