// Compara los módulos de estado del jugador (cosmic/nucleo/estado/) con lo que
// volcó Godot en un acto (herramientas/vuelca_estado.gd): estado de salida,
// avisos en orden y valor devuelto de cada caso. Sin tolerancia.
#include <array>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <string>
#include <vector>
#include "constantes.h"
#include "cuerpo.h"
#include "entrada.h"
#include "estado/agua.h"
#include "estado/avisos_estado.h"
#include "estado/barra.h"
#include "estado/hielo.h"
#include "estado/mirada.h"
#include "estado/rampas.h"
#include "estado/salud.h"
#include "estado/super.h"
#include "estado/tabla.h"
#include "terreno.h"

using namespace cosmic;
using namespace cosmic::estado;
using namespace cosmic::constantes;

static const char *const NOMBRE_FN[] = {
	// salud (0..13)
	"salud_puede_herir", "salud_hiere", "salud_toca_hiere2", "salud_toca_hiere",
	"salud_mata", "salud_paso_rutina", "salud_temporizadores", "salud_da_invencibilidad",
	"salud_da_zapatillas", "salud_da_pluma", "salud_reaparece", "salud_gasta_vida",
	"salud_paso_fuera", "salud_necesita_reaparecer",
	// super (14..19)
	"super_usa_boton", "super_intenta_cancelar", "super_intenta_iniciar",
	"super_sostiene", "super_gasta", "super_revierte",
	// hielo (20..22)
	"hielo_congela", "hielo_retroceso", "hielo_descongela",
	// tabla (23..32)
	"tabla_reinicia", "tabla_monta", "tabla_filtra", "tabla_velocidad",
	"tabla_pon_velocidad", "tabla_grados_pendiente", "tabla_conduce",
	"tabla_inicia_truco", "tabla_cae", "tabla_avanza_truco",
	// agua (33..37)
	"agua_actualiza", "agua_cuenta_aire", "agua_ahoga", "agua_puede_respirar", "agua_respira",
	// mirada (38..43)
	"mirada_reinicia_registro", "mirada_x_registrada", "mirada_registra",
	"mirada_vuelve", "mirada_reset", "mirada_mira",
	// rampas (44..46)
	"rampa_intenta", "rampa_paso", "rampa_coloca",
	// barra (47..50)
	"barra_agarra_rueda", "barra_agarra", "barra_suelta", "barra_paso",
};

struct LectorBin {
	const std::vector<int32_t> &d;
	std::size_t i = 0;
	int64_t uno() { return i < d.size() ? d[i++] : (i++, 0); }
};

struct Foto {
	Cuerpo c;
	EstadoSalud s;
	EstadoSuper sp;
	EstadoHielo h;
	EstadoTabla tb;
	EstadoAgua ag;
	cosmic::estado::Mirada m;
	EstadoRampa er;
	EstadoBarra b;
	bool presentando = false;
	int64_t death_view_bottom = -1;
	bool hay_agua = false;
	int64_t nivel_y = 0;
	bool super_allowed = false;
	bool control_locked = false;
	int64_t transform_ticks_personaje = 0;
	int64_t shield_move = 0;
	bool mata_al_caer = true;
	int64_t limite_izquierdo = 0;
	int64_t borde_derecho = 0;
	int64_t borde_inferior = 0;
};

static Foto lee_foto(LectorBin &l) {
	Foto f;
	// Cuerpo (37)
	f.c.x_sub = l.uno();
	f.c.y_sub = l.uno();
	f.c.xsp = l.uno();
	f.c.ysp = l.uno();
	f.c.gsp = l.uno();
	f.c.ground_angle = l.uno();
	f.c.grounded = l.uno() != 0;
	f.c.pushing = l.uno() != 0;
	f.c.rolling = l.uno() != 0;
	f.c.on_object = l.uno() != 0;
	f.c.capa = l.uno();
	f.c.width_radius = l.uno();
	f.c.height_radius = l.uno();
	f.c.ancho_personaje = l.uno();
	f.c.alto_personaje = l.uno();
	f.c.stand_rise = l.uno();
	f.c.ranuras[0] = l.uno();
	f.c.ranuras[1] = l.uno();
	f.c.cruzados[0] = l.uno();
	f.c.cruzados[1] = l.uno();
	f.c.move_lock = l.uno();
	f.c.spindash = l.uno() != 0;
	f.c.drowning = l.uno() != 0;
	f.c.balance = l.uno();
	f.c.ancho_rodando = l.uno();
	f.c.alto_rodando = l.uno();
	f.c.jumping = l.uno() != 0;
	f.c.rolljumping = l.uno() != 0;
	f.c.facing_left = l.uno() != 0;
	f.c.skidding = l.uno() != 0;
	f.c.ducking = l.uno() != 0;
	f.c.spindash_counter = l.uno();
	f.c.horiz_scroll_delay = l.uno();
	f.c.in_roll_tunnel = l.uno() != 0;
	f.c.chain_bonus = l.uno();
	f.c.spring_launched = l.uno() != 0;
	f.c.fell_out = l.uno() != 0;
	// Salud (16)
	f.s.hurt = l.uno() != 0;
	f.s.dead = l.uno() != 0;
	f.s.gone = l.uno() != 0;
	f.s.game_over = l.uno() != 0;
	f.s.time_over = l.uno() != 0;
	f.s.lives = l.uno();
	f.s.restart_countdown = l.uno();
	f.s.rings = l.uno();
	f.s.shield = l.uno();
	f.s.invulnerable_time = l.uno();
	f.s.invincible = l.uno() != 0;
	f.s.invincibility_time = l.uno();
	f.s.speed_shoes = l.uno() != 0;
	f.s.speedshoes_time = l.uno();
	f.s.feather = l.uno() != 0;
	f.s.feather_time = l.uno();
	// Super (3)
	f.sp.active = l.uno() != 0;
	f.sp.transform_ticks = l.uno();
	f.sp.ring_ticks = l.uno();
	// Hielo (2)
	f.h.frozen = l.uno() != 0;
	f.h.ice_knocked = l.uno() != 0;
	// Tabla (4)
	f.tb.riding = l.uno() != 0;
	f.tb.fell = l.uno() != 0;
	f.tb.dropped = l.uno() != 0;
	f.tb.trick_ticks = l.uno();
	// Agua (6)
	f.ag.underwater = l.uno() != 0;
	f.ag.drowning = l.uno() != 0;
	f.ag.air_left = l.uno();
	f.ag.air_timer = l.uno();
	f.ag.air_number_timer = l.uno();
	f.ag.drown_timer = l.uno();
	// Mirada (4 + 128)
	f.m.pos_record_index = l.uno();
	f.m.camera_bias_offset = l.uno();
	f.m.look_delay_counter = l.uno();
	f.m.look_moves_camera = l.uno() != 0;
	f.m.registro_listo = true;
	for (std::size_t i = 0; i < POS_RECORD_ENTRIES * 2; i++) {
		f.m.pos_record[i] = l.uno();
	}
	// Rampa (2)
	f.er.indice = static_cast<int32_t>(l.uno());
	f.er.pos = l.uno();
	// Barra (3)
	f.b.wheel_id = static_cast<int32_t>(l.uno());
	f.b.arm = static_cast<int32_t>(l.uno());
	f.b.bar_id = static_cast<int32_t>(l.uno());
	// Extra (12)
	f.presentando = l.uno() != 0;
	f.death_view_bottom = l.uno();
	f.hay_agua = l.uno() != 0;
	f.nivel_y = l.uno();
	f.super_allowed = l.uno() != 0;
	f.control_locked = l.uno() != 0;
	f.transform_ticks_personaje = l.uno();
	f.shield_move = l.uno();
	f.mata_al_caer = l.uno() != 0;
	f.limite_izquierdo = l.uno();
	f.borde_derecho = l.uno();
	f.borde_inferior = l.uno();
	return f;
}

static int32_t bits_entrada(const Entrada &e, bool super_pressed = false) {
	return (e.left ? 1 : 0) | (e.right ? 2 : 0) | (e.up ? 4 : 0) | (e.down ? 8 : 0)
			| (e.jump_pressed ? 16 : 0) | (e.jump_held ? 32 : 0) | (e.swap_pressed ? 64 : 0)
			| (super_pressed ? 128 : 0);
}

static bool compara_fotos(int fn, int caso, const Foto &got, const Foto &exp, bool compara_pos_record) {
	auto dif = [&](const char *campo, int64_t g, int64_t e) -> bool {
		if (g != e) {
			std::fprintf(stderr, "caso %d (%s): %s got=%lld exp=%lld\n",
					caso, NOMBRE_FN[fn], campo, static_cast<long long>(g), static_cast<long long>(e));
			return false;
		}
		return true;
	};
	bool ok = true;
	// Cuerpo
	ok = dif("x_sub", got.c.x_sub, exp.c.x_sub) && ok;
	ok = dif("y_sub", got.c.y_sub, exp.c.y_sub) && ok;
	ok = dif("xsp", got.c.xsp, exp.c.xsp) && ok;
	ok = dif("ysp", got.c.ysp, exp.c.ysp) && ok;
	ok = dif("gsp", got.c.gsp, exp.c.gsp) && ok;
	ok = dif("ground_angle", got.c.ground_angle, exp.c.ground_angle) && ok;
	ok = dif("grounded", got.c.grounded, exp.c.grounded) && ok;
	ok = dif("pushing", got.c.pushing, exp.c.pushing) && ok;
	ok = dif("rolling", got.c.rolling, exp.c.rolling) && ok;
	ok = dif("on_object", got.c.on_object, exp.c.on_object) && ok;
	ok = dif("width_radius", got.c.width_radius, exp.c.width_radius) && ok;
	ok = dif("height_radius", got.c.height_radius, exp.c.height_radius) && ok;
	ok = dif("stand_rise", got.c.stand_rise, exp.c.stand_rise) && ok;
	ok = dif("move_lock", got.c.move_lock, exp.c.move_lock) && ok;
	ok = dif("spindash", got.c.spindash, exp.c.spindash) && ok;
	ok = dif("jumping", got.c.jumping, exp.c.jumping) && ok;
	ok = dif("rolljumping", got.c.rolljumping, exp.c.rolljumping) && ok;
	ok = dif("facing_left", got.c.facing_left, exp.c.facing_left) && ok;
	ok = dif("skidding", got.c.skidding, exp.c.skidding) && ok;
	ok = dif("ducking", got.c.ducking, exp.c.ducking) && ok;
	ok = dif("spindash_counter", got.c.spindash_counter, exp.c.spindash_counter) && ok;
	ok = dif("horiz_scroll_delay", got.c.horiz_scroll_delay, exp.c.horiz_scroll_delay) && ok;
	ok = dif("spring_launched", got.c.spring_launched, exp.c.spring_launched) && ok;
	ok = dif("fell_out", got.c.fell_out, exp.c.fell_out) && ok;
	// Salud
	ok = dif("hurt", got.s.hurt, exp.s.hurt) && ok;
	ok = dif("dead", got.s.dead, exp.s.dead) && ok;
	ok = dif("gone", got.s.gone, exp.s.gone) && ok;
	ok = dif("game_over", got.s.game_over, exp.s.game_over) && ok;
	ok = dif("time_over", got.s.time_over, exp.s.time_over) && ok;
	ok = dif("lives", got.s.lives, exp.s.lives) && ok;
	ok = dif("restart_countdown", got.s.restart_countdown, exp.s.restart_countdown) && ok;
	ok = dif("rings", got.s.rings, exp.s.rings) && ok;
	ok = dif("shield", got.s.shield, exp.s.shield) && ok;
	ok = dif("invulnerable_time", got.s.invulnerable_time, exp.s.invulnerable_time) && ok;
	ok = dif("invincible", got.s.invincible, exp.s.invincible) && ok;
	ok = dif("invincibility_time", got.s.invincibility_time, exp.s.invincibility_time) && ok;
	ok = dif("speed_shoes", got.s.speed_shoes, exp.s.speed_shoes) && ok;
	ok = dif("speedshoes_time", got.s.speedshoes_time, exp.s.speedshoes_time) && ok;
	ok = dif("feather", got.s.feather, exp.s.feather) && ok;
	ok = dif("feather_time", got.s.feather_time, exp.s.feather_time) && ok;
	// Super
	ok = dif("super.active", got.sp.active, exp.sp.active) && ok;
	ok = dif("super.transform_ticks", got.sp.transform_ticks, exp.sp.transform_ticks) && ok;
	ok = dif("super.ring_ticks", got.sp.ring_ticks, exp.sp.ring_ticks) && ok;
	// Hielo
	ok = dif("frozen", got.h.frozen, exp.h.frozen) && ok;
	ok = dif("ice_knocked", got.h.ice_knocked, exp.h.ice_knocked) && ok;
	// Tabla
	ok = dif("tabla.riding", got.tb.riding, exp.tb.riding) && ok;
	ok = dif("tabla.fell", got.tb.fell, exp.tb.fell) && ok;
	ok = dif("tabla.dropped", got.tb.dropped, exp.tb.dropped) && ok;
	ok = dif("tabla.trick_ticks", got.tb.trick_ticks, exp.tb.trick_ticks) && ok;
	// Agua
	ok = dif("underwater", got.ag.underwater, exp.ag.underwater) && ok;
	ok = dif("drowning", got.ag.drowning, exp.ag.drowning) && ok;
	ok = dif("air_left", got.ag.air_left, exp.ag.air_left) && ok;
	ok = dif("air_timer", got.ag.air_timer, exp.ag.air_timer) && ok;
	ok = dif("air_number_timer", got.ag.air_number_timer, exp.ag.air_number_timer) && ok;
	ok = dif("drown_timer", got.ag.drown_timer, exp.ag.drown_timer) && ok;
	// Mirada
	ok = dif("pos_record_index", got.m.pos_record_index, exp.m.pos_record_index) && ok;
	ok = dif("camera_bias_offset", got.m.camera_bias_offset, exp.m.camera_bias_offset) && ok;
	ok = dif("look_delay_counter", got.m.look_delay_counter, exp.m.look_delay_counter) && ok;
	if (compara_pos_record) {
		for (std::size_t i = 0; i < POS_RECORD_ENTRIES * 2; i++) {
			if (got.m.pos_record[i] != exp.m.pos_record[i]) {
				std::fprintf(stderr, "caso %d (%s): pos_record[%zu] got=%lld exp=%lld\n",
						caso, NOMBRE_FN[fn], i, static_cast<long long>(got.m.pos_record[i]),
						static_cast<long long>(exp.m.pos_record[i]));
				ok = false;
				break;
			}
		}
	}
	// Rampa
	ok = dif("rampa.indice", got.er.indice, exp.er.indice) && ok;
	ok = dif("rampa.pos", got.er.pos, exp.er.pos) && ok;
	// Barra
	ok = dif("barra.wheel_id", got.b.wheel_id, exp.b.wheel_id) && ok;
	ok = dif("barra.arm", got.b.arm, exp.b.arm) && ok;
	ok = dif("barra.bar_id", got.b.bar_id, exp.b.bar_id) && ok;
	return ok;
}

static bool compara_avisos(int fn, int caso, const AvisosEstado &got, const std::vector<RegistroAviso> &exp) {
	if (got.cuantos != exp.size()) {
		std::fprintf(stderr, "caso %d (%s): avisos.size got=%zu exp=%zu\n",
				caso, NOMBRE_FN[fn], got.cuantos, exp.size());
		std::fprintf(stderr, "  got:");
		for (std::size_t i = 0; i < got.cuantos; i++) {
			std::fprintf(stderr, " %d", static_cast<int>(got.lista[i].tipo));
		}
		std::fprintf(stderr, " | exp:");
		for (std::size_t i = 0; i < exp.size(); i++) {
			std::fprintf(stderr, " %d", static_cast<int>(exp[i].tipo));
		}
		std::fprintf(stderr, "\n");
		return false;
	}
	for (std::size_t i = 0; i < exp.size(); i++) {
		const auto &g = got.lista[i];
		const auto &e = exp[i];
		if (g.tipo != e.tipo || g.valor != e.valor || g.x != e.x || g.y != e.y || g.izquierda != e.izquierda) {
			std::fprintf(stderr, "caso %d (%s): aviso[%zu] got=(%d,%lld,%lld,%lld,%d) exp=(%d,%lld,%lld,%lld,%d)\n",
					caso, NOMBRE_FN[fn], i, static_cast<int>(g.tipo), static_cast<long long>(g.valor),
					static_cast<long long>(g.x), static_cast<long long>(g.y), static_cast<int>(g.izquierda),
					static_cast<int>(e.tipo), static_cast<long long>(e.valor),
					static_cast<long long>(e.x), static_cast<long long>(e.y), static_cast<int>(e.izquierda));
			return false;
		}
	}
	return true;
}

// En los casos de prueba, SUELTA_OBJETO es un efecto lateral interno del
// núcleo que no siempre captura el doble de GDScript (p. ej. respawn/breathe/hang).
// Se filtra solo cuando GDScript no tiene hook directo para standing_on = null.
static AvisosEstado normaliza_avisos(const AvisosEstado &in, int fn) {
	AvisosEstado out;
	for (std::size_t i = 0; i < in.cuantos; i++) {
		const auto &a = in.lista[i];
		if (a.tipo == AvisoEstado::SUELTA_OBJETO && (fn == 10 || fn == 37 || fn == 47 || fn == 48 || fn == 50)) {
			continue;
		}
		if (a.tipo == AvisoEstado::ATERRIZA) {
			// salud_paso_rutina: el orden en GDScript llama character.land dentro de do_level_collision
			out.anota(a.tipo, a.valor, a.x, a.y, a.izquierda);
			continue;
		}
		out.anota(a.tipo, a.valor, a.x, a.y, a.izquierda);
	}
	return out;
}

static Ajustes arma_ajustes(const Foto &f) {
	Ajustes a;
	a.bajo_agua = f.ag.underwater;
	a.zapatillas = f.s.speed_shoes;
	a.super_activo = f.sp.active;
	a.super_tope = SUPER_TOP_SPEED;
	a.super_acel = SUPER_ACCEL;
	a.super_freno = SUPER_DECEL;
	a.super_tope_agua = SUPER_UW_TOP_SPEED;
	a.super_acel_agua = SUPER_UW_ACCEL;
	a.super_freno_agua = SUPER_UW_DECEL;
	a.fuerza_salto = JUMP_FORCE;
	a.fuerza_salto_agua = UW_JUMP_FORCE;
	a.fuerza_salto_super = SUPER_SONIC_JUMP_FORCE;
	a.pluma = f.s.feather;
	a.tabla = f.tb.riding;
	a.limite_izquierdo = f.limite_izquierdo;
	a.borde_derecho = f.borde_derecho;
	a.borde_inferior = f.borde_inferior;
	a.mata_al_caer = f.mata_al_caer;
	a.mira_rampas = true;
	return a;
}

int main(int argc, char **argv) {
	if (argc < 2) {
		std::fprintf(stderr, "uso: prueba_estado <estado_acto.bin>\n");
		return 2;
	}
	std::ifstream f(argv[1], std::ios::binary | std::ios::ate);
	if (!f) {
		std::fprintf(stderr, "no se puede abrir %s\n", argv[1]);
		return 2;
	}
	const std::size_t bytes = static_cast<std::size_t>(f.tellg());
	std::vector<int32_t> buf(bytes / 4);
	f.seekg(0);
	f.read(reinterpret_cast<char *>(buf.data()), static_cast<std::streamsize>(buf.size() * 4));
	LectorBin l{ buf };

	const int64_t w = l.uno();
	const int64_t h = l.uno();
	const int64_t nt = l.uno();
	const int64_t nr = l.uno();
	const int64_t nc = l.uno();
	std::vector<int32_t> paleta(static_cast<std::size_t>(nt) * VALORES_POR_CELDA);
	for (auto &x : paleta) {
		x = static_cast<int32_t>(l.uno());
	}
	std::vector<int32_t> capa_a(static_cast<std::size_t>(w * h));
	std::vector<int32_t> capa_b(static_cast<std::size_t>(w * h));
	for (auto &c : capa_a) {
		c = static_cast<int32_t>(l.uno());
	}
	for (auto &c : capa_b) {
		c = static_cast<int32_t>(l.uno());
	}
	Mapa mapa;
	if (!mapa.cargar(w, h, paleta, capa_a, capa_b)) {
		std::fprintf(stderr, "mapa inválido en %s\n", argv[1]);
		return 2;
	}

	std::vector<RampaDatos> rampas(static_cast<std::size_t>(nr));
	for (auto &r : rampas) {
		r.tipo = static_cast<TipoRampa>(l.uno());
		const std::size_t npts = static_cast<std::size_t>(l.uno());
		r.indice_prev = static_cast<int32_t>(l.uno());
		r.indice_next = static_cast<int32_t>(l.uno());
		r.xs.resize(npts);
		r.ys.resize(npts);
		r.cum.resize(npts);
		r.angles.resize(npts);
		for (auto &x : r.xs) { x = l.uno(); }
		for (auto &y : r.ys) { y = l.uno(); }
		for (auto &cm : r.cum) { cm = l.uno(); }
		for (auto &an : r.angles) { an = l.uno(); }
	}

	int fallos = 0;
	for (int caso = 0; caso < nc; caso++) {
		const int fn = static_cast<int>(l.uno());
		std::array<int64_t, 4> args{};
		for (auto &x : args) { x = l.uno(); }
		const int64_t bits = l.uno();
		Entrada e;
		e.left = (bits & 1) != 0;
		e.right = (bits & 2) != 0;
		e.up = (bits & 4) != 0;
		e.down = (bits & 8) != 0;
		e.jump_pressed = (bits & 16) != 0;
		e.jump_held = (bits & 32) != 0;
		e.swap_pressed = (bits & 64) != 0;
		const bool super_pressed = (bits & 128) != 0;

		Foto got = lee_foto(l);
		Foto exp = lee_foto(l);
		const std::size_t nav = static_cast<std::size_t>(l.uno());
		std::vector<RegistroAviso> av_exp(nav);
		for (auto &av : av_exp) {
			av.tipo = static_cast<AvisoEstado>(l.uno());
			av.valor = l.uno();
			av.x = l.uno();
			av.y = l.uno();
			av.izquierda = l.uno() != 0;
		}
		const int64_t ret_exp = l.uno();

		const Ajustes a = arma_ajustes(got);
		const DatosSalud ds{ got.presentando, got.ag.drowning, got.death_view_bottom };
		const DatosSuper dsp{ got.super_allowed, got.s.rings, got.s.hurt, got.s.dead,
			got.ag.drowning, got.h.frozen, got.control_locked, got.transform_ticks_personaje, got.shield_move };

		AvisosEstado av;
		int64_t ret_got = 0;

		switch (fn) {
			case 0: ret_got = salud_puede_herir(got.s, got.sp, got.presentando) ? 1 : 0; break;
			case 1: salud_hiere(mapa, got.c, a, got.s, got.sp, got.h, args[0], ds, av); break;
			case 2: ret_got = salud_toca_hiere2(mapa, got.c, a, got.s, got.sp, got.h, args[0], ds, av) ? 1 : 0; break;
			case 3: ret_got = salud_toca_hiere(mapa, got.c, a, got.s, got.sp, got.h, args[0], ds, av) ? 1 : 0; break;
			case 4: salud_mata(mapa, got.c, a, got.s, got.sp, ds, av); break;
			case 5: salud_paso_rutina(mapa, got.c, a, got.s, got.sp, got.h, got.m, ds, av); break;
			case 6: salud_temporizadores(got.s); break;
			case 7: salud_da_invencibilidad(got.s); break;
			case 8: salud_da_zapatillas(got.s); break;
			case 9: salud_da_pluma(got.s); break;
			case 10: salud_reaparece(got.c, got.s, got.ag.air_left, got.ag.underwater, got.ag.drowning, args[0], args[1], av); break;
			case 11: salud_gasta_vida(got.s); break;
			case 12: salud_paso_fuera(got.s); break;
			case 13: ret_got = salud_necesita_reaparecer(got.s) ? 1 : 0; break;
			case 14: super_usa_boton(got.sp, got.c, dsp, super_pressed, av); break;
			case 15: super_intenta_cancelar(got.sp, got.c, super_pressed, av); break;
			case 16: super_intenta_iniciar(got.sp, got.c, dsp, super_pressed, av); break;
			case 17: ret_got = super_sostiene(got.sp, av) ? 1 : 0; break;
			case 18: super_gasta(got.sp, got.s.rings, av); break;
			case 19: super_revierte(got.sp, av); break;
			case 20: hielo_congela(mapa, got.c, a, got.h, got.s, got.sp, got.presentando, av); break;
			case 21: hielo_retroceso(mapa, got.c, a, got.h, got.s, av); break;
			case 22: hielo_descongela(got.h); break;
			case 23: tabla_reinicia(got.tb); break;
			case 24: tabla_monta(mapa, got.c, got.tb, av); break;
			case 25: ret_got = bits_entrada(tabla_filtra(e)); break;
			case 26: ret_got = tabla_velocidad(got.c); break;
			case 27: tabla_pon_velocidad(got.c, args[0]); break;
			case 28: ret_got = tabla_grados_pendiente(got.c); break;
			case 29: tabla_conduce(got.c); break;
			case 30: tabla_inicia_truco(got.c, got.tb); break;
			case 31: ret_got = tabla_cae(mapa, got.c, a, got.tb, got.s.dead, av) ? 1 : 0; break;
			case 32: tabla_avanza_truco(got.c, got.tb); break;
			case 33: agua_actualiza(got.c, got.ag, got.s, got.hay_agua, got.nivel_y, av); break;
			case 34: agua_cuenta_aire(got.c, got.ag, got.s, av); break;
			case 35: agua_ahoga(got.c, got.ag, av); break;
			case 36: ret_got = agua_puede_respirar(got.ag, got.s, got.h) ? 1 : 0; break;
			case 37: agua_respira(got.c, got.ag, av); break;
			case 38: mirada_reinicia_registro(got.m, got.c); break;
			case 39: ret_got = mirada_x_registrada(got.m, args[0]); break;
			case 40: mirada_registra(got.m, got.c); break;
			case 41: mirada_vuelve(got.m); break;
			case 42: mirada_reset(got.m); break;
			case 43: mirada_mira(got.m, e); break;
			case 44: ret_got = rampa_intenta(got.c, a, got.er, rampas, static_cast<int32_t>(args[0]), args[1], av) ? 1 : 0; break;
			case 45: rampa_paso(mapa, got.c, e, a, got.er, rampas, got.m, got.s, got.sp, ds, av); break;
			case 46: rampa_coloca(got.c, got.er, rampas[static_cast<std::size_t>(got.er.indice)]); break;
			case 47: barra_agarra_rueda(got.c, got.b, static_cast<int32_t>(args[0]), static_cast<int32_t>(args[1]), av); break;
			case 48: barra_agarra(got.c, got.b, static_cast<int32_t>(args[0]), av); break;
			case 49: barra_suelta(got.b); break;
			case 50: barra_paso(got.c, e, a, got.b, av); break;
			default:
				std::fprintf(stderr, "función desconocida: %d\n", fn);
				return 1;
		}

		bool ok = true;
		if (ret_got != ret_exp) {
			std::fprintf(stderr, "caso %d (%s): retorno got=%lld exp=%lld\n",
					caso, NOMBRE_FN[fn], static_cast<long long>(ret_got), static_cast<long long>(ret_exp));
			ok = false;
		}
		ok = compara_fotos(fn, caso, got, exp, fn == 38 || fn == 40) && ok;
		const AvisosEstado av_norm = normaliza_avisos(av, fn);
		ok = compara_avisos(fn, caso, av_norm, av_exp) && ok;
		if (!ok) {
			fallos++;
			if (fallos >= 20) {
				break;
			}
		}
	}

	if (fallos > 0) {
		std::fprintf(stderr, "FAIL: %d fallos en %lld casos\n", fallos, static_cast<long long>(nc));
		return 1;
	}
	std::printf("OK: %lld casos\n", static_cast<long long>(nc));
	return 0;
}
