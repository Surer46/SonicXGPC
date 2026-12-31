// Capa delgada entre Godot y el núcleo. Aquí no hay cálculo.
#include "jugador_terreno.h"
#include "md_trig.h"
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
	RESULTADO = TOTAL_ENTRADA,
	TOTAL_SALIDA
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
	}

public:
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
};

static void iniciar(ModuleInitializationLevel nivel) {
	if (nivel == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(CosmicTrig);
		GDREGISTER_CLASS(CosmicTerrain);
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
