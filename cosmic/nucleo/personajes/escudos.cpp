#include "personajes/escudos.h"
#include "md_trig.h"

namespace cosmic {
using namespace constantes;

void Escudos::cancela() {
	movimiento = Movimiento::NINGUNO;
	rebote_pendiente = false;
}

void Escudos::reinicia() {
	cancela();
	usado = false;
}

void Escudos::intenta(Turno &t) {
	Cuerpo &c = t.c;
	if (usado || !c.jumping || !t.e.jump_pressed || t.d.invencible || t.a.super_activo || t.d.es_knuckles) {
		return;
	}
	switch (t.d.escudo) {
		case Escudo::FUEGO:
			movimiento = Movimiento::FUEGO;
			c.xsp = c.facing_left ? -SHIELD_FIRE_SPEED : SHIELD_FIRE_SPEED;
			c.ysp = 0;
			c.gsp = c.xsp;
			rastro_x = c.pixel_x();
			rastro_y = c.pixel_y();
			t.v.anota(Aviso::REINICIA_RASTRO);
			c.horiz_scroll_delay = SHIELD_FIRE_CAMERA_DELAY;
			t.v.anota(Aviso::SUENA_ESCUDO_FUEGO);
			t.v.anota(Aviso::EFECTO_FUEGO, c.facing_left);
			break;
		case Escudo::RAYO:
			movimiento = Movimiento::RAYO;
			c.ysp = SHIELD_LIGHTNING_Y_VEL;
			c.jumping = false;
			t.v.anota(Aviso::SUENA_ESCUDO_RAYO);
			t.v.anota(Aviso::EFECTO_RAYO, c.facing_left);
			break;
		case Escudo::AGUA:
			movimiento = Movimiento::BURBUJA;
			c.xsp = 0;
			c.gsp = 0;
			c.ysp = SHIELD_BUBBLE_DIVE_Y_VEL;
			break;
		default:
			return;
	}
	usado = true;
	c.rolljumping = false;
}

void Escudos::aterriza_con_escudo() {
	usado = false;
	if (movimiento == Movimiento::BURBUJA) {
		rebote_pendiente = true;
	} else {
		movimiento = Movimiento::NINGUNO;
	}
}

void Escudos::rebote_de_fuera(const Cuerpo &c) {
	if (movimiento == Movimiento::BURBUJA && !rebote_pendiente && c.ysp < 0) {
		movimiento = Movimiento::NINGUNO;
	}
}

void Escudos::rebota(Turno &t) {
	if (!rebote_pendiente) {
		return;
	}
	cancela();
	Cuerpo &c = t.c;
	const int64_t normal = (c.ground_angle - ANGLE_RIGHT_ANGLE) & 0xFF;
	const int64_t fuerza = t.a.bajo_agua ? SHIELD_BUBBLE_BOUNCE_UW : SHIELD_BUBBLE_BOUNCE;
	c.xsp += (cos_md(normal) * fuerza) >> SUBPIXEL_SHIFT;
	c.ysp += (sin_md(normal) * fuerza) >> SUBPIXEL_SHIFT;
	c.grounded = false;
	c.on_object = false;
	t.v.anota(Aviso::SUELTA_OBJETO);
	c.pushing = false;
	c.jumping = true;
	if (!c.rolling) {
		c.rolling = true;
		radios_rodando(c);
		c.y_sub += bajada_al_rodar(c);
	}
	t.v.anota(Aviso::SUENA_ESCUDO_BURBUJA);
	t.v.anota(Aviso::EFECTO_BURBUJA, c.facing_left);
}

} // namespace cosmic
