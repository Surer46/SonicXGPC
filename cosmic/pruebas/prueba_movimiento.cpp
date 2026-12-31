// Compara los movimientos del jugador con lo que volcó Godot en un acto: cada
// corte (tipo, estado y avisos), el estado de salida, los avisos en orden y el
// valor devuelto. Sin tolerancia. Hace de "quien llama": sigue lo escrito en los
// .h y pone lo que en el juego pondría el gancho.
#include "movimiento_aire.h"
#include "movimiento_rodar.h"
#include "movimiento_suelo.h"
#include "subpasos.h"
#include "velocidades.h"
#include <array>
#include <cstdio>
#include <fstream>
#include <vector>

using namespace cosmic;
using namespace cosmic::constantes;

static constexpr std::size_t CAMPOS = 39;
static constexpr std::size_t ARGUMENTOS = 6;
static constexpr std::size_t CAMPOS_AJUSTES = 22;
static constexpr int CORTES = 5;

static const char *const NOMBRE_CAMPO[CAMPOS] = { "x_sub", "y_sub", "xsp", "ysp", "gsp", "ground_angle",
	"grounded", "pushing", "rolling", "on_object", "capa", "width_radius", "height_radius", "ancho_personaje",
	"alto_personaje", "stand_rise", "ranura_primaria", "ranura_secundaria", "cruzado_primario",
	"cruzado_secundario", "move_lock", "spindash", "drowning", "balance", "ancho_rodando", "alto_rodando",
	"jumping", "rolljumping", "facing_left", "skidding", "ducking", "spindash_counter", "horiz_scroll_delay",
	"in_roll_tunnel", "chain_bonus", "spring_launched", "fell_out", "camera_bias_offset", "look_delay_counter" };

// El orden de MOVIMIENTOS en vuelca_movimiento.gd.
static const char *const NOMBRE_FUNCION[] = {
	"ground_step", "roll_step", "air_step", "check_spindash", "jump",
	"roll", "start_rolling", "start_rolling_on_surface", "roll_repel", "_roll_speed",
	"roll_input_friction", "roll_stop_if_still", "enter_roll_tunnel", "exit_roll_tunnel", "_jump_angle",
	"_jump_height", "chg_jump_dir", "jump_peak_decelerate", "do_level_collision", "_air_walls",
	"_push_out_of_ceiling", "_hit_ceiling_or_floor", "land", "_slide_down_wall", "reset_on_floor",
	"restore_radii", "follow_ground", "ground_substep_retry", "floor_under_wall", "body_clip_guard",
	"_clips_body", "head_sink", "_move", "_update_skid", "slope_repel",
	"slope_resist", "move_left", "move_right", "friction", "top_speed",
	"accel", "decel", "friction_value", "air_accel", "roll_friction",
	"air_gravity", "substep_count", "substep_delta", "level_bound", "stand_up",
};
static constexpr int FUNCIONES = static_cast<int>(sizeof(NOMBRE_FUNCION) / sizeof(NOMBRE_FUNCION[0]));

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

static Jugador carga(const Estado &e) {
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

static Estado estado_de(const Jugador &j) {
	const Cuerpo &c = j.c;
	return Estado{ c.x_sub, c.y_sub, c.xsp, c.ysp, c.gsp, c.ground_angle, c.grounded, c.pushing, c.rolling,
		c.on_object, c.capa, c.width_radius, c.height_radius, c.ancho_personaje, c.alto_personaje, c.stand_rise,
		c.ranuras[0], c.ranuras[1], c.cruzados[0], c.cruzados[1], c.move_lock, c.spindash, c.drowning, c.balance,
		c.ancho_rodando, c.alto_rodando, c.jumping, c.rolljumping, c.facing_left, c.skidding, c.ducking,
		c.spindash_counter, c.horiz_scroll_delay, c.in_roll_tunnel, c.chain_bonus, c.spring_launched, c.fell_out,
		j.bias, j.cuenta_mirada };
}

// PlayerLook, solo para comprobar que los avisos de mirada son los que tocan.
static void mira_vuelve(Jugador &j) {
	if (j.bias > 0) {
		j.bias -= LOOK_BIAS_STEP;
	} else if (j.bias < 0) {
		j.bias += LOOK_BIAS_STEP;
	}
}

static void mira_reset(Jugador &j) {
	j.cuenta_mirada = 0;
	mira_vuelve(j);
}

static void mira(Jugador &j, const Entrada &e, bool mueve) {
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

// Ejecuta los avisos: los de mirada sobre el jugador; el resto, a la lista.
static void atiende(Jugador &j, const Entrada &e, const Mundo &m, Avisos &v, std::vector<int32_t> &lista) {
	for (std::size_t i = 0; i < v.cuantos; i++) {
		switch (v.lista[i]) {
			case Aviso::MIRADA_RESET: mira_reset(j); break;
			case Aviso::MIRADA_VUELVE: mira_vuelve(j); break;
			case Aviso::MIRADA_MIRA: mira(j, e, m.mirada_mueve_camara); break;
			default: lista.push_back(static_cast<int32_t>(v.lista[i])); break;
		}
	}
	v.cuantos = 0;
}

struct Resultado {
	Corte corte = Corte::FIN;
	int64_t valor = 0;
};

static Resultado llama(int fun, const Mapa &m, Cuerpo &c, const Entrada &e, const Ajustes &a,
		const std::array<int64_t, ARGUMENTOS> &g, Tramo &t, Avisos &v) {
	Resultado r;
	switch (fun) {
		case 0: r.corte = suelo_paso(m, c, e, a, t, v); break;
		case 1: r.corte = rodar_paso(m, c, e, a, t, v); break;
		case 2: r.corte = aire_paso(m, c, e, a, static_cast<InicioAire>(g[0]), t, v); break;
		case 3: {
			const Corte k = comprueba_spindash(m, c, e, a, t, v);
			r.valor = k != Corte::SIGUE;
			r.corte = k == Corte::SIGUE ? Corte::FIN : k;
			break;
		}
		case 4: r.valor = salta(m, c, a, v); break;
		case 5: rueda(c, e, v); break;
		case 6: empieza_a_rodar(c); break;
		case 7: empieza_a_rodar_en_superficie(c); break;
		case 8: repele_rodando(c); break;
		case 9: velocidad_rodando(m, c, e, a, v); break;
		case 10: friccion_de_rodar(c, e, a); break;
		case 11: para_si_quieto(m, c); break;
		case 12: entra_en_tunel(c, v); break;
		case 13: sale_del_tunel(c, v); break;
		case 14: angulo_de_salto(c); break;
		case 15: altura_de_salto(c, e, a); break;
		case 16: dirige_en_aire(c, e, a); break;
		case 17: frena_en_la_cima(c); break;
		case 18: choca_en_aire(m, c, e, a, g[0], v); break;
		case 19: paredes_en_aire(m, c); break;
		case 20: sal_del_techo(m, c, g[0], g[1]); break;
		case 21: techo_o_suelo(m, c, a, g[0], v); break;
		case 22: aterriza(m, c, e, a, g[0], g[1], v); break;
		case 23: resbala_por_pared(c, e); break;
		case 24: posa(m, c, a, v); break;
		case 25: restaura_caja(m, c); break;
		case 26: sigue_suelo(m, c, g[0], g[1], g[2], g[3], g[4], g[5] == 1); break;
		case 27: reintenta_en_subpasos(m, c, g[0], g[1], g[2], g[3], g[4], g[5] == 1); break;
		case 28: suelo_bajo_pared(m, c, g[0], g[1], g[2]); break;
		case 29: guarda_cuerpo(m, c, g[0], g[1], g[2], g[3]); break;
		case 30: r.valor = recorta_cuerpo(m, c, g[0]); break;
		case 31: r.valor = hundido_cabeza(m, c); break;
		case 32: anda(m, c, e, a, v); break;
		case 33: actualiza_frenazo(c, e, v); break;
		case 34: repele_pendiente(c); break;
		case 35: resiste_pendiente(c); break;
		case 36: anda_izquierda(c, a); break;
		case 37: anda_derecha(c, a); break;
		case 38: friccion(c, a); break;
		case 39: r.valor = velocidad_tope(a); break;
		case 40: r.valor = aceleracion(a); break;
		case 41: r.valor = frenado(a); break;
		case 42: r.valor = friccion_suelo(a); break;
		case 43: r.valor = aceleracion_aire(a); break;
		case 44: r.valor = friccion_rodar(a); break;
		case 45: r.valor = gravedad_aire(a); break;
		case 46: r.valor = numero_subpasos(g[0], g[1]); break;
		case 47: r.valor = tramo_subpaso(g[0], g[1], g[2]); break;
		case 48: r.valor = limite_nivel(c, a); break;
		case 49: ponte_de_pie(c); break;
		default: break;
	}
	return r;
}

static int fallos = 0;

static void compara_estado(const char *fun, int caso, const char *donde, const Estado &obtenido, const Estado &esperado) {
	for (std::size_t i = 0; i < CAMPOS; i++) {
		if (obtenido[i] != esperado[i]) {
			std::printf("%s, caso %d, %s: %s = %lld; Godot da %lld\n", fun, caso, donde, NOMBRE_CAMPO[i],
					(long long)obtenido[i], (long long)esperado[i]);
		}
	}
}

static void compara_avisos(const char *fun, int caso, const std::vector<int32_t> &obtenido,
		const std::vector<int32_t> &esperado) {
	if (obtenido == esperado) {
		return;
	}
	std::printf("%s, caso %d: avisos =", fun, caso);
	for (const int32_t x : obtenido) {
		std::printf(" %d", x);
	}
	std::printf("; Godot da");
	for (const int32_t x : esperado) {
		std::printf(" %d", x);
	}
	std::printf("\n");
}

int main(int argc, char **argv) {
	if (argc < 2) {
		return 2;
	}
	std::ifstream f(argv[1], std::ios::binary | std::ios::ate);
	if (!f) {
		std::printf("faltan datos\n");
		return 2;
	}
	std::vector<int32_t> d(static_cast<std::size_t>(f.tellg()) / 4);
	f.seekg(0);
	f.read(reinterpret_cast<char *>(d.data()), static_cast<std::streamsize>(d.size() * 4));
	if (d.size() < 4) {
		return 2;
	}
	auto p = d.begin() + 4;
	const auto toma = [&p](int64_t n) { auto i = p; p += n; return std::vector<int32_t>(i, p); };
	const auto paleta = toma(int64_t{ d[2] } * static_cast<int64_t>(VALORES_POR_CELDA));
	const auto capa_a = toma(int64_t{ d[0] } * d[1]);
	const auto capa_b = toma(int64_t{ d[0] } * d[1]);
	Mapa mapa;
	if (!mapa.cargar(d[0], d[1], paleta, capa_a, capa_b)) {
		return 2;
	}
	Lector l{ d, static_cast<std::size_t>(p - d.begin()) };
	int casos = 0;
	std::array<int, FUNCIONES> vistas{};
	std::array<int, CORTES> cortes_vistos{};
	while (l.i < d.size()) {
		const int fun = static_cast<int>(l.uno());
		if (fun < 0 || fun >= FUNCIONES) {
			return 2;
		}
		const char *const nombre = NOMBRE_FUNCION[fun];
		vistas[static_cast<std::size_t>(fun)]++;
		std::array<int64_t, ARGUMENTOS> g{};
		for (auto &x : g) {
			x = l.uno();
		}
		const int64_t bits = l.uno();
		const Entrada e{ (bits & 1) != 0, (bits & 2) != 0, (bits & 4) != 0, (bits & 8) != 0, (bits & 16) != 0,
			(bits & 32) != 0 };
		Mundo mundo = l.mundo();
		Jugador j = carga(l.estado());
		const int64_t cortes = l.uno();
		Tramo t;
		Avisos v;
		std::vector<int32_t> lista;
		Resultado r = llama(fun, mapa, j.c, e, mundo.a, g, t, v);
		bool mal = false;
		for (int64_t i = 0; i < cortes; i++) {
			const int64_t tipo = l.uno();
			const bool foto = l.uno() != 0;
			Estado antes{}, despues{};
			std::vector<int32_t> avisos_antes;
			Mundo nuevo = mundo;
			if (foto) {
				antes = l.estado();
				avisos_antes = l.avisos();
				despues = l.estado();
				nuevo = l.mundo();
			}
			if (mal) {
				continue;
			}
			atiende(j, e, mundo, v, lista);
			if (static_cast<int64_t>(r.corte) != tipo) {
				mal = true;
				if (fallos < 10) {
					std::printf("%s, caso %d: corte = %d; Godot da %d\n", nombre, casos, static_cast<int>(r.corte),
							static_cast<int>(tipo));
				}
				continue;
			}
			cortes_vistos[static_cast<std::size_t>(tipo)]++;
			if (foto) {
				if (estado_de(j) != antes || lista != avisos_antes) {
					mal = true;
					if (fallos < 10) {
						compara_estado(nombre, casos, "en el corte", estado_de(j), antes);
						compara_avisos(nombre, casos, lista, avisos_antes);
					}
					continue;
				}
				lista.clear();
				j = carga(despues);
				mundo = nuevo;
			}
			r.corte = fun == 2 ? aire_sigue(mapa, j.c, e, mundo.a, t, v) : suelo_sigue(mapa, j.c, mundo.a, t);
		}
		const Estado salida = l.estado();
		const std::vector<int32_t> avisos = l.avisos();
		const int64_t valor = l.uno();
		atiende(j, e, mundo, v, lista);
		if (!mal && r.corte == Corte::FIN && estado_de(j) == salida && lista == avisos && r.valor == valor) {
			casos++;
			continue;
		}
		if (fallos++ < 10 && !mal) {
			compara_estado(nombre, casos, "al final", estado_de(j), salida);
			compara_avisos(nombre, casos, lista, avisos);
			if (r.corte != Corte::FIN) {
				std::printf("%s, caso %d: corta %d y Godot no\n", nombre, casos, static_cast<int>(r.corte));
			}
			if (r.valor != valor) {
				std::printf("%s, caso %d: devuelve %lld; Godot da %lld\n", nombre, casos, (long long)r.valor,
						(long long)valor);
			}
		}
		casos++;
	}
	bool todo = l.i == d.size();
	for (int i = 0; i < FUNCIONES; i++) {
		if (vistas[static_cast<std::size_t>(i)] == 0) {
			std::printf("sin casos: %s\n", NOMBRE_FUNCION[i]);
			todo = false;
		}
	}
	for (const Corte k : { Corte::MATAR, Corte::RAMPA, Corte::ACCION }) {
		if (cortes_vistos[static_cast<std::size_t>(k)] == 0 && fallos == 0) {
			std::printf("sin cortes del tipo %d\n", static_cast<int>(k));
			todo = false;
		}
	}
	std::printf("%d casos, %d diferencias; cortes: matar %d, rampa %d, accion %d\n", casos, fallos, cortes_vistos[2],
			cortes_vistos[3], cortes_vistos[4]);
	return casos == d[3] && casos >= 20000 && todo && fallos == 0 ? 0 : 1;
}
