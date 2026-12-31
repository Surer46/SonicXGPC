#include "estado/tabla.h"
#include "constantes.h"
#include "jugador_terreno.h"
#include "movimiento_aire.h"

namespace cosmic::estado {

void tabla_reinicia(EstadoTabla &tb) {
	tb.riding = false;
	tb.fell = false;
	tb.dropped = false;
	tb.trick_ticks = 0;
}

void tabla_monta(const Mapa &mapa, Cuerpo &c, EstadoTabla &tb, AvisosEstado &v) {
	tb.riding = true;
	v.anota(AvisoEstado::CANCELA_CARGA);
	c.spindash = false;
	c.spindash_counter = 0;
	c.ducking = false;
	c.skidding = false;
	c.facing_left = false;
	if (c.grounded && c.rolling && cabe_de_pie(mapa, c)) {
		ponte_de_pie(c);
	}
}

Entrada tabla_filtra(const Entrada &e) {
	Entrada out;
	out.jump_pressed = e.jump_pressed;
	out.jump_held = e.jump_held;
	out.swap_pressed = e.swap_pressed;
	return out;
}

int64_t tabla_velocidad(const Cuerpo &c) {
	return c.grounded ? c.gsp : c.xsp;
}

void tabla_pon_velocidad(Cuerpo &c, int64_t valor) {
	if (c.grounded) {
		c.gsp = valor;
	} else {
		c.xsp = valor;
	}
}

int64_t tabla_grados_pendiente(const Cuerpo &c) {
	if (!c.grounded) {
		return 0;
	}
	return ((0x100 - c.ground_angle) & 0xFF) * 360 / 0x100;
}

void tabla_conduce(Cuerpo &c) {
	int64_t speed = tabla_velocidad(c);
	if (speed < constantes::PP_SNOW_MIN_SPEED) {
		speed += constantes::PP_SNOW_PUSH;
	}
	if (speed > constantes::PP_SNOW_MAX_SPEED) {
		speed = constantes::PP_SNOW_RESET_SPEED;
	}
	const int64_t degrees = tabla_grados_pendiente(c);
	if (speed > 0 && degrees > 0 && degrees < constantes::PP_SNOW_UPHILL_END_DEG) {
		speed -= constantes::PP_SNOW_UPHILL_DRAG;
	}
	tabla_pon_velocidad(c, speed);
}

void tabla_inicia_truco(Cuerpo &c, EstadoTabla &tb) {
	if (!tb.riding || tb.trick_ticks > 0 || tabla_velocidad(c) <= constantes::PP_SNOW_TRICK_MIN_SPEED) {
		return;
	}
	tb.trick_ticks = constantes::PP_SNOW_TRICK_TICKS;
	tabla_pon_velocidad(c, tabla_velocidad(c) * constantes::PP_SNOW_TRICK_BOOST_PERCENT / 100);
}

bool tabla_cae(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoTabla &tb, bool dead, AvisosEstado &v) {
	if (!tb.riding || dead || tabla_velocidad(c) <= 0) {
		return false;
	}
	tb.riding = false;
	tb.fell = true;
	tb.dropped = true;
	tb.trick_ticks = 0;
	Avisos av;
	posa(mapa, c, a, av);
	traduce_avisos(av, v);
	c.grounded = false;
	c.gsp = 0;
	c.xsp = constantes::PP_SNOW_FALL_XSP;
	c.ysp = constantes::PP_SNOW_FALL_YSP;
	v.anota(AvisoEstado::SUENA_TABLA_CAIDA);
	return true;
}

void tabla_avanza_truco(const Cuerpo &c, EstadoTabla &tb) {
	if (!tb.riding) {
		return;
	}
	if (tb.trick_ticks > 0) {
		tb.trick_ticks -= 1;
		if (c.grounded && c.ysp >= 0) {
			tb.trick_ticks = 0;
		}
	}
}

} // namespace cosmic::estado
