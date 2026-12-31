#include "personajes/vuelo.h"
#include "movimiento_rodar.h"

namespace cosmic {
using namespace constantes;

void Vuelo::intenta(Turno &t) {
	Cuerpo &c = t.c;
	if (activo || lanzado || !c.jumping) {
		return;
	}
	const int64_t tope = t.a.bajo_agua ? UW_JUMP_RELEASE_CAP : JUMP_RELEASE_CAP;
	if (c.ysp < -tope) {
		return;
	}
	if (c.rolling) {
		const int64_t subida = c.height_radius - c.alto_personaje;
		c.rolling = false;
		radios_de_pie(c);
		c.y_sub += subida * SUBPIXELS_PER_PIXEL;
	}
	c.rolljumping = false;
	activo = true;
	ticks = TAILS_FLY_DURATION_TICKS;
	aleteo = -1;
	suena(t);
}

void Vuelo::paso(Turno &t) {
	Cuerpo &c = t.c;
	if (ticks > 0) {
		ticks -= 1;
	}
	if (aleteo < 0) {
		if (t.e.jump_pressed && c.ysp >= TAILS_FLY_ASCEND_Y_LIMIT && ticks > 0) {
			aleteo = 0;
		}
		// El tick de la pulsación todavía suma gravedad.
		c.ysp += TAILS_FLY_GRAVITY;
	} else if (c.ysp >= TAILS_FLY_ASCEND_Y_LIMIT) {
		c.ysp -= TAILS_FLY_ASCEND_ACCEL;
		aleteo += 1;
		if (aleteo == TAILS_FLY_ASCEND_MAX_TICKS) {
			aleteo = -1;
		}
	} else {
		aleteo = -1;
	}
	if (c.ysp < 0 && c.pixel_y() <= t.d.camara_arriba + TAILS_FLY_TOP_MARGIN_PX) {
		c.ysp = 0;
	}
	suena(t);
}

void Vuelo::cae_en_bola(Turno &t) {
	para(t);
	lanzado = true;
	if (!t.c.rolling) {
		empieza_a_rodar(t.c);
	}
	t.c.ysp = 0;
}

void Vuelo::para(Turno &t) {
	if (!activo) {
		return;
	}
	activo = false;
	ticks = 0;
	aleteo = -1;
	calla(t);
}

Pose Vuelo::pose(const Turno &t) const {
	if (!activo) {
		return Pose::NADA;
	}
	if (t.a.bajo_agua) {
		return ticks > 0 ? Pose::NADO : Pose::NADO_CANSADO;
	}
	return ticks > 0 ? Pose::VUELO : Pose::VUELO_CANSADO;
}

bool Vuelo::sube(const Cuerpo &c) const {
	return activo && c.ysp < 0;
}

void Vuelo::suena(Turno &t) {
	if (t.a.bajo_agua) {
		calla(t);
		return;
	}
	const Muestra toca = ticks > 0 ? Muestra::VUELO : Muestra::CANSADO;
	if (muestra != toca) {
		calla(t);
	}
	if ((t.d.tick + TAILS_FLY_SFX_PHASE) % TAILS_FLY_SFX_INTERVAL == 0) {
		muestra = toca;
		if (toca == Muestra::VUELO) {
			t.v.reinicia(Aviso::PARA_VUELO, Aviso::SUENA_VUELO);
		} else {
			t.v.reinicia(Aviso::PARA_CANSADO, Aviso::SUENA_CANSADO);
		}
	}
}

void Vuelo::calla(Turno &t) {
	if (muestra == Muestra::NINGUNA) {
		return;
	}
	t.v.anota(muestra == Muestra::VUELO ? Aviso::PARA_VUELO : Aviso::PARA_CANSADO);
	muestra = Muestra::NINGUNA;
}

} // namespace cosmic
