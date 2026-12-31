// Daño, muerte, vidas y timers de estado del jugador (player_health.gd).
// blink_time es solo dibujo (player_animator.gd) y no está aquí.
#pragma once
#include <cstdint>
#include "constantes.h"
#include "cuerpo.h"
#include "estado/avisos_estado.h"
#include "estado/hielo.h"
#include "estado/mirada.h"
#include "estado/super.h"
#include "terreno.h"

namespace cosmic::estado {

struct EstadoSalud {
	static constexpr int64_t ESCUDO_NINGUNO = 0;
	static constexpr int64_t ESCUDO_NORMAL = 1;
	static constexpr int64_t ESCUDO_FUEGO = 2;
	static constexpr int64_t ESCUDO_RAYO = 3;
	static constexpr int64_t ESCUDO_BURBUJA = 4;

	bool hurt = false;
	bool dead = false;
	bool gone = false;
	bool game_over = false;
	bool time_over = false;
	int64_t lives = constantes::LIVES_START;
	int64_t restart_countdown = 0;
	int64_t rings = 0;
	int64_t shield = ESCUDO_NINGUNO;
	int64_t invulnerable_time = 0;
	bool invincible = false;
	int64_t invincibility_time = 0;
	bool speed_shoes = false;
	int64_t speedshoes_time = 0;
	bool feather = false;
	int64_t feather_time = 0;
};

struct DatosSalud {
	bool presentando = false;
	bool drowning = false;
	int64_t death_view_bottom = -1;
};

// Reproducen los setters de Player.hurt, Player.dead y Player.shield en player.gd.
void salud_pon_herido(EstadoSalud &s, const EstadoHielo &h, bool valor, AvisosEstado &v);
void salud_pon_muerto(EstadoSalud &s, const Ajustes &a, bool drowning, bool valor, AvisosEstado &v);
void salud_pon_escudo(EstadoSalud &s, int64_t valor, AvisosEstado &v);

bool salud_puede_herir(const EstadoSalud &s, const EstadoSuper &sp, bool presentando); // can_be_hurt
void salud_hiere(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, int64_t src_x, const DatosSalud &d, AvisosEstado &v); // hurt
bool salud_toca_hiere2(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, int64_t src_x, const DatosSalud &d, AvisosEstado &v); // touch_chk_hurt2
bool salud_toca_hiere(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, int64_t src_x, const DatosSalud &d, AvisosEstado &v); // touch_chk_hurt
void salud_mata(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		const DatosSalud &d, AvisosEstado &v); // kill
void salud_paso_rutina(const Mapa &mapa, Cuerpo &c, const Ajustes &a, EstadoSalud &s, EstadoSuper &sp,
		EstadoHielo &h, Mirada &m, const DatosSalud &d, AvisosEstado &v, const Entrada &e = Entrada{}); // step_routine
void salud_temporizadores(EstadoSalud &s); // display_timers
void salud_da_invencibilidad(EstadoSalud &s); // give_invincibility
void salud_da_zapatillas(EstadoSalud &s); // give_speed_shoes
void salud_da_pluma(EstadoSalud &s); // give_feather
void salud_reaparece(Cuerpo &c, EstadoSalud &s, int64_t &air_left, bool &underwater, bool &drowning,
		int64_t x, int64_t y, AvisosEstado &v); // respawn
void salud_gasta_vida(EstadoSalud &s); // consume_life
void salud_paso_fuera(EstadoSalud &s); // step_gone
bool salud_necesita_reaparecer(const EstadoSalud &s); // needs_respawn

} // namespace cosmic::estado
