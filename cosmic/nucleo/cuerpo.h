// Estado del jugador que leen o escriben los archivos de terreno de Player
// (player/terrain/ y la tracción). El significado de cada dato está en
// player.gd; aquí solo se agrupa.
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

	int64_t pixel_x() const { return x_sub >> constantes::SUBPIXEL_SHIFT; }
	int64_t pixel_y() const { return y_sub >> constantes::SUBPIXEL_SHIFT; }
};

} // namespace cosmic
