// Lo que comparten las pruebas de los movimientos: leer el volcado, el estado del
// jugador (el orden de _estado_completo en vuelca_movimiento.gd), los ajustes y
// PlayerLook para comprobar los avisos de mirada.
#pragma once
#include "cuerpo.h"
#include "entrada.h"
#include "terreno.h"
#include "avisos.h"
#include <array>
#include <cstdio>
#include <fstream>
#include <vector>

using namespace cosmic;
using namespace cosmic::constantes;

static constexpr std::size_t CAMPOS = 39;
static constexpr std::size_t CAMPOS_AJUSTES = 22;

static const char *const NOMBRE_CAMPO[CAMPOS] = { "x_sub", "y_sub", "xsp", "ysp", "gsp", "ground_angle",
	"grounded", "pushing", "rolling", "on_object", "capa", "width_radius", "height_radius", "ancho_personaje",
	"alto_personaje", "stand_rise", "ranura_primaria", "ranura_secundaria", "cruzado_primario",
	"cruzado_secundario", "move_lock", "spindash", "drowning", "balance", "ancho_rodando", "alto_rodando",
	"jumping", "rolljumping", "facing_left", "skidding", "ducking", "spindash_counter", "horiz_scroll_delay",
	"in_roll_tunnel", "chain_bonus", "spring_launched", "fell_out", "camera_bias_offset", "look_delay_counter" };

using Estado = std::array<int64_t, CAMPOS>;

// El cuerpo y lo que PlayerLook guarda en el jugador.
struct Jugador {
	Cuerpo c;
	int64_t bias = 0; // camera_bias_offset
	int64_t cuenta_mirada = 0; // look_delay_counter
};

struct Mundo {
	Ajustes a;
	bool mirada_mueve_camara = true; // look_moves_camera
};

struct Lector {
	const std::vector<int32_t> &d;
	std::size_t i = 0;
	int64_t uno() { return i < d.size() ? d[i++] : (i++, 0); }
	Estado estado() {
		Estado e{};
		for (auto &x : e) {
			x = uno();
		}
		return e;
	}
	Mundo mundo() {
		std::array<int64_t, CAMPOS_AJUSTES> m{};
		for (auto &x : m) {
			x = uno();
		}
		Mundo r;
		Ajustes &a = r.a;
		a.bajo_agua = m[0] != 0;
		a.zapatillas = m[1] != 0;
		a.super_activo = m[2] != 0;
		a.super_tope = m[3];
		a.super_acel = m[4];
		a.super_freno = m[5];
		a.super_tope_agua = m[6];
		a.super_acel_agua = m[7];
		a.super_freno_agua = m[8];
		a.fuerza_salto = m[9];
		a.fuerza_salto_agua = m[10];
		a.fuerza_salto_super = m[11];
		a.pluma = m[12] != 0;
		a.tabla = m[13] != 0;
		a.balance_objeto = m[14];
		a.limite_izquierdo = m[15];
		a.borde_derecho = m[16];
		a.borde_inferior = m[17];
		a.mata_al_caer = m[18] != 0;
		a.mira_rampas = m[19] != 0;
		a.caja_al_aterrizar = m[20] != 0;
		r.mirada_mueve_camara = m[21] != 0;
		return r;
	}
	std::vector<int32_t> avisos() {
		std::vector<int32_t> r(static_cast<std::size_t>(uno()));
		for (auto &x : r) {
			x = static_cast<int32_t>(uno());
		}
		return r;
	}
};

inline Jugador carga(const Estado &e) {
	Jugador j;
	Cuerpo &c = j.c;
	c.x_sub = e[0];
	c.y_sub = e[1];
	c.xsp = e[2];
	c.ysp = e[3];
	c.gsp = e[4];
	c.ground_angle = e[5];
	c.grounded = e[6] != 0;
	c.pushing = e[7] != 0;
	c.rolling = e[8] != 0;
	c.on_object = e[9] != 0;
	c.capa = e[10];
	c.width_radius = e[11];
	c.height_radius = e[12];
	c.ancho_personaje = e[13];
	c.alto_personaje = e[14];
	c.stand_rise = e[15];
	c.ranuras = { e[16], e[17] };
	c.cruzados = { e[18], e[19] };
	c.move_lock = e[20];
	c.spindash = e[21] != 0;
	c.drowning = e[22] != 0;
	c.balance = e[23];
	c.ancho_rodando = e[24];
	c.alto_rodando = e[25];
	c.jumping = e[26] != 0;
	c.rolljumping = e[27] != 0;
	c.facing_left = e[28] != 0;
	c.skidding = e[29] != 0;
	c.ducking = e[30] != 0;
	c.spindash_counter = e[31];
	c.horiz_scroll_delay = e[32];
	c.in_roll_tunnel = e[33] != 0;
	c.chain_bonus = e[34];
	c.spring_launched = e[35] != 0;
	c.fell_out = e[36] != 0;
	j.bias = e[37];
	j.cuenta_mirada = e[38];
	return j;
}

inline Estado estado_de(const Jugador &j) {
	const Cuerpo &c = j.c;
	return Estado{ c.x_sub, c.y_sub, c.xsp, c.ysp, c.gsp, c.ground_angle, c.grounded, c.pushing, c.rolling,
		c.on_object, c.capa, c.width_radius, c.height_radius, c.ancho_personaje, c.alto_personaje, c.stand_rise,
		c.ranuras[0], c.ranuras[1], c.cruzados[0], c.cruzados[1], c.move_lock, c.spindash, c.drowning, c.balance,
		c.ancho_rodando, c.alto_rodando, c.jumping, c.rolljumping, c.facing_left, c.skidding, c.ducking,
		c.spindash_counter, c.horiz_scroll_delay, c.in_roll_tunnel, c.chain_bonus, c.spring_launched, c.fell_out,
		j.bias, j.cuenta_mirada };
}

// PlayerLook, solo para comprobar que los avisos de mirada son los que tocan.
inline void mira_vuelve(Jugador &j) {
	if (j.bias > 0) {
		j.bias -= LOOK_BIAS_STEP;
	} else if (j.bias < 0) {
		j.bias += LOOK_BIAS_STEP;
	}
}

inline void mira_reset(Jugador &j) {
	j.cuenta_mirada = 0;
	mira_vuelve(j);
}

inline void mira(Jugador &j, const Entrada &e, bool mueve) {
	if (!mueve || (!e.up && !e.down)) {
		mira_reset(j);
		return;
	}
	j.cuenta_mirada += 1;
	if (j.cuenta_mirada < LOOK_DELAY_FRAMES) {
		mira_vuelve(j);
		return;
	}
	j.cuenta_mirada = LOOK_DELAY_FRAMES;
	if (e.up) {
		if (j.bias != LOOK_UP_MAX_OFFSET) {
			j.bias += LOOK_BIAS_STEP;
		}
	} else if (j.bias != LOOK_DOWN_MIN_OFFSET) {
		j.bias -= LOOK_BIAS_STEP;
	}
}

// Bits de la entrada en los volcados.
inline Entrada entrada_de(int64_t bits) {
	return Entrada{ (bits & 1) != 0, (bits & 2) != 0, (bits & 4) != 0, (bits & 8) != 0, (bits & 16) != 0,
		(bits & 32) != 0, (bits & 64) != 0 };
}

// Lee el volcado y su mapa (ancho, alto, celdas de paleta, casos; paleta y
// capas). Deja inicio en el primer caso. false: faltan datos.
inline bool lee_volcado(const char *ruta, std::vector<int32_t> &d, Mapa &mapa, std::size_t &inicio) {
	std::ifstream f(ruta, std::ios::binary | std::ios::ate);
	if (!f) {
		std::printf("faltan datos\n");
		return false;
	}
	d.resize(static_cast<std::size_t>(f.tellg()) / 4);
	f.seekg(0);
	f.read(reinterpret_cast<char *>(d.data()), static_cast<std::streamsize>(d.size() * 4));
	if (d.size() < 4) {
		return false;
	}
	auto p = d.begin() + 4;
	const auto toma = [&p](int64_t n) { auto i = p; p += n; return std::vector<int32_t>(i, p); };
	const auto paleta = toma(int64_t{ d[2] } * static_cast<int64_t>(VALORES_POR_CELDA));
	const auto capa_a = toma(int64_t{ d[0] } * d[1]);
	const auto capa_b = toma(int64_t{ d[0] } * d[1]);
	inicio = static_cast<std::size_t>(p - d.begin());
	return mapa.cargar(d[0], d[1], paleta, capa_a, capa_b);
}
