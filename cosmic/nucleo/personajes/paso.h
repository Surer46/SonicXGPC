// El tick entero de Player.step con el personaje dentro, para cruzar una sola
// vez. Quien llama ya leyó y filtró la entrada. Quedan fuera los ticks colgado o
// en una rampa, los cambiadores de capa del mapa y lo que solo es dibujo.
#pragma once
#include <cstdint>
#include <vector>
#include "estado/agua.h"
#include "estado/hielo.h"
#include "estado/mirada.h"
#include "estado/salud.h"
#include "estado/super.h"
#include "personajes/tick.h"

namespace cosmic {

// El estado del jugador que no está en Cuerpo. El de las habilidades va en el
// Personaje.
struct Estado {
	estado::EstadoSalud salud;
	estado::EstadoSuper super;
	estado::EstadoAgua agua;
	estado::EstadoHielo hielo;
	estado::Mirada mirada; // solo sesgo, retraso y look_moves_camera
	bool bar_spin = false;
	bool sliding = false;
	int64_t breathing_ticks = 0; // lo descuenta este tick
	int64_t blink_time = 0; // lo calcula este tick
	// Posición antes de moverse (keep_center_out), de ida y vuelta tras RAMPA.
	int64_t desde_x = 0;
	int64_t desde_y = 0;
};

// Lo que el tick lee del nivel, los objetos y la partida.
struct Mundo {
	bool presentando = false;
	int64_t death_view_bottom = -1;
	bool super_allowed = false;
	bool control_locked = false;
	int64_t transform_ticks = 0; // character.super_transform_ticks
	bool super_pressed = false;
	bool hay_agua = false;
	int64_t nivel_agua = 0;
	// standing_on, para el equilibrio sobre un objeto.
	bool hay_objeto = false;
	int64_t objeto_x = 0;
	int64_t objeto_ancho = 0;
};

// Los avisos de movimiento (Aviso) van con este número sumado; los de estado
// (AvisoEstado), sin él.
inline constexpr int64_t SUCESO_MOVIMIENTO = 100;

struct Suceso {
	int64_t codigo = 0;
	int64_t valor = 0;
	int64_t x_sub = 0; // posición al anotarse, para los efectos
	int64_t y_sub = 0;
	bool izquierda = false;
};

enum class Entrar : int64_t { INICIO, SIN_RAMPA, EN_RAMPA };
enum class Salir : int64_t { FIN = 1, RAMPA = 3, RUTINA = 5 }; // RUTINA: herido o muerto

struct Vuelta {
	Salir corte = Salir::FIN;
	std::vector<Suceso> sucesos;
	bool registra = false; // Sonic_RecordPos con (registro_x, registro_y)
	int64_t registro_x = 0;
	int64_t registro_y = 0;
};

// d y a llegan con lo de fuera; el tick los pone al día según cambia el estado.
// INICIO empieza el tick. Tras RAMPA, quien llama ejecuta try_ramp y vuelve con
// SIN_RAMPA o EN_RAMPA y el mismo Tramo.
Vuelta paso_jugador(Personaje &quien, const Mapa &mapa, Cuerpo &c, const Entrada &e, Ajustes a, Datos d,
		Estado &s, const Mundo &w, Tramo &tr, Entrar entrar);

} // namespace cosmic
