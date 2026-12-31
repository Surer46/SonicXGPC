// Agarre, escalada, subida al borde y salto desde la pared (knuckles_climb.gd).
#pragma once
#include <cstdint>
#include <vector>
#include "personajes/personaje.h"

namespace cosmic {

struct Escalada {
	enum class Estado : int64_t { NADA, TREPA, BORDE };
	// Qué dejó el tick: SUELTA pide a la ficha que siga cayendo.
	enum class Resultado : int64_t { SIGUE_EN_ELLA, SUELTA };

	Estado estado = Estado::NADA;
	int64_t lado = 0; // side
	int64_t cuadro = 0; // frame
	int64_t sentido = 0; // moving
	int64_t paso_borde = 0; // ledge_step
	int64_t x_agarre = 0; // _latch_x
	int64_t reloj_cuadro = 0; // _anim_timer
	int64_t ticks_borde = 0; // _ledge_ticks
	int64_t arreglo_borde = 0; // _ledge_fix
	// CLIMB_LEDGE_STEPS. Lo rellena quien llama (el generador de constantes no
	// exporta listas); vacío, no sube al borde.
	std::vector<Punto> pasos_borde;

	bool intenta_agarrar(Turno &t, int64_t lado_pedido); // try_grab
	// step. MATAR: quien llama mata y llama a sigue, que da el resultado.
	Corte paso(Turno &t, Resultado &r);
	void sigue(Turno &t, Resultado &r); // resto de _climb_tick
	void para(Turno &t); // stop
	void reinicia(Cuerpo &c); // reset
	Pose pose() const;
	int64_t cuadro_pose() const; // pose_frame
	Punto resto() const; // rest_offset

private:
	Resultado suelta(); // _let_go
	void trepa_arriba(Turno &t); // _climb_up
	void anima(); // _animate
	bool baja_al_suelo(Turno &t); // _land_on_floor
	void salta_de_pared(Cuerpo &c); // _jump
	bool empieza_borde(Turno &t); // _start_ledge
	void tick_borde(Turno &t); // _ledge_tick
	void mueve_borde(Cuerpo &c); // _move_ledge
};

} // namespace cosmic
