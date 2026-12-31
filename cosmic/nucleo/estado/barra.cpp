#include "estado/barra.h"
#include "constantes.h"

namespace cosmic::estado {

namespace {

void agarra_comun(Cuerpo &c, AvisosEstado &v) {
	v.anota(AvisoEstado::REINICIA_TABLA);
	v.anota(AvisoEstado::REINICIA_PERSONAJE);
	c.grounded = false;
	c.on_object = false;
	v.anota(AvisoEstado::SUELTA_OBJETO);
	c.pushing = false;
	c.jumping = false;
	c.rolling = false;
	c.rolljumping = false;
	c.ducking = false;
	c.spindash = false;
	c.spring_launched = false;
	c.gsp = 0;
	c.xsp = 0;
	c.ysp = 0;
	c.ground_angle = 0;
	radios_de_pie(c);
	v.anota(AvisoEstado::SUENA_BARRA_AGARRE);
}

} // namespace

void barra_agarra_rueda(Cuerpo &c, EstadoBarra &b, int32_t wheel_id, int32_t arm, AvisosEstado &v) {
	b.wheel_id = wheel_id;
	b.arm = arm;
	agarra_comun(c, v);
}

void barra_agarra(Cuerpo &c, EstadoBarra &b, int32_t bar_id, AvisosEstado &v) {
	b.bar_id = bar_id;
	agarra_comun(c, v);
}

void barra_suelta(EstadoBarra &b) {
	b.wheel_id = -1;
	b.arm = -1;
	b.bar_id = -1;
}

void barra_paso(Cuerpo &c, const Entrada &e, const Ajustes &a, EstadoBarra &b, AvisosEstado &v) {
	c.xsp = 0;
	if (e.right) {
		c.facing_left = false;
	}
	if (e.left) {
		c.facing_left = true;
	}
	if (!e.jump_pressed) {
		return;
	}
	barra_suelta(b);
	c.grounded = false;
	c.on_object = false;
	v.anota(AvisoEstado::SUELTA_OBJETO);
	c.spring_launched = false;
	if (e.left) {
		c.xsp = -constantes::ROTATE_JUMP_XSP;
	} else if (e.right) {
		c.xsp = constantes::ROTATE_JUMP_XSP;
	}
	c.ysp = a.bajo_agua ? constantes::ROTATE_JUMP_YSP_UNDERWATER : constantes::ROTATE_JUMP_YSP;
	v.anota(AvisoEstado::SUENA_JUMP);
	c.jumping = true;
	c.rolling = true;
	radios_rodando(c);
}

} // namespace cosmic::estado
