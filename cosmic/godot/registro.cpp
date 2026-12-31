// Capa delgada entre Godot y el núcleo. Aquí no hay cálculo.
#include "jugador_terreno.h"
#include "md_trig.h"
#include "movimiento_aire.h"
#include "movimiento_rodar.h"
#include "estado/cambiadores.h"
#include "estado/rampas.h"
#include "movimiento_suelo.h"
#include "pista.h"
#include "superficie.h"
#include "terreno.h"
#include <gdextension_interface.h>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>

using namespace godot;

namespace {

// Orden único de campos del estado que cruza entre GDScript y C++.
// Debe coincidir exactamente con port/engine/simulation/player/terrain/cosmic_body.gd.
enum Campo : int64_t {
	X_SUB = 0,
	Y_SUB,
	XSP,
	YSP,
	GSP,
	GROUND_ANGLE,
	GROUNDED,
	PUSHING,
	ROLLING,
	ON_OBJECT,
	CAPA,
	WIDTH_RADIUS,
	HEIGHT_RADIUS,
	ANCHO_PERSONAJE,
	ALTO_PERSONAJE,
	STAND_RISE,
	RANURA_0,
	RANURA_1,
	CRUZADO_0,
	CRUZADO_1,
	TOTAL_ENTRADA,
	// Las operaciones del terreno cruzan hasta aquí y devuelven además:
	RESULTADO = TOTAL_ENTRADA,
	TOTAL_SALIDA,
	// Los movimientos siguen con lo que solo ellos leen o escriben.
	MOVE_LOCK = TOTAL_ENTRADA,
	SPINDASH,
	DROWNING,
	BALANCE,
	ANCHO_RODANDO,
	ALTO_RODANDO,
	JUMPING,
	ROLLJUMPING,
	FACING_LEFT,
	SKIDDING,
	DUCKING,
	SPINDASH_COUNTER,
	HORIZ_SCROLL_DELAY,
	IN_ROLL_TUNNEL,
	CHAIN_BONUS,
	SPRING_LAUNCHED,
	FELL_OUT,
	TOTAL_MOVIMIENTO,
	// Vuelta de un movimiento: estado, corte, avisos y tramo.
	CORTE = TOTAL_MOVIMIENTO,
	CUANTOS_AVISOS,
	AVISOS,
	TRAMO = AVISOS + 16,
	TRAMO_FASE = TRAMO,
	TRAMO_X0,
	TRAMO_Y0,
	TRAMO_ANGULO0,
	TRAMO_HUNDIDO0,
	TRAMO_DX,
	TRAMO_DY,
	TRAMO_TOPE_RODAR,
	TRAMO_IMPULSADO,
	TOTAL_VUELTA
};

// Orden único de cosmic::Ajustes. Debe coincidir con Setting en
// port/engine/simulation/player/moves/cosmic_moves.gd.
enum Ajuste : int64_t {
	BAJO_AGUA = 0,
	ZAPATILLAS,
	SUPER_ACTIVO,
	SUPER_TOPE,
	SUPER_ACEL,
	SUPER_FRENO,
	SUPER_TOPE_AGUA,
	SUPER_ACEL_AGUA,
	SUPER_FRENO_AGUA,
	FUERZA_SALTO,
	FUERZA_SALTO_AGUA,
	FUERZA_SALTO_SUPER,
	PLUMA,
	TABLA,
	BALANCE_OBJETO,
	LIMITE_IZQUIERDO,
	BORDE_DERECHO,
	BORDE_INFERIOR,
	MATA_AL_CAER,
	MIRA_RAMPAS,
	CAJA_AL_ATERRIZAR,
	TOTAL_AJUSTES
};

// Bits de la entrada (cosmic::Entrada), como en cosmic_moves.gd.
enum BitEntrada : int64_t {
	BIT_LEFT = 1,
	BIT_RIGHT = 2,
	BIT_UP = 4,
	BIT_DOWN = 8,
	BIT_JUMP_PRESSED = 16,
	BIT_JUMP_HELD = 32,
	BIT_SWAP_PRESSED = 64
};

cosmic::Cuerpo lee_cuerpo(const PackedInt64Array &e) {
	const int64_t *p = e.ptr();
	cosmic::Cuerpo c;
	c.x_sub = p[X_SUB];
	c.y_sub = p[Y_SUB];
	c.xsp = p[XSP];
	c.ysp = p[YSP];
	c.gsp = p[GSP];
	c.ground_angle = p[GROUND_ANGLE];
	c.grounded = p[GROUNDED] != 0;
	c.pushing = p[PUSHING] != 0;
	c.rolling = p[ROLLING] != 0;
	c.on_object = p[ON_OBJECT] != 0;
	c.capa = p[CAPA];
	c.width_radius = p[WIDTH_RADIUS];
	c.height_radius = p[HEIGHT_RADIUS];
	c.ancho_personaje = p[ANCHO_PERSONAJE];
	c.alto_personaje = p[ALTO_PERSONAJE];
	c.stand_rise = p[STAND_RISE];
	c.ranuras[0] = p[RANURA_0];
	c.ranuras[1] = p[RANURA_1];
	c.cruzados[0] = p[CRUZADO_0];
	c.cruzados[1] = p[CRUZADO_1];
	return c;
}

void escribe_cuerpo(const cosmic::Cuerpo &c, int64_t resultado, PackedInt64Array &s) {
	int64_t *p = s.ptrw();
	p[X_SUB] = c.x_sub;
	p[Y_SUB] = c.y_sub;
	p[XSP] = c.xsp;
	p[YSP] = c.ysp;
	p[GSP] = c.gsp;
	p[GROUND_ANGLE] = c.ground_angle;
	p[GROUNDED] = c.grounded ? 1 : 0;
	p[PUSHING] = c.pushing ? 1 : 0;
	p[ROLLING] = c.rolling ? 1 : 0;
	p[ON_OBJECT] = c.on_object ? 1 : 0;
	p[CAPA] = c.capa;
	p[WIDTH_RADIUS] = c.width_radius;
	p[HEIGHT_RADIUS] = c.height_radius;
	p[ANCHO_PERSONAJE] = c.ancho_personaje;
	p[ALTO_PERSONAJE] = c.alto_personaje;
	p[STAND_RISE] = c.stand_rise;
	p[RANURA_0] = c.ranuras[0];
	p[RANURA_1] = c.ranuras[1];
	p[CRUZADO_0] = c.cruzados[0];
	p[CRUZADO_1] = c.cruzados[1];
	p[RESULTADO] = resultado;
}

cosmic::Cuerpo lee_movimiento(const PackedInt64Array &e) {
	cosmic::Cuerpo c = lee_cuerpo(e);
	const int64_t *p = e.ptr();
	c.move_lock = p[MOVE_LOCK];
	c.spindash = p[SPINDASH] != 0;
	c.drowning = p[DROWNING] != 0;
	c.balance = p[BALANCE];
	c.ancho_rodando = p[ANCHO_RODANDO];
	c.alto_rodando = p[ALTO_RODANDO];
	c.jumping = p[JUMPING] != 0;
	c.rolljumping = p[ROLLJUMPING] != 0;
	c.facing_left = p[FACING_LEFT] != 0;
	c.skidding = p[SKIDDING] != 0;
	c.ducking = p[DUCKING] != 0;
	c.spindash_counter = p[SPINDASH_COUNTER];
	c.horiz_scroll_delay = p[HORIZ_SCROLL_DELAY];
	c.in_roll_tunnel = p[IN_ROLL_TUNNEL] != 0;
	c.chain_bonus = p[CHAIN_BONUS];
	c.spring_launched = p[SPRING_LAUNCHED] != 0;
	c.fell_out = p[FELL_OUT] != 0;
	return c;
}

cosmic::Entrada lee_entrada(int64_t bits) {
	cosmic::Entrada e;
	e.left = (bits & BIT_LEFT) != 0;
	e.right = (bits & BIT_RIGHT) != 0;
	e.up = (bits & BIT_UP) != 0;
	e.down = (bits & BIT_DOWN) != 0;
	e.jump_pressed = (bits & BIT_JUMP_PRESSED) != 0;
	e.jump_held = (bits & BIT_JUMP_HELD) != 0;
	e.swap_pressed = (bits & BIT_SWAP_PRESSED) != 0;
	return e;
}

cosmic::Ajustes lee_ajustes(const PackedInt64Array &e) {
	const int64_t *p = e.ptr();
	cosmic::Ajustes a;
	a.bajo_agua = p[BAJO_AGUA] != 0;
	a.zapatillas = p[ZAPATILLAS] != 0;
	a.super_activo = p[SUPER_ACTIVO] != 0;
	a.super_tope = p[SUPER_TOPE];
	a.super_acel = p[SUPER_ACEL];
	a.super_freno = p[SUPER_FRENO];
	a.super_tope_agua = p[SUPER_TOPE_AGUA];
	a.super_acel_agua = p[SUPER_ACEL_AGUA];
	a.super_freno_agua = p[SUPER_FRENO_AGUA];
	a.fuerza_salto = p[FUERZA_SALTO];
	a.fuerza_salto_agua = p[FUERZA_SALTO_AGUA];
	a.fuerza_salto_super = p[FUERZA_SALTO_SUPER];
	a.pluma = p[PLUMA] != 0;
	a.tabla = p[TABLA] != 0;
	a.balance_objeto = p[BALANCE_OBJETO];
	a.limite_izquierdo = p[LIMITE_IZQUIERDO];
	a.borde_derecho = p[BORDE_DERECHO];
	a.borde_inferior = p[BORDE_INFERIOR];
	a.mata_al_caer = p[MATA_AL_CAER] != 0;
	a.mira_rampas = p[MIRA_RAMPAS] != 0;
	a.caja_al_aterrizar = p[CAJA_AL_ATERRIZAR] != 0;
	return a;
}

cosmic::Tramo lee_tramo(const PackedInt64Array &e) {
	const int64_t *p = e.ptr();
	cosmic::Tramo t;
	t.fase = static_cast<cosmic::Tramo::Fase>(p[TRAMO_FASE]);
	t.x0 = p[TRAMO_X0];
	t.y0 = p[TRAMO_Y0];
	t.angulo0 = p[TRAMO_ANGULO0];
	t.hundido0 = p[TRAMO_HUNDIDO0];
	t.dx = p[TRAMO_DX];
	t.dy = p[TRAMO_DY];
	t.tope_rodar = p[TRAMO_TOPE_RODAR] != 0;
	t.impulsado = p[TRAMO_IMPULSADO] != 0;
	return t;
}

PackedInt64Array vuelta(const cosmic::Cuerpo &c, int64_t corte, const cosmic::Avisos &v, const cosmic::Tramo &t) {
	PackedInt64Array salida;
	salida.resize(TOTAL_VUELTA);
	escribe_cuerpo(c, 0, salida); // RESULTADO cae en MOVE_LOCK: se escribe después.
	int64_t *p = salida.ptrw();
	p[MOVE_LOCK] = c.move_lock;
	p[SPINDASH] = c.spindash ? 1 : 0;
	p[DROWNING] = c.drowning ? 1 : 0;
	p[BALANCE] = c.balance;
	p[ANCHO_RODANDO] = c.ancho_rodando;
	p[ALTO_RODANDO] = c.alto_rodando;
	p[JUMPING] = c.jumping ? 1 : 0;
	p[ROLLJUMPING] = c.rolljumping ? 1 : 0;
	p[FACING_LEFT] = c.facing_left ? 1 : 0;
	p[SKIDDING] = c.skidding ? 1 : 0;
	p[DUCKING] = c.ducking ? 1 : 0;
	p[SPINDASH_COUNTER] = c.spindash_counter;
	p[HORIZ_SCROLL_DELAY] = c.horiz_scroll_delay;
	p[IN_ROLL_TUNNEL] = c.in_roll_tunnel ? 1 : 0;
	p[CHAIN_BONUS] = c.chain_bonus;
	p[SPRING_LAUNCHED] = c.spring_launched ? 1 : 0;
	p[FELL_OUT] = c.fell_out ? 1 : 0;
	p[CORTE] = corte;
	p[CUANTOS_AVISOS] = static_cast<int64_t>(v.cuantos);
	for (std::size_t i = 0; i < v.cuantos; i++) {
		p[AVISOS + i] = static_cast<int64_t>(v.lista[i]);
	}
	p[TRAMO_FASE] = static_cast<int64_t>(t.fase);
	p[TRAMO_X0] = t.x0;
	p[TRAMO_Y0] = t.y0;
	p[TRAMO_ANGULO0] = t.angulo0;
	p[TRAMO_HUNDIDO0] = t.hundido0;
	p[TRAMO_DX] = t.dx;
	p[TRAMO_DY] = t.dy;
	p[TRAMO_TOPE_RODAR] = t.tope_rodar ? 1 : 0;
	p[TRAMO_IMPULSADO] = t.impulsado ? 1 : 0;
	return salida;
}

bool mal_medidas(const PackedInt64Array &estado, const PackedInt64Array &ajustes) {
	return estado.size() < TOTAL_MOVIMIENTO || ajustes.size() < TOTAL_AJUSTES;
}

} // namespace

class CosmicTrig : public RefCounted {
	GDCLASS(CosmicTrig, RefCounted)

protected:
	static void _bind_methods() {
		ClassDB::bind_static_method("CosmicTrig", D_METHOD("sin_md", "a"), &cosmic::sin_md);
		ClassDB::bind_static_method("CosmicTrig", D_METHOD("cos_md", "a"), &cosmic::cos_md);
		ClassDB::bind_static_method("CosmicTrig", D_METHOD("calc_angle", "x", "y"), &cosmic::calc_angle);
	}
};

class CosmicTerrain : public RefCounted {
	GDCLASS(CosmicTerrain, RefCounted)

	cosmic::Mapa mapa;
	// Las piezas del nivel y los cambiadores del mapa, que llegan una vez. La
	// clave dice a quien llama si ya están.
	std::vector<cosmic::estado::RampaDatos> piezas;
	std::vector<cosmic::estado::Cambiador> lista_cambiadores;
	int64_t clave_piezas = -1;
	int64_t clave_cambiadores = -1;

	static std::vector<int32_t> copia(const PackedInt32Array &a) {
		return std::vector<int32_t>(a.ptr(), a.ptr() + a.size());
	}

	static PackedInt64Array empaqueta(const cosmic::Cuerpo &c, int64_t resultado) {
		PackedInt64Array salida;
		salida.resize(TOTAL_SALIDA);
		escribe_cuerpo(c, resultado, salida);
		return salida;
	}

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("pon_rampas", "clave", "datos"), &CosmicTerrain::pon_rampas);
		ClassDB::bind_method(D_METHOD("rampas_clave"), &CosmicTerrain::rampas_clave);
		ClassDB::bind_method(D_METHOD("pon_cambiadores", "clave", "datos"), &CosmicTerrain::pon_cambiadores);
		ClassDB::bind_method(D_METHOD("cambiadores_clave"), &CosmicTerrain::cambiadores_clave);
		ClassDB::bind_method(D_METHOD("load_cells", "width", "height", "palette", "cells_a", "cells_b"), &CosmicTerrain::load_cells);
		ClassDB::bind_method(D_METHOD("set_cell", "layer", "cx", "cy", "tile_index"), &CosmicTerrain::set_cell);
		ClassDB::bind_method(D_METHOD("add_tile", "heights", "widths", "angle", "solidity"), &CosmicTerrain::add_tile);
		ClassDB::bind_method(D_METHOD("find_floor", "layer", "vertical", "along", "across", "dir", "flip", "top", "angle_out"), &CosmicTerrain::find_floor);
		ClassDB::bind_method(D_METHOD("tile_h", "layer", "vertical", "along", "across", "flip", "top", "angle_out"), &CosmicTerrain::tile_h);
		ClassDB::bind_method(D_METHOD("object_floor_dist", "layer", "x", "y", "y_radius"), &CosmicTerrain::object_floor_dist);
		ClassDB::bind_method(D_METHOD("height_at", "layer", "px", "py"), &CosmicTerrain::height_at);
		ClassDB::bind_method(D_METHOD("is_solid_at", "px", "py"), &CosmicTerrain::is_solid_at);
		ClassDB::bind_method(D_METHOD("keep_on_track", "estado", "x0", "y0", "angle0", "gsp0"), &CosmicTerrain::keep_on_track);
		ClassDB::bind_method(D_METHOD("curves_ahead", "estado"), &CosmicTerrain::curves_ahead);
		ClassDB::bind_method(D_METHOD("curves_to_floor", "estado", "x0", "y0", "angle0", "gsp0", "floor_y"), &CosmicTerrain::curves_to_floor);
		ClassDB::bind_method(D_METHOD("runnable", "estado", "angle"), &CosmicTerrain::runnable);
		ClassDB::bind_method(D_METHOD("keep_center_out", "estado", "from_x_sub", "from_y_sub"), &CosmicTerrain::keep_center_out);
		ClassDB::bind_method(D_METHOD("can_stand", "estado"), &CosmicTerrain::can_stand);
		ClassDB::bind_method(D_METHOD("check_walls_on_ground", "estado"), &CosmicTerrain::check_walls_on_ground);
		ClassDB::bind_method(D_METHOD("angle_pos", "estado"), &CosmicTerrain::angle_pos);
		ClassDB::bind_method(D_METHOD("suelo_paso", "estado", "entrada", "ajustes"), &CosmicTerrain::suelo_paso);
		ClassDB::bind_method(D_METHOD("suelo_sigue", "estado", "ajustes", "tramo"), &CosmicTerrain::suelo_sigue);
		ClassDB::bind_method(D_METHOD("rodar_paso", "estado", "entrada", "ajustes"), &CosmicTerrain::rodar_paso);
		ClassDB::bind_method(D_METHOD("aire_paso", "estado", "entrada", "ajustes", "inicio"), &CosmicTerrain::aire_paso);
		ClassDB::bind_method(D_METHOD("aire_sigue", "estado", "entrada", "ajustes", "tramo"), &CosmicTerrain::aire_sigue);
		ClassDB::bind_method(D_METHOD("choca_en_aire", "estado", "entrada", "ajustes", "x0"), &CosmicTerrain::choca_en_aire);
	}

public:
	const cosmic::Mapa &datos() const { return mapa; }
	const std::vector<cosmic::estado::RampaDatos> &rampas() const { return piezas; }
	const std::vector<cosmic::estado::Cambiador> &cambiadores() const { return lista_cambiadores; }
	int64_t rampas_clave() const { return clave_piezas; }
	int64_t cambiadores_clave() const { return clave_cambiadores; }
	// Por pieza: tipo, anterior, siguiente, n y n valores de x, y, arco y ángulo.
	void pon_rampas(int64_t clave, const PackedInt32Array &datos_piezas) {
		piezas.clear();
		clave_piezas = clave;
		const int32_t *p = datos_piezas.ptr();
		int64_t i = 0;
		while (i + 4 <= datos_piezas.size() && i + 4 + 4 * int64_t{ p[i + 3] } <= datos_piezas.size()) {
			cosmic::estado::RampaDatos r;
			r.tipo = static_cast<cosmic::estado::TipoRampa>(p[i]);
			r.indice_prev = p[i + 1];
			r.indice_next = p[i + 2];
			const int64_t n = p[i + 3];
			i += 4;
			r.xs.assign(p + i, p + i + n);
			r.ys.assign(p + i + n, p + i + 2 * n);
			r.cum.assign(p + i + 2 * n, p + i + 3 * n);
			r.angles.assign(p + i + 3 * n, p + i + 4 * n);
			i += 4 * n;
			piezas.push_back(std::move(r));
		}
	}
	// Por cambiador: x, y, ancho, alto y tipo.
	void pon_cambiadores(int64_t clave, const PackedInt32Array &datos_cambiadores) {
		lista_cambiadores.clear();
		clave_cambiadores = clave;
		for (int64_t i = 0; i + 4 < datos_cambiadores.size(); i += 5) {
			lista_cambiadores.push_back({ datos_cambiadores[i], datos_cambiadores[i + 1], datos_cambiadores[i + 2],
					datos_cambiadores[i + 3], static_cast<cosmic::estado::TipoCambiador>(datos_cambiadores[i + 4]) });
		}
	}
	bool load_cells(int64_t w, int64_t h, const PackedInt32Array &p, const PackedInt32Array &a, const PackedInt32Array &b) {
		return mapa.cargar(w, h, copia(p), copia(a), copia(b));
	}
	bool set_cell(int64_t layer, int64_t cx, int64_t cy, int64_t i) { return mapa.pon_celda(layer, cx, cy, i); }
	int64_t add_tile(const PackedInt32Array &heights, const PackedInt32Array &widths, int64_t angle, int64_t solidity) {
		if (heights.size() != 16 || widths.size() != 16) {
			return -1;
		}
		std::array<int32_t, cosmic::VALORES_POR_CELDA> datos{};
		for (int i = 0; i < 16; i++) {
			datos[i] = heights[i];
			datos[16 + i] = widths[i];
		}
		datos[32] = static_cast<int32_t>(angle);
		datos[33] = static_cast<int32_t>(solidity);
		return mapa.agrega_celda(datos);
	}
	int64_t find_floor(int64_t layer, bool vertical, int64_t along, int64_t across, int64_t dir, bool flip, bool top, Array angle_out) const {
		int64_t angulo = -1;
		const int64_t r = cosmic::busca_suelo(mapa, { layer, vertical, flip, top }, along, across, dir, angulo);
		if (angulo != -1) {
			angle_out[0] = angulo;
		}
		return r;
	}
	int64_t tile_h(int64_t layer, bool vertical, int64_t along, int64_t across, bool flip, bool top, Array angle_out) const {
		int64_t angulo = -1;
		const int64_t r = cosmic::altura_vista(mapa, { layer, vertical, flip, top }, along, across, angulo);
		if (angulo != -1) {
			angle_out[0] = angulo;
		}
		return r;
	}
	int64_t object_floor_dist(int64_t layer, int64_t x, int64_t y, int64_t r) const { return cosmic::distancia_objeto(mapa, layer, x, y, r); }
	int64_t height_at(int64_t layer, int64_t px, int64_t py) const { return mapa.altura_en(layer, px, py); }
	bool is_solid_at(int64_t px, int64_t py) const { return mapa.solido_en(px, py); }

	PackedInt64Array keep_on_track(const PackedInt64Array &estado, int64_t x0, int64_t y0, int64_t angle0, int64_t gsp0) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::sigue_en_pista(mapa, c, x0, y0, angle0, gsp0);
		return empaqueta(c, r ? 1 : 0);
	}
	PackedInt64Array curves_ahead(const PackedInt64Array &estado) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::curva_delante(mapa, c);
		return empaqueta(c, r ? 1 : 0);
	}
	PackedInt64Array curves_to_floor(const PackedInt64Array &estado, int64_t x0, int64_t y0, int64_t angle0, int64_t gsp0, int64_t floor_y) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::curva_hasta_suelo(mapa, c, x0, y0, angle0, gsp0, floor_y);
		return empaqueta(c, r ? 1 : 0);
	}
	PackedInt64Array runnable(const PackedInt64Array &estado, int64_t angle) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		const cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::transitable(mapa, c, angle);
		return empaqueta(c, r ? 1 : 0);
	}
	PackedInt64Array keep_center_out(const PackedInt64Array &estado, int64_t from_x_sub, int64_t from_y_sub) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::centro_fuera(mapa, c, from_x_sub, from_y_sub);
		return empaqueta(c, r ? 1 : 0);
	}
	PackedInt64Array can_stand(const PackedInt64Array &estado) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::cabe_de_pie(mapa, c);
		return empaqueta(c, r ? 1 : 0);
	}
	PackedInt64Array check_walls_on_ground(const PackedInt64Array &estado) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		cosmic::paredes_en_suelo(mapa, c);
		return empaqueta(c, 0);
	}
	PackedInt64Array angle_pos(const PackedInt64Array &estado) const {
		if (estado.size() < TOTAL_ENTRADA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_cuerpo(estado);
		const bool r = cosmic::pos_angulo(mapa, c);
		return empaqueta(c, r ? 1 : 0);
	}

	PackedInt64Array suelo_paso(const PackedInt64Array &estado, int64_t entrada, const PackedInt64Array &ajustes) const {
		if (mal_medidas(estado, ajustes)) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		cosmic::Tramo t;
		cosmic::Avisos v;
		const cosmic::Corte r = cosmic::suelo_paso(mapa, c, lee_entrada(entrada), lee_ajustes(ajustes), t, v);
		return vuelta(c, static_cast<int64_t>(r), v, t);
	}
	PackedInt64Array suelo_sigue(const PackedInt64Array &estado, const PackedInt64Array &ajustes, const PackedInt64Array &tramo) const {
		if (mal_medidas(estado, ajustes) || tramo.size() < TOTAL_VUELTA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		cosmic::Tramo t = lee_tramo(tramo);
		const cosmic::Corte r = cosmic::suelo_sigue(mapa, c, lee_ajustes(ajustes), t);
		return vuelta(c, static_cast<int64_t>(r), cosmic::Avisos(), t);
	}
	PackedInt64Array rodar_paso(const PackedInt64Array &estado, int64_t entrada, const PackedInt64Array &ajustes) const {
		if (mal_medidas(estado, ajustes)) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		cosmic::Tramo t;
		cosmic::Avisos v;
		const cosmic::Corte r = cosmic::rodar_paso(mapa, c, lee_entrada(entrada), lee_ajustes(ajustes), t, v);
		return vuelta(c, static_cast<int64_t>(r), v, t);
	}
	PackedInt64Array aire_paso(const PackedInt64Array &estado, int64_t entrada, const PackedInt64Array &ajustes, int64_t inicio) const {
		if (mal_medidas(estado, ajustes)) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		cosmic::Tramo t;
		cosmic::Avisos v;
		const cosmic::Corte r = cosmic::aire_paso(mapa, c, lee_entrada(entrada), lee_ajustes(ajustes),
				static_cast<cosmic::InicioAire>(inicio), t, v);
		return vuelta(c, static_cast<int64_t>(r), v, t);
	}
	PackedInt64Array aire_sigue(const PackedInt64Array &estado, int64_t entrada, const PackedInt64Array &ajustes,
			const PackedInt64Array &tramo) const {
		if (mal_medidas(estado, ajustes) || tramo.size() < TOTAL_VUELTA) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		cosmic::Tramo t = lee_tramo(tramo);
		cosmic::Avisos v;
		const cosmic::Corte r = cosmic::aire_sigue(mapa, c, lee_entrada(entrada), lee_ajustes(ajustes), t, v);
		return vuelta(c, static_cast<int64_t>(r), v, t);
	}
	PackedInt64Array choca_en_aire(const PackedInt64Array &estado, int64_t entrada, const PackedInt64Array &ajustes, int64_t x0) const {
		if (mal_medidas(estado, ajustes)) {
			return PackedInt64Array();
		}
		cosmic::Cuerpo c = lee_movimiento(estado);
		cosmic::Avisos v;
		cosmic::choca_en_aire(mapa, c, lee_entrada(entrada), lee_ajustes(ajustes), x0, v);
		return vuelta(c, 0, v, cosmic::Tramo());
	}
};

#include "registro_jugador.h"

static void iniciar(ModuleInitializationLevel nivel) {
	if (nivel == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(CosmicTrig);
		GDREGISTER_CLASS(CosmicTerrain);
		GDREGISTER_CLASS(CosmicPlayer);
	}
}
static void terminar(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT cosmic_engine_init(GDExtensionInterfaceGetProcAddress proc,
		const GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject obj(proc, lib, init);
	obj.register_initializer(iniciar);
	obj.register_terminator(terminar);
	obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return obj.init();
}
