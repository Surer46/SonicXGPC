#include "knuckles/planeo.h"
#include <algorithm>
#include "knuckles/caja.h"
#include "md_trig.h"
#include "movimiento_aire.h"
#include "subpasos.h"
#include "superficie.h"

namespace cosmic {
using namespace constantes;

// Choques de un tick de mueve().
static constexpr int TOCA_SUELO = 1;
static constexpr int TOCA_PARED = 2;

static bool es_llano(int64_t angulo) {
	return ((angulo + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK) == 0;
}

// Knux_DoLevelCollision_CheckRet: los sensores dependen de hacia dónde va. El
// suelo no tiene el margen de aterrizaje de Sonic.
static int choca(const Mapa &mapa, Cuerpo &c, int64_t x0) {
	const int64_t q = (calc_angle(c.xsp, c.ysp) - ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK;
	int toca = 0;
	if (q != ANGLE_QUADRANT_MASK) {
		const int64_t dl = distancia_pared(mapa, c, -1);
		if (dl < 0) {
			c.x_sub -= dl * SUBPIXELS_PER_PIXEL;
			c.xsp = 0;
			toca |= TOCA_PARED;
		}
	}
	if (q != ANGLE_RIGHT_ANGLE) {
		const int64_t dr = distancia_pared(mapa, c, 1);
		if (dr < 0) {
			c.x_sub += dr * SUBPIXELS_PER_PIXEL;
			c.xsp = 0;
			toca |= TOCA_PARED;
		}
	}
	if (q != 0) {
		const int64_t techo = distancia_techo(mapa, c);
		if (techo < 0) {
			if (!empuja_abajo(mapa, c, -techo)) {
				c.x_sub = x0;
				c.xsp = 0;
				toca |= TOCA_PARED;
			}
			c.ysp = std::max<int64_t>(c.ysp, 0);
			return toca;
		}
	}
	if (q == ANGLE_HALF_TURN || (q != 0 && c.ysp < 0)) {
		return toca;
	}
	const Par suelo = suelo_bajo_pies(mapa, c);
	if (suelo.cerca >= 0) {
		return toca;
	}
	int64_t angulo = suelo.angulo;
	if (es_empinada(angulo) && !transitable(mapa, c, angulo)) {
		angulo = 0;
	}
	c.y_sub += suelo.cerca * SUBPIXELS_PER_PIXEL;
	c.ground_angle = angulo;
	c.ysp = 0;
	return toca | TOCA_SUELO;
}

// _move: mueve (dx, dy) en subpasos, chocando en cada uno.
static int mueve(const Mapa &mapa, Cuerpo &c, int64_t dx, int64_t dy) {
	const int64_t pasos = numero_subpasos(dx, dy);
	int toca = 0;
	for (int64_t i = 0; i < pasos; i++) {
		const int64_t x0 = c.x_sub;
		c.x_sub += tramo_subpaso(dx, i, pasos);
		c.y_sub += tramo_subpaso(dy, i, pasos);
		toca = choca(mapa, c, x0);
		if (toca != 0) {
			break;
		}
	}
	return toca;
}

// PlayerAir.reset_on_floor. posa solo avisa ATERRIZA, y ese land() no haría
// nada: el planeo ya se dejó. Por eso el aviso se descarta.
static void aterriza_de_pie(Turno &t) {
	Avisos propios;
	posa(t.mapa, t.c, sin_atajo(t.a), propios);
}

void Planeo::intenta(Turno &t) {
	Cuerpo &c = t.c;
	if (estado != Estado::NADA || !c.jumping) {
		return;
	}
	const int64_t tope = t.a.bajo_agua ? UW_JUMP_RELEASE_CAP : JUMP_RELEASE_CAP;
	if (c.ysp < -tope) {
		return;
	}
	estado = Estado::PLANEA;
	recupera = Pose::NADA;
	c.rolling = false;
	c.rolljumping = false;
	// La caja de planeo cabe en la de bola salvo a lo ancho: los sensores de
	// pared del primer tick la sacan.
	pon_radios(c, GLIDE_WIDTH_RADIUS, GLIDE_HEIGHT_RADIUS);
	c.ysp = std::max<int64_t>(c.ysp + GLIDE_START_Y_ADD, 0);
	c.gsp = GLIDE_START_SPEED;
	c.xsp = c.facing_left ? -GLIDE_START_SPEED : GLIDE_START_SPEED;
	giro = c.facing_left ? GLIDE_TURN_LEFT : 0;
	c.ground_angle = 0;
}

Corte Planeo::paso(Turno &t, Escalada &pared) {
	switch (estado) {
		case Estado::PLANEA:
			return planea(t, pared);
		case Estado::CAE:
			return cae_paso(t);
		case Estado::DESLIZA:
			return desliza(t);
		default:
			return Corte::FIN;
	}
}

void Planeo::sigue(Turno &t, Escalada &pared) {
	const Resto r = resto;
	resto = Resto::NADA;
	switch (r) {
		case Resto::PLANEA:
			planea_sigue(t, pared);
			break;
		case Resto::CAE:
			cae_sigue(t);
			break;
		case Resto::DESLIZA:
			desliza_sigue(t);
			break;
		default:
			break;
	}
}

void Planeo::para(Turno &t) {
	if (estado == Estado::NADA) {
		return;
	}
	estado = Estado::NADA;
	restaura_radios(t.mapa, t.c, t.c.grounded);
}

void Planeo::caduca_recuperacion(const Turno &t) {
	if (!t.c.grounded || t.c.move_lock == 0 || t.d.muerto || t.d.herido) {
		recupera = Pose::NADA;
	}
}

void Planeo::reinicia(Cuerpo &c) {
	if (estado != Estado::NADA) {
		radios_de_pie(c);
	}
	estado = Estado::NADA;
	recupera = Pose::NADA;
}

bool Planeo::ataca() const {
	return estado == Estado::PLANEA || estado == Estado::DESLIZA;
}

Pose Planeo::pose() const {
	switch (estado) {
		case Estado::PLANEA:
			return Pose::PLANEO;
		case Estado::CAE:
			return Pose::CAIDA_PLANEO;
		case Estado::DESLIZA:
			return Pose::DESLIZA;
		default:
			return recupera;
	}
}

Corte Planeo::planea(Turno &t, Escalada &pared) {
	Cuerpo &c = t.c;
	// Un jefe golpeado invierte las velocidades (Touch_Enemy): con la gsp
	// negativa, Knuckles rebota y cae.
	if (c.gsp < 0) {
		c.facing_left = c.xsp >= 0;
		cae(t);
		return cae_paso(t);
	}
	velocidad(t);
	if (limite_nivel(c, t.a)) {
		resto = Resto::PLANEA;
		return Corte::MATAR;
	}
	planea_sigue(t, pared);
	return Corte::FIN;
}

void Planeo::planea_sigue(Turno &t, Escalada &pared) {
	Cuerpo &c = t.c;
	const int toca = mueve(t.mapa, c, c.xsp, c.ysp);
	if (toca & TOCA_SUELO) {
		toca_suelo(t);
	} else if (toca & TOCA_PARED) {
		toca_pared(t, pared);
	} else if (!t.e.jump_held) {
		c.facing_left = c.xsp < 0;
		c.xsp >>= GLIDE_RELEASE_X_SHIFT;
		cae(t);
	}
}

// Knuckles_Move_Glide: aceleración, giro, paracaídas y tope superior.
void Planeo::velocidad(Turno &t) {
	Cuerpo &c = t.c;
	if (c.gsp < GLIDE_LOW_SPEED_LIMIT) {
		c.gsp += GLIDE_ACCEL_LOW;
	} else if (c.gsp < GLIDE_MAX_SPEED && (giro & (GLIDE_TURN_LEFT - 1)) == 0) {
		c.gsp += GLIDE_ACCEL;
	}
	gira(t.e);
	c.xsp = (cos_md(giro) * c.gsp) >> SUBPIXEL_SHIFT;
	c.facing_left = c.xsp < 0;
	if (c.ysp >= GLIDE_SINK_SPEED) {
		c.ysp -= GLIDE_SINK_ACCEL;
	} else {
		c.ysp += GLIDE_SINK_ACCEL;
	}
	if (c.pixel_y() < t.d.camara_arriba + GLIDE_TOP_MARGIN_PX) {
		c.xsp >>= 1;
		c.gsp >>= 1;
	}
}

// Izquierda lleva el ángulo a $80 y derecha a 0, por el lado en que ya gira; sin
// dirección se completa la media vuelta empezada.
void Planeo::gira(const Entrada &e) {
	int64_t a = giro;
	if (e.left && a != GLIDE_TURN_LEFT) {
		if (a > GLIDE_TURN_LEFT) {
			a = 0x100 - a;
		}
		a += GLIDE_TURN_STEP;
	} else if (e.right && a != 0) {
		if (a < GLIDE_TURN_LEFT) {
			a = 0x100 - a;
		}
		a += GLIDE_TURN_STEP;
	} else if ((a & (GLIDE_TURN_LEFT - 1)) != 0) {
		a += GLIDE_TURN_STEP;
	}
	giro = a & 0xFF;
}

// Knux_Gliding_HitFloor: en llano se desliza; en pendiente aterriza corriendo.
void Planeo::toca_suelo(Turno &t) {
	Cuerpo &c = t.c;
	c.facing_left = c.xsp < 0;
	if (es_llano(c.ground_angle)) {
		estado = Estado::DESLIZA;
		return;
	}
	// S3K pone x_vel = ground_vel, que es positiva también hacia la izquierda:
	// aquí conserva el sentido del planeo.
	const int64_t corre = c.gsp * ((c.xsp > 0) - (c.xsp < 0));
	para_en_suelo(t);
	c.xsp = corre;
	c.gsp = corre;
}

// Termina sobre el suelo, subiendo el centro para que los pies no se muevan.
void Planeo::para_en_suelo(Turno &t) {
	estado = Estado::NADA;
	restaura_radios(t.mapa, t.c, true);
	aterriza_de_pie(t);
}

// Knuckles_Gliding_HitWall: la pared del lado al que gira el planeo. Se agarra
// con la caja de planeo o, si no puede, cae.
void Planeo::toca_pared(Turno &t, Escalada &pared) {
	const int64_t lado = ((giro + ANGLE_RIGHT_ANGLE) & 0xFF) < ANGLE_HALF_TURN ? 1 : -1;
	if (pared.intenta_agarrar(t, lado)) {
		estado = Estado::NADA;
		return;
	}
	cae(t);
}

// Caída sin planeo: al soltar, al fallar el agarre o al soltarse de la pared.
void Planeo::cae(Turno &t) {
	estado = Estado::CAE;
	t.c.jumping = false;
	restaura_radios(t.mapa, t.c, false);
}

// Knuckles_Fall_From_Glide: se mueve con la velocidad anterior y choca con la
// nueva (control aéreo y gravedad).
Corte Planeo::cae_paso(Turno &t) {
	if (limite_nivel(t.c, t.a)) {
		resto = Resto::CAE;
		return Corte::MATAR;
	}
	cae_sigue(t);
	return Corte::FIN;
}

void Planeo::cae_sigue(Turno &t) {
	Cuerpo &c = t.c;
	const int64_t dx = c.xsp;
	const int64_t dy = c.ysp;
	dirige_en_aire(c, t.e, t.a);
	t.v.anota(Aviso::MIRADA_VUELVE);
	frena_en_la_cima(c);
	c.ysp = std::min(c.ysp + gravedad_aire(t.a), MAX_FALL_SPEED);
	if (!(mueve(t.mapa, c, dx, dy) & TOCA_SUELO)) {
		return;
	}
	const bool llano = es_llano(c.ground_angle);
	estado = Estado::NADA;
	c.xsp = 0;
	c.gsp = 0;
	aterriza_de_pie(t);
	if (llano) {
		recupera_con(t, Pose::CAE_DE_PIE);
	}
}

// Knuckles_Sliding: frena mientras se mantiene el salto.
Corte Planeo::desliza(Turno &t) {
	if (limite_nivel(t.c, t.a)) {
		resto = Resto::DESLIZA;
		return Corte::MATAR;
	}
	desliza_sigue(t);
	return Corte::FIN;
}

void Planeo::desliza_sigue(Turno &t) {
	Cuerpo &c = t.c;
	const int64_t dx = c.xsp;
	bool sube = !t.e.jump_held;
	if (!sube) {
		if (c.xsp >= 0) {
			c.xsp -= GLIDE_SLIDE_DECEL;
			sube = c.xsp < 0;
		} else {
			c.xsp += GLIDE_SLIDE_DECEL;
			sube = c.xsp >= 0;
		}
	}
	mueve(t.mapa, c, dx, c.ysp);
	if (sube) {
		levanta(t);
		return;
	}
	const Par suelo = suelo_bajo_pies(t.mapa, c);
	if (suelo.cerca >= GLIDE_SLIDE_MAX_FLOOR_DIST) {
		cae(t);
		return;
	}
	c.y_sub += suelo.cerca * SUBPIXELS_PER_PIXEL;
	c.ground_angle = suelo.angulo;
}

void Planeo::levanta(Turno &t) {
	Cuerpo &c = t.c;
	c.xsp = 0;
	c.ysp = 0;
	c.gsp = 0;
	para_en_suelo(t);
	recupera_con(t, Pose::SE_LEVANTA);
}

void Planeo::recupera_con(Turno &t, Pose vista) {
	t.c.move_lock = GLIDE_LAND_LOCK_FRAMES;
	recupera = vista;
}

} // namespace cosmic
