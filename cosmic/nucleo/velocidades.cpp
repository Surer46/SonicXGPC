#include "velocidades.h"

namespace cosmic {
using namespace constantes;

int64_t velocidad_tope(const Ajustes &a) {
	if (a.super_activo) {
		return a.bajo_agua ? a.super_tope_agua : a.super_tope;
	}
	return a.bajo_agua ? UW_TOP_SPEED : (a.zapatillas ? SHOES_TOP_SPEED : TOP_SPEED);
}

int64_t aceleracion(const Ajustes &a) {
	if (a.super_activo) {
		return a.bajo_agua ? a.super_acel_agua : a.super_acel;
	}
	return a.bajo_agua ? UW_ACCEL : (a.zapatillas ? SHOES_ACCEL : ACCEL);
}

int64_t frenado(const Ajustes &a) {
	if (a.super_activo) {
		return a.bajo_agua ? a.super_freno_agua : a.super_freno;
	}
	return a.bajo_agua ? UW_DECEL : (a.zapatillas ? SHOES_DECEL : DECEL);
}

int64_t friccion_suelo(const Ajustes &a) {
	if (a.super_activo) {
		return aceleracion(a);
	}
	return a.bajo_agua ? UW_FRICTION : (a.zapatillas ? SHOES_FRICTION : FRICTION);
}

int64_t aceleracion_aire(const Ajustes &a) {
	if (a.super_activo) {
		return aceleracion(a) * 2;
	}
	return a.bajo_agua ? UW_AIR_ACCEL : (a.zapatillas ? SHOES_AIR_ACCEL : AIR_ACCEL);
}

int64_t friccion_rodar(const Ajustes &a) {
	return a.bajo_agua ? UW_ROLL_FRICTION : ROLL_FRICTION;
}

} // namespace cosmic
