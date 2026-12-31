// Compara las habilidades de Knuckles (nucleo/knuckles/) y el tick completo con
// lo que volcó Godot en un acto: estado de salida, avisos en orden y valores
// devueltos de cada caso. Sin tolerancia.
#include "movimiento_comun.h"
#include "knuckles/caja.h"
#include "personajes/elenco.h"
#include "personajes/tick.h"

static constexpr std::size_t CAMPOS_DATOS = 5;
static constexpr std::size_t PROPIOS = 12;

static const char *const NOMBRE_PROPIO[PROPIOS] = { "planeo.estado", "planeo.giro", "planeo.recupera", "pared.estado",
	"pared.lado", "pared.cuadro", "pared.sentido", "pared.paso_borde", "pared.x_agarre", "pared.reloj_cuadro",
	"pared.ticks_borde", "pared.arreglo_borde" };

// El orden de FUNCIONES en vuelca_knuckles.gd.
static const char *const NOMBRE_FUNCION[] = { "ground_step", "roll_step", "air_step", "air_begin", "air_action", "land",
	"cancel", "cancel_lost_states", "reset", "shield_changed", "pose", "pose_frame", "pose_offset", "wall_side",
	"glide_angle", "hits_from_below", "breaks_monitors", "glide.try_start", "glide.step", "climb.try_grab",
	"climb.step", "glide.fall", "glide.stop", "climb.stop", "glide.expire_recover", "restore_radii" };
static constexpr int FUNCIONES = static_cast<int>(sizeof(NOMBRE_FUNCION) / sizeof(NOMBRE_FUNCION[0]));

using Propio = std::array<int64_t, PROPIOS>;

static void carga_propio(Knuckles &k, const Propio &e) {
	k.planeo.estado = static_cast<Planeo::Estado>(e[0]);
	k.planeo.giro = e[1];
	k.planeo.recupera = static_cast<Pose>(e[2]);
	k.pared.estado = static_cast<Escalada::Estado>(e[3]);
	k.pared.lado = e[4];
	k.pared.cuadro = e[5];
	k.pared.sentido = e[6];
	k.pared.paso_borde = e[7];
	k.pared.x_agarre = e[8];
	k.pared.reloj_cuadro = e[9];
	k.pared.ticks_borde = e[10];
	k.pared.arreglo_borde = e[11];
}

static Propio propio_de(const Knuckles &k) {
	return Propio{ static_cast<int64_t>(k.planeo.estado), k.planeo.giro, static_cast<int64_t>(k.planeo.recupera),
		static_cast<int64_t>(k.pared.estado), k.pared.lado, k.pared.cuadro, k.pared.sentido, k.pared.paso_borde,
		k.pared.x_agarre, k.pared.reloj_cuadro, k.pared.ticks_borde, k.pared.arreglo_borde };
}

static Datos lee_datos(Lector &l) {
	std::array<int64_t, CAMPOS_DATOS> m{};
	for (auto &x : m) {
		x = l.uno();
	}
	Datos d;
	d.muerto = m[0] != 0;
	d.herido = m[1] != 0;
	d.colgado = m[2] != 0;
	d.en_rampa = m[3] != 0;
	d.camara_arriba = m[4];
	return d;
}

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

struct Salida {
	Corte corte = Corte::FIN;
	int64_t valor = 0;
	int64_t valor_y = 0;
};

static Salida llama(int fun, Knuckles &k, Turno &t, Tramo &tr, int64_t argumento) {
	Personaje &quien = k;
	Salida r;
	Escalada::Resultado de_pared = Escalada::Resultado::SIGUE_EN_ELLA;
	switch (fun) {
		case 0: r.corte = tick_suelo(quien, t, tr); break;
		case 1: r.corte = tick_rodar(quien, t, tr); break;
		case 2: r.corte = tick_aire(quien, t, tr); break;
		case 3:
			r.valor = static_cast<int64_t>(quien.empieza_aire(t));
			r.corte = quien.inicio_cortado() ? Corte::MATAR : Corte::FIN;
			break;
		case 4: quien.accion_aire(t); break;
		case 5: quien.al_aterrizar(t); break;
		case 6: quien.cancela(t); break;
		case 7: quien.cancela_perdidos(t); break;
		case 8: quien.reinicia(t); break;
		case 9: quien.cambia_escudo(t); break;
		case 10: r.valor = static_cast<int64_t>(quien.pose(t)); break;
		case 11: r.valor = quien.cuadro_pose(); break;
		case 12: {
			const Punto p = quien.desfase_pose();
			r.valor = p.x;
			r.valor_y = p.y;
			break;
		}
		case 13: r.valor = quien.lado_pared(); break;
		case 14: r.valor = quien.angulo_planeo(); break;
		case 15: r.valor = quien.golpea_desde_abajo(t, 0, 0); break;
		case 16: r.valor = quien.rompe_monitores(); break;
		case 17: k.planeo.intenta(t); break;
		case 18: r.corte = k.planeo.paso(t, k.pared); break;
		case 19: r.valor = k.pared.intenta_agarrar(t, argumento); break;
		case 20:
			r.corte = k.pared.paso(t, de_pared);
			r.valor = static_cast<int64_t>(de_pared);
			break;
		case 21: k.planeo.cae(t); break;
		case 22: k.planeo.para(t); break;
		case 23: k.pared.para(t); break;
		case 24: k.planeo.caduca_recuperacion(t); break;
		case 25: restaura_radios(t.mapa, t.c, argumento != 0); break;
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
	std::vector<Punto> pasos_borde(static_cast<std::size_t>(l.uno()));
	for (auto &p : pasos_borde) {
		p.x = l.uno();
		p.y = l.uno();
	}
	int casos = 0;
	int fallos = 0;
	int cortados = 0;
	std::array<int, FUNCIONES> vistas{};
	std::array<int, FUNCIONES> fallan{};
	while (l.i < d.size()) {
		const int fun = static_cast<int>(l.uno());
		if (fun < 0 || fun >= FUNCIONES) {
			return 2;
		}
		const char *const nombre = NOMBRE_FUNCION[fun];
		vistas[static_cast<std::size_t>(fun)]++;
		const int64_t argumento = l.uno();
		const Entrada e = entrada_de(l.uno());
		const Mundo mundo = l.mundo();
		const Datos datos = lee_datos(l);
		Jugador j = carga(l.estado());
		Elenco elenco;
		Knuckles &k = elenco.knuckles;
		k.pared.pasos_borde = pasos_borde;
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
		const int64_t valor_y = l.uno();

		Avisos v;
		Tramo tr;
		Turno t{ mapa, j.c, e, mundo.a, datos, v };
		std::vector<int32_t> lista;
		Salida r = llama(fun, k, t, tr, argumento);
		while (r.corte == Corte::MATAR || r.corte == Corte::RAMPA) {
			cortados++;
			atiende(j, e, mundo, v, lista);
			// Las funciones de una pieza se terminan por la suya.
			if (fun == 18) {
				k.planeo.sigue(t, k.pared);
				r.corte = Corte::FIN;
			} else if (fun == 20) {
				Escalada::Resultado de_pared = Escalada::Resultado::SIGUE_EN_ELLA;
				k.pared.sigue(t, de_pared);
				r.valor = static_cast<int64_t>(de_pared);
				r.corte = Corte::FIN;
			} else {
				r.corte = tick_sigue(k, t, tr, fun == 2 || fun == 3);
			}
		}
		atiende(j, e, mundo, v, lista);
		casos++;
		const Estado obtenido = estado_de(j);
		const Propio propio = propio_de(k);
		if (r.corte == Corte::FIN && obtenido == salida && propio == propio_salida && lista == avisos &&
				r.valor == valor && r.valor_y == valor_y) {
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
			std::printf("%s, caso %d: avisos distintos\n", nombre, casos);
		}
		if (r.valor != valor || r.valor_y != valor_y) {
			std::printf("%s, caso %d: devuelve %lld, %lld; Godot da %lld, %lld\n", nombre, casos, (long long)r.valor,
					(long long)r.valor_y, (long long)valor, (long long)valor_y);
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
	std::printf("%d casos, %d cortes, %d diferencias\n", casos, cortados, fallos);
	return casos == d[3] && casos >= 15000 && cortados > 0 && todo && fallos == 0 ? 0 : 1;
}
