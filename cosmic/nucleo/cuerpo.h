// Estado del jugador que leen o escriben el terreno (player/terrain/) y los
// movimientos (player/moves/), los ajustes que rellena quien llama y lo de
// player.gd que comparten todos: radios, levantarse y límites del nivel. El
// significado de cada dato está en player.gd; aquí solo se agrupa.
#pragma once
#include <array>
#include <cstdint>
#include "constantes.h"

namespace cosmic {

struct Cuerpo {
	int64_t x_sub = 0;
	int64_t y_sub = 0;
	int64_t xsp = 0;
	int64_t ysp = 0;
	int64_t gsp = 0;
	int64_t ground_angle = 0;
	bool grounded = true;
	bool pushing = false;
	bool rolling = false;
	bool on_object = false;
	int64_t capa = 0; // collision_layer_index
	int64_t width_radius = 0;
	int64_t height_radius = 0;
	int64_t ancho_personaje = 0; // character.width_radius
	int64_t alto_personaje = 0; // character.height_radius
	int64_t stand_rise = 0; // lo que sube el centro al ponerse de pie
	std::array<int64_t, 2> ranuras{ constantes::SENSOR_ANGLE_INIT, constantes::SENSOR_ANGLE_INIT }; // _angle_slots
	std::array<int64_t, 2> cruzados{ constantes::FLAGGED_ANGLE, constantes::FLAGGED_ANGLE }; // crossed_angles
	// Solo para el equilibrio.
	int64_t move_lock = 0;
	bool spindash = false;
	bool drowning = false;
	int64_t balance = 0;
	// Solo para los movimientos.
	int64_t ancho_rodando = 0; // character.roll_width_radius
	int64_t alto_rodando = 0; // character.roll_height_radius
	bool jumping = false;
	bool rolljumping = false;
	bool facing_left = false;
	bool skidding = false;
	bool ducking = false;
	int64_t spindash_counter = 0;
	int64_t horiz_scroll_delay = 0;
	bool in_roll_tunnel = false;
	int64_t chain_bonus = 0;
	bool spring_launched = false;
	bool fell_out = false;

	int64_t pixel_x() const { return x_sub >> constantes::SUBPIXEL_SHIFT; }
	int64_t pixel_y() const { return y_sub >> constantes::SUBPIXEL_SHIFT; }
};

// Lo que el núcleo no sabe: personaje, forma Super, agua, objetos y nivel. Quien
// llama lo rellena antes de cada llamada, y otra vez después de cada corte.
struct Ajustes {
	bool bajo_agua = false; // underwater
	bool zapatillas = false; // speed_shoes
	bool super_activo = false; // super_form.active
	int64_t super_tope = 0; // character.super_top_speed
	int64_t super_acel = 0; // character.super_accel
	int64_t super_freno = 0; // character.super_decel
	int64_t super_tope_agua = 0; // character.super_uw_top_speed
	int64_t super_acel_agua = 0; // character.super_uw_accel
	int64_t super_freno_agua = 0; // character.super_uw_decel
	int64_t fuerza_salto = 0; // character.jump_force
	int64_t fuerza_salto_agua = 0; // character.uw_jump_force
	int64_t fuerza_salto_super = 0; // character.super_jump_force()
	bool pluma = false; // feather
	bool tabla = false; // board.riding
	// Sobre un objeto (on_object): balance que le toca por standing_on, con la
	// fórmula de PlayerTerrain.update_balance (0 si no hay objeto).
	int64_t balance_objeto = 0;
	int64_t limite_izquierdo = 0; // level_left
	int64_t borde_derecho = 0; // level_right, o width_px del mapa si es -1
	int64_t borde_inferior = 0; // level_bottom, o height_px del mapa si es -1
	bool mata_al_caer = false; // driven_by_level
	bool mira_rampas = false; // ramp_query.is_valid()
	// El personaje tiene encogida la caja por una habilidad que termina al
	// aterrizar: su land() la restaura (planeo o pared de Knuckles activos).
	bool caja_al_aterrizar = false;
};

// Lo que sube el centro al ponerse de pie (Player.stand_rise). stand_rise se
// guarda porque lo leen los sensores: cada cambio de radios lo pone al día.
inline void pon_radios(Cuerpo &c, int64_t ancho, int64_t alto) {
	c.width_radius = ancho;
	c.height_radius = alto;
	c.stand_rise = c.alto_personaje - alto;
}

inline void radios_de_pie(Cuerpo &c) {
	pon_radios(c, c.ancho_personaje, c.alto_personaje);
}

inline void radios_rodando(Cuerpo &c) {
	pon_radios(c, c.ancho_rodando, c.alto_rodando);
}

// Player.roll_y_shift, en subpíxeles.
inline int64_t bajada_al_rodar(const Cuerpo &c) {
	return (c.alto_personaje - c.alto_rodando) * constantes::SUBPIXELS_PER_PIXEL;
}

// Player.stand_up: deja de rodar sin mover los pies.
inline void ponte_de_pie(Cuerpo &c) {
	const int64_t subida = c.alto_personaje - c.height_radius;
	c.rolling = false;
	radios_de_pie(c);
	c.y_sub -= subida * constantes::SUBPIXELS_PER_PIXEL;
}

// Player.level_bound. true: quien llama tiene que ejecutar PlayerHealth.kill
// antes de seguir.
inline bool limite_nivel(Cuerpo &c, const Ajustes &a) {
	const int64_t px = (c.x_sub + c.xsp) >> constantes::SUBPIXEL_SHIFT;
	const int64_t izquierda = a.limite_izquierdo + constantes::LEVEL_BOUND_LEFT_MARGIN;
	const int64_t derecha = a.borde_derecho + constantes::LEVEL_BOUND_RIGHT_MARGIN;
	if (px < izquierda || px >= derecha) {
		c.x_sub = (px < izquierda ? izquierda : derecha) * constantes::SUBPIXELS_PER_PIXEL;
		c.xsp = 0;
		c.gsp = 0;
	}
	if (c.pixel_y() > a.borde_inferior + constantes::LEVEL_BOUND_BOTTOM_MARGIN) {
		c.fell_out = true;
		return a.mata_al_caer;
	}
	return false;
}

} // namespace cosmic
