// Compara las habilidades de Sonic, Tails y los escudos (personajes/) y el tick
// completo con lo que volcó Godot en un acto: estado de salida, avisos en orden y
// valor devuelto de cada caso. Sin tolerancia.
#include "movimiento_comun.h"
#include "personajes/elenco.h"
#include "personajes/tick.h"

static constexpr std::size_t ARGUMENTOS = 4;
static constexpr std::size_t CAMPOS_DATOS = 11;
static constexpr std::size_t PROPIOS = 20;

static const char *const NOMBRE_PROPIO[PROPIOS] = { "peelout.activo", "peelout.contador", "chaos.contador",
	"chaos.disparado", "pared.pegado", "pared.contador", "pared.lado", "pared.hueco", "escudos.movimiento",
	"escudos.usado", "escudos.rebote_pendiente", "vuelo.activo", "vuelo.ticks", "vuelo.aleteo", "vuelo.lanzado",
	"vuelo.muestra", "rastro_x", "rastro_y", "sobre_objeto", "rastro_reiniciado" };

// El orden de HABILIDADES en vuelca_habilidades.gd.
static const char *const NOMBRE_FUNCION[] = {
	"ground_step", "roll_step", "air_step",
	"ground_action", "air_begin", "air_action",
	"swap_action", "land", "rebound_before_move",
	"rebound_after_move", "speed_after_move",
	"cancel_lost_states", "cancel_charge", "cancel",
	"shield_changed", "reset", "shield_move",
	"is_boosting", "hits_from_below", "pose",
	"rising", "pose_ticks", "wall_side",
	"wall_gap", "swap_use", "has_swap_use",
	"peelout.try_start", "peelout.step",
	"wall.try_wall_stick", "wall.wall_stuck_step",
	"shield.try_start", "shield.land",
	"shield.check_external_bounce", "shield.bounce",
	"flight.step", "flight.drop_into_ball", "flight.stop",
};
static constexpr int FUNCIONES = static_cast<int>(sizeof(NOMBRE_FUNCION) / sizeof(NOMBRE_FUNCION[0]));

using Propio = std::array<int64_t, PROPIOS>;

struct Caso {
	Jugador j;
	Elenco elenco;
	int64_t sobre_objeto = 0;
	int64_t rastro_reiniciado = 0;
};

static void carga_propio(Caso &k, const Propio &e) {
	Sonic &s = k.elenco.sonic;
	Vuelo &v = k.elenco.tails.vuelo;
	s.peelout.activo = e[0] != 0;
	s.peelout.contador = e[1];
	s.chaos.contador = e[2];
	s.chaos.disparado = e[3] != 0;
	s.pared.pegado = e[4] != 0;
	s.pared.contador = e[5];
	s.pared.lado = e[6];
	s.pared.hueco = e[7];
	s.escudos.movimiento = static_cast<Escudos::Movimiento>(e[8]);
	s.escudos.usado = e[9] != 0;
	s.escudos.rebote_pendiente = e[10] != 0;
	v.activo = e[11] != 0;
	v.ticks = e[12];
	v.aleteo = e[13];
	v.lanzado = e[14] != 0;
	v.muestra = static_cast<Vuelo::Muestra>(e[15]);
	s.escudos.rastro_x = e[16];
	s.escudos.rastro_y = e[17];
	k.sobre_objeto = e[18];
	k.rastro_reiniciado = e[19];
}

static Propio propio_de(const Caso &k) {
	const Sonic &s = k.elenco.sonic;
	const Vuelo &v = k.elenco.tails.vuelo;
	return Propio{ s.peelout.activo, s.peelout.contador, s.chaos.contador, s.chaos.disparado, s.pared.pegado,
		s.pared.contador, s.pared.lado, s.pared.hueco, static_cast<int64_t>(s.escudos.movimiento),
		s.escudos.usado, s.escudos.rebote_pendiente, v.activo, v.ticks, v.aleteo, v.lanzado,
		static_cast<int64_t>(v.muestra), s.escudos.rastro_x, s.escudos.rastro_y, k.sobre_objeto,
		k.rastro_reiniciado };
}

static Datos lee_datos(Lector &l) {
	std::array<int64_t, CAMPOS_DATOS> m{};
	for (auto &x : m) {
		x = l.uno();
	}
	Datos d;
	d.muerto = m[0] != 0;
	d.herido = m[1] != 0;
	d.invencible = m[2] != 0;
	d.colgado = m[3] != 0;
	d.en_rampa = m[4] != 0;
	d.es_knuckles = m[5] != 0;
	d.borde_izquierdo = m[6] != 0;
	d.borde_derecho = m[7] != 0;
	d.escudo = static_cast<Escudo>(m[8]);
	d.camara_arriba = m[9];
	d.tick = m[10];
	return d;
}

// Lo que haría quien llama: los avisos de mirada, rastro y objeto se aplican; el
// resto va a la lista, los efectos con hacia dónde miran.
static void atiende(Caso &k, const Entrada &e, const Mundo &m, Avisos &v, std::vector<int32_t> &lista) {
	for (std::size_t i = 0; i < v.cuantos; i++) {
		switch (v.lista[i]) {
			case Aviso::MIRADA_RESET: mira_reset(k.j); break;
			case Aviso::MIRADA_VUELVE: mira_vuelve(k.j); break;
			case Aviso::MIRADA_MIRA: mira(k.j, e, m.mirada_mueve_camara); break;
			case Aviso::REINICIA_RASTRO: k.rastro_reiniciado = 1; break;
			case Aviso::SUELTA_OBJETO: k.sobre_objeto = 0; break;
			default:
				lista.push_back(static_cast<int32_t>(v.lista[i]) | (v.izquierda[i] ? 256 : 0));
				break;
		}
	}
	v.cuantos = 0;
}

struct Resultado {
	Corte corte = Corte::FIN;
	int64_t valor = 0;
};

static Resultado llama(int fun, Personaje &quien, Caso &k, Turno &t, Tramo &tr,
		const std::array<int64_t, ARGUMENTOS> &g) {
	Sonic &s = k.elenco.sonic;
	Vuelo &vuelo = k.elenco.tails.vuelo;
	Resultado r;
	switch (fun) {
		case 0: r.corte = tick_suelo(quien, t, tr); break;
		case 1: r.corte = tick_rodar(quien, t, tr); break;
		case 2: r.corte = tick_aire(quien, t, tr); break;
		case 3: {
			const Corte c = quien.accion_suelo(t, tr);
			r.valor = c != Corte::SIGUE;
			r.corte = c == Corte::SIGUE ? Corte::FIN : c;
			break;
		}
		case 4: r.valor = static_cast<int64_t>(quien.empieza_aire(t)); break;
		case 5: quien.accion_aire(t); break;
		case 6: quien.cambio_aire(t); break;
		case 7: quien.al_aterrizar(t); break;
		case 8: quien.rebote_antes(t); break;
		case 9: quien.rebote_despues(t); break;
		case 10: quien.velocidad_despues(t); break;
		case 11: quien.cancela_perdidos(t); break;
		case 12: quien.corta_carga(); break;
		case 13: quien.cancela(t); break;
		case 14: quien.cambia_escudo(t); break;
		case 15: quien.reinicia(t); break;
		case 16: r.valor = quien.movimiento_escudo(); break;
		case 17: r.valor = quien.impulsando(t); break;
		case 18: r.valor = quien.golpea_desde_abajo(t, g[0], g[1]); break;
		case 19: r.valor = static_cast<int64_t>(quien.pose(t)); break;
		case 20: r.valor = quien.sube(t); break;
		case 21: r.valor = quien.ticks_pose(); break;
		case 22: r.valor = quien.lado_pared(); break;
		case 23: r.valor = quien.hueco_pared(); break;
		case 24: r.valor = static_cast<int64_t>(quien.uso_cambio()); break;
		case 25: r.valor = quien.usa_cambio(); break;
		case 26: r.valor = s.peelout.intenta(t); break;
		case 27: r.corte = s.peelout.paso(t, tr); break;
		case 28: r.valor = s.pared.intenta(t); break;
		case 29: r.valor = s.pared.paso(s, t); break;
		case 30: s.escudos.intenta(t); break;
		case 31: s.escudos.aterriza_con_escudo(); break;
		case 32: s.escudos.rebote_de_fuera(t.c); break;
		case 33: s.escudos.rebota(t); break;
		case 34: vuelo.paso(t); break;
		case 35: vuelo.cae_en_bola(t); break;
		case 36: vuelo.para(t); break;
		default: break;
	}
	return r;
}

int main(int argc, char **argv) {
	if (argc < 2) {
		return 2;
	}
	std::vector<int32_t> d;
	Mapa mapa;
	std::size_t inicio = 0;
	if (!lee_volcado(argv[1], d, mapa, inicio)) {
		return 2;
	}
	Lector l{ d, inicio };
	int casos = 0;
	int fallos = 0;
	std::array<int, FUNCIONES> vistas{};
	std::array<int, FUNCIONES> fallan{};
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
		const Entrada e = entrada_de(l.uno());
		const Quien quien = static_cast<Quien>(l.uno());
		const Mundo mundo = l.mundo();
		const Datos datos = lee_datos(l);
		Caso k;
		k.j = carga(l.estado());
		Propio entrada{};
		for (auto &x : entrada) {
			x = l.uno();
		}
		carga_propio(k, entrada);
		const Estado salida = l.estado();
		Propio propio_salida{};
		for (auto &x : propio_salida) {
			x = l.uno();
		}
		const std::vector<int32_t> avisos = l.avisos();
		const int64_t valor = l.uno();

		Avisos v;
		Tramo tr;
		Turno t{ mapa, k.j.c, e, mundo.a, datos, v };
		Personaje &personaje = k.elenco.de(quien);
		std::vector<int32_t> lista;
		Resultado r = llama(fun, personaje, k, t, tr, g);
		while (r.corte == Corte::MATAR || r.corte == Corte::RAMPA) {
			atiende(k, e, mundo, v, lista);
			r.corte = tick_sigue(personaje, t, tr, fun == 2);
		}
		atiende(k, e, mundo, v, lista);
		casos++;
		const Estado obtenido = estado_de(k.j);
		const Propio propio = propio_de(k);
		if (r.corte == Corte::FIN && obtenido == salida && propio == propio_salida && lista == avisos
				&& r.valor == valor) {
			continue;
		}
		fallan[static_cast<std::size_t>(fun)]++;
		if (fallos++ >= 10) {
			continue;
		}
		for (std::size_t i = 0; i < CAMPOS; i++) {
			if (obtenido[i] != salida[i]) {
				std::printf("%s, caso %d: %s = %lld; Godot da %lld\n", nombre, casos, NOMBRE_CAMPO[i],
						(long long)obtenido[i], (long long)salida[i]);
			}
		}
		for (std::size_t i = 0; i < PROPIOS; i++) {
			if (propio[i] != propio_salida[i]) {
				std::printf("%s, caso %d: %s = %lld; Godot da %lld\n", nombre, casos, NOMBRE_PROPIO[i],
						(long long)propio[i], (long long)propio_salida[i]);
			}
		}
		if (lista != avisos) {
			std::printf("%s, caso %d: avisos =", nombre, casos);
			for (const int32_t x : lista) {
				std::printf(" %d", x);
			}
			std::printf("; Godot da");
			for (const int32_t x : avisos) {
				std::printf(" %d", x);
			}
			std::printf("\n");
		}
		if (r.valor != valor) {
			std::printf("%s, caso %d: devuelve %lld; Godot da %lld\n", nombre, casos, (long long)r.valor,
					(long long)valor);
		}
	}
	bool todo = l.i == d.size();
	for (int i = 0; i < FUNCIONES; i++) {
		if (vistas[static_cast<std::size_t>(i)] == 0) {
			std::printf("sin casos: %s\n", NOMBRE_FUNCION[i]);
			todo = false;
		}
		if (fallan[static_cast<std::size_t>(i)] != 0) {
			std::printf("fallan en %s: %d\n", NOMBRE_FUNCION[i], fallan[static_cast<std::size_t>(i)]);
		}
	}
	std::printf("%d casos, %d diferencias\n", casos, fallos);
	return casos == d[3] && casos >= 15000 && todo && fallos == 0 ? 0 : 1;
}
