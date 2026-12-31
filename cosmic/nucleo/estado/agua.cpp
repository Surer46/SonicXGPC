#include "estado/agua.h"

namespace cosmic::estado {

void agua_actualiza(Cuerpo &c, EstadoAgua &ag, EstadoSalud &s, bool hay_agua, int64_t nivel_y, AvisosEstado &v) {
	if (!hay_agua) {
		return;
	}
	if (nivel_y >= c.pixel_y()) {
		if (!ag.underwater) {
			return;
		}
		ag.underwater = false;
		ag.air_left = constantes::AIR_START;
		c.ysp <<= constantes::UW_EXIT_YSP_SHIFT;
		if (c.ysp != 0) {
			if (c.ysp <= -constantes::UW_EXIT_YSP_CAP) {
				c.ysp = -constantes::UW_EXIT_YSP_CAP;
			}
			v.anota(AvisoEstado::SALPICADURA_SALE);
			v.anota(AvisoEstado::SUENA_SALPICADURA);
		}
		return;
	}
	if (ag.underwater) {
		return;
	}
	ag.underwater = true;
	if (s.shield == EstadoSalud::ESCUDO_FUEGO || s.shield == EstadoSalud::ESCUDO_RAYO) {
		const int64_t apagado = s.shield;
		salud_pon_escudo(s, EstadoSalud::ESCUDO_NINGUNO, v);
		v.anota(AvisoEstado::SUENA_ESCUDO_APAGADO);
		if (apagado == EstadoSalud::ESCUDO_RAYO) {
			v.anota(AvisoEstado::EFECTO_ESCUDO_APAGADO, 0, 0, 0, c.facing_left);
		}
	}
	ag.air_left = constantes::AIR_START;
	c.xsp >>= constantes::UW_ENTRY_XSP_SHIFT;
	c.ysp >>= constantes::UW_ENTRY_YSP_SHIFT;
	if (c.ysp != 0) {
		v.anota(AvisoEstado::SALPICADURA_ENTRA);
		v.anota(AvisoEstado::SUENA_SALPICADURA);
	}
}

void agua_cuenta_aire(Cuerpo &c, EstadoAgua &ag, EstadoSalud &s, AvisosEstado &v) {
	if (ag.drown_timer != 0) {
		ag.drown_timer -= 1;
		if (ag.drown_timer == 0) {
			Ajustes a;
			a.bajo_agua = ag.underwater;
			salud_pon_muerto(s, a, ag.drowning, true, v);
			return;
		}
		c.x_sub += c.xsp;
		c.y_sub += c.ysp;
		c.ysp += constantes::DROWN_GRAVITY;
		return;
	}
	if (s.dead || !ag.underwater) {
		return;
	}
	if (s.shield == EstadoSalud::ESCUDO_BURBUJA) {
		ag.air_left = constantes::AIR_START;
		ag.air_timer = constantes::AIR_SECOND_RELOAD;
		ag.air_number_timer = 0;
		return;
	}
	ag.air_timer -= 1;
	if (ag.air_timer >= 0) {
		return;
	}
	ag.air_timer = constantes::AIR_SECOND_RELOAD;
	const int64_t a = ag.air_left;
	bool number = false;
	if (a == constantes::AIR_WARNING_1 || a == constantes::AIR_WARNING_2 || a == constantes::AIR_WARNING_3) {
		v.anota(AvisoEstado::AVISO_AIRE);
		v.anota(AvisoEstado::SUENA_AIRE_CAMPANAS);
	} else if (a <= constantes::AIR_COUNTDOWN_START) {
		ag.air_number_timer -= 1;
		if (ag.air_number_timer < 0) {
			ag.air_number_timer = constantes::AIR_NUMBER_INTERVAL;
			number = true;
		}
	}
	ag.air_left = a - 1;
	if (ag.air_left < 0) {
		agua_ahoga(c, ag, v);
		return;
	}
	if (number && ag.air_left < constantes::AIR_COUNTDOWN_START) {
		v.anota(AvisoEstado::CUENTA_AIRE, ag.air_left >> 1);
	}
}

void agua_ahoga(Cuerpo &c, EstadoAgua &ag, AvisosEstado &v) {
	ag.drowning = true;
	v.anota(AvisoEstado::CANCELA_HABILIDAD_ESCUDO);
	ag.drown_timer = constantes::DROWN_FREEZE_FRAMES;
	ag.air_left = constantes::AIR_START;
	c.pushing = false;
	c.rolljumping = false;
	c.jumping = false;
	c.grounded = false;
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
	v.anota(AvisoEstado::AHOGADO);
	v.anota(AvisoEstado::SUENA_AHOGO);
}

bool agua_puede_respirar(const EstadoAgua &ag, const EstadoSalud &s, const EstadoHielo &h) {
	return !s.dead && !ag.drowning && !s.hurt && !h.frozen && s.shield != EstadoSalud::ESCUDO_BURBUJA;
}

void agua_respira(Cuerpo &c, EstadoAgua &ag, AvisosEstado &v) {
	ag.air_left = constantes::AIR_START;
	ag.air_timer = constantes::AIR_SECOND_RELOAD;
	ag.air_number_timer = 0;
	v.anota(AvisoEstado::CANCELA_PERSONAJE);
	v.anota(AvisoEstado::CANCELA_HABILIDAD_ESCUDO);
	c.rolling = false;
	c.jumping = false;
	c.rolljumping = false;
	c.spindash = false;
	c.grounded = false;
	c.on_object = false;
	v.anota(AvisoEstado::SUELTA_OBJETO);
	radios_de_pie(c);
	c.xsp = (c.xsp * constantes::BREATHE_XSP_NUM) / constantes::BREATHE_XSP_DEN;
	c.ysp = constantes::BREATHE_YSP;
	v.anota(AvisoEstado::SUENA_RESPIRAR);
}

} // namespace cosmic::estado
