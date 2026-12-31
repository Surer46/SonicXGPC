// Compara el jugador sobre el terreno con lo que volcó Godot en un acto: estado
// completo de salida y valor devuelto de cada caso. Sin tolerancia.
// ctest-datos: jugador_{acto}.bin
#include "jugador_terreno.h"
#include "md_trig.h"
#include "pista.h"
#include "sensores.h"
#include "superficie.h"
#include <array>
#include <cstdio>
#include <fstream>
#include <vector>

using namespace cosmic;

static constexpr std::size_t CAMPOS = 24;
static constexpr std::size_t ARGUMENTOS = 5;
static constexpr std::size_t DEVUELTOS = 3;
static constexpr std::size_t POR_CASO = 1 + ARGUMENTOS + 2 * CAMPOS + DEVUELTOS;

static const char *const NOMBRE_CAMPO[CAMPOS] = { "x_sub", "y_sub", "xsp", "ysp", "gsp", "ground_angle",
	"grounded", "pushing", "rolling", "on_object", "capa", "width_radius", "height_radius", "ancho_personaje",
	"alto_personaje", "stand_rise", "ranura_primaria", "ranura_secundaria", "cruzado_primario",
	"cruzado_secundario", "move_lock", "spindash", "drowning", "balance" };

// El orden de FUNCIONES en vuelca_jugador_terreno.gd.
static const char *const NOMBRE_FUNCION[] = {
	"check_floor", "check_ceiling", "check_right_ceiling_dist", "check_left_ceiling_dist",
	"check_right_wall_dist", "check_left_wall_dist", "sense_floor", "sense_ceiling",
	"sense_right_wall", "sense_left_wall", "find_floor", "nearest",
	"runnable", "is_steep", "_cast", "update_balance",
	"_probe_floor", "center_in_solid", "solid_at", "can_stand",
	"push_down", "keep_center_out", "push_off_wall_ledge", "_wall_dist_at",
	"wall_dist", "check_walls_on_ground", "_floor_reaches_push_sensor", "_hit_wall",
	"_calc_room_in_front", "_push_sensor_point", "wall_room", "round_quadrant",
	"angle_pos", "_try_other_quadrant", "_angle_pos_in", "_sonic_angle",
	"_angle_gap", "calc_room_over_head", "PlayerTerrain.check_floor", "sbyte",
	"traction", "keep_on_track", "curves_ahead", "curves_to_floor",
	"_walk_to_floor_curve", "_step_count", "_count_steps", "_walk_fine_inward",
	"_walk", "_set_speed", "_is_inward", "_ends_steep",
};
static constexpr int FUNCIONES = static_cast<int>(sizeof(NOMBRE_FUNCION) / sizeof(NOMBRE_FUNCION[0]));

using Estado = std::array<int64_t, CAMPOS>;
using Valores = std::array<int64_t, DEVUELTOS>;

static Cuerpo carga(const Estado &e) {
	Cuerpo c;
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
	return c;
}

static Estado estado_de(const Cuerpo &c) {
	return Estado{ c.x_sub, c.y_sub, c.xsp, c.ysp, c.gsp, c.ground_angle, c.grounded, c.pushing, c.rolling,
		c.on_object, c.capa, c.width_radius, c.height_radius, c.ancho_personaje, c.alto_personaje, c.stand_rise,
		c.ranuras[0], c.ranuras[1], c.cruzados[0], c.cruzados[1], c.move_lock, c.spindash, c.drowning, c.balance };
}

static Valores uno(int64_t x, int64_t y = 0, int64_t z = 0) {
	return Valores{ x, y, z };
}

static Valores par(const Par &p) {
	return uno(p.cerca, p.lejos, p.angulo);
}

static Valores llama(int fun, const Mapa &m, Cuerpo &c, const std::array<int64_t, ARGUMENTOS> &a) {
	switch (fun) {
		case 0: return par(par_suelo(m, c, a[0], a[1], a[2], a[3]));
		case 1: return par(par_techo(m, c, a[0], a[1], a[2], a[3]));
		case 2: return par(par_derecha(m, c, a[0], a[1], a[2], a[3]));
		case 3: return par(par_izquierda(m, c, a[0], a[1], a[2], a[3]));
		case 4: return uno(pared_derecha_aire(m, c, a[0], a[1]));
		case 5: return uno(pared_izquierda_aire(m, c, a[0], a[1]));
		case 6: return uno(sensor_suelo(m, c, a[0], a[1], a[2], a[3] == 1));
		case 7: return uno(sensor_techo(m, c, a[0], a[1], a[2], a[3] == 1));
		case 8: return uno(sensor_pared_derecha(m, c, a[0], a[1], a[2], a[3] == 1));
		case 9: return uno(sensor_pared_izquierda(m, c, a[0], a[1], a[2], a[3] == 1));
		case 10:
			return uno(sensor(m, c, (a[2] & 1) != 0, a[0], a[1], (a[2] & 2) != 0 ? 16 : -16, (a[2] & 4) != 0, a[3],
					(a[2] & 8) != 0));
		case 11: return par(mas_cercano(a[0], a[1], a[2], c));
		case 12: return uno(transitable(m, c, a[0]));
		case 13: return uno(es_empinada(a[0]));
		case 14: return uno(lanza(m, c, a[0], a[1], cos_md(a[2]), sin_md(a[2]), a[3], a[4]));
		case 15: equilibrio(m, c); break;
		case 16: {
			const Sonda s = sonda_suelo(m, c, a[0], a[1]);
			return uno(s.distancia, s.hay_celda);
		}
		case 17: return uno(centro_en_solido(m, c));
		case 18: return uno(solido_jugador(m, c, a[0], a[1]));
		case 19: return uno(cabe_de_pie(m, c));
		case 20: return uno(empuja_abajo(m, c, a[0]));
		case 21: return uno(centro_fuera(m, c, a[0], a[1]));
		case 22: return uno(aparta_del_borde(m, c));
		case 23: return uno(distancia_pared_en(m, c, a[0], a[1]));
		case 24: return uno(distancia_pared(m, c, a[0]));
		case 25: paredes_en_suelo(m, c); break;
		case 26: return uno(suelo_llega_al_sensor(m, c, Punto{ a[0], a[1] }));
		case 27: golpe_pared(c); break;
		case 28: return uno(sitio_delante(m, c, a[0], a[1] == 1));
		case 29: {
			const Punto p = punto_empuje(a[0], a[1], a[2]);
			return uno(p.x, p.y);
		}
		case 30: return uno(sitio_pared(m, c, a[0]));
		case 31: return uno(redondea_cuadrante(a[0]));
		case 32: return uno(pos_angulo(m, c));
		case 33: prueba_otro_cuadrante(m, c, a[0], a[1]); break;
		case 34: return uno(pos_angulo_en(m, c, a[0]));
		case 35: return uno(angulo_sonic(c, a[0], a[1]));
		case 36: return uno(separacion_angulo(c, a[0]));
		case 37: return uno(sitio_arriba(m, c, a[0]));
		case 38: return par(suelo_bajo_pies(m, c));
		case 39: return uno(con_signo(a[0]));
		case 40: traccion(c); break;
		case 41: return uno(sigue_en_pista(m, c, a[0], a[1], a[2], a[3]));
		case 42: return uno(curva_delante(m, c));
		case 43: return uno(curva_hasta_suelo(m, c, a[0], a[1], a[2], a[3], a[4]));
		case 44: return uno(camina_hasta_curva(m, c, a[0], a[1], a[2], a[3]));
		case 45: return uno(pasos_del_tick(c));
		case 46: return uno(cuenta_pasos(c, a[0]));
		case 47: return uno(camina_fino_dentro(m, c, a[0], a[1]));
		case 48: return uno(camina(m, c, a[0], a[1]));
		case 49: pon_velocidad(c); break;
		case 50: return uno(hacia_dentro(c, a[0]));
		case 51: return uno(acaba_empinada(a[0], a[1]));
		default: break;
	}
	return uno(0);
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
	int casos = 0, fallos = 0;
	std::array<int, FUNCIONES> vistas{};
	for (; d.end() - p >= static_cast<std::ptrdiff_t>(POR_CASO); p += POR_CASO, casos++) {
		const int fun = p[0];
		if (fun < 0 || fun >= FUNCIONES) {
			return 2;
		}
		vistas[static_cast<std::size_t>(fun)]++;
		std::array<int64_t, ARGUMENTOS> a{};
		Estado entrada{}, salida{};
		Valores esperado{};
		for (std::size_t i = 0; i < ARGUMENTOS; i++) {
			a[i] = p[static_cast<std::ptrdiff_t>(1 + i)];
		}
		for (std::size_t i = 0; i < CAMPOS; i++) {
			entrada[i] = p[static_cast<std::ptrdiff_t>(1 + ARGUMENTOS + i)];
			salida[i] = p[static_cast<std::ptrdiff_t>(1 + ARGUMENTOS + CAMPOS + i)];
		}
		for (std::size_t i = 0; i < DEVUELTOS; i++) {
			esperado[i] = p[static_cast<std::ptrdiff_t>(1 + ARGUMENTOS + 2 * CAMPOS + i)];
		}
		Cuerpo c = carga(entrada);
		const Valores devuelto = llama(fun, mapa, c, a);
		const Estado obtenido = estado_de(c);
		if (obtenido == salida && devuelto == esperado) {
			continue;
		}
		if (fallos++ >= 10) {
			continue;
		}
		for (std::size_t i = 0; i < CAMPOS; i++) {
			if (obtenido[i] != salida[i]) {
				std::printf("%s, caso %d: %s = %lld; Godot da %lld\n", NOMBRE_FUNCION[fun], casos, NOMBRE_CAMPO[i],
						(long long)obtenido[i], (long long)salida[i]);
			}
		}
		for (std::size_t i = 0; i < DEVUELTOS; i++) {
			if (devuelto[i] != esperado[i]) {
				std::printf("%s, caso %d: devuelto[%d] = %lld; Godot da %lld\n", NOMBRE_FUNCION[fun], casos,
						static_cast<int>(i), (long long)devuelto[i], (long long)esperado[i]);
			}
		}
	}
	bool todas = true;
	for (int i = 0; i < FUNCIONES; i++) {
		if (vistas[static_cast<std::size_t>(i)] == 0) {
			std::printf("sin casos: %s\n", NOMBRE_FUNCION[i]);
			todas = false;
		}
	}
	std::printf("%d casos, %d diferencias\n", casos, fallos);
	return casos == d[3] && casos >= 20000 && todas && fallos == 0 ? 0 : 1;
}
