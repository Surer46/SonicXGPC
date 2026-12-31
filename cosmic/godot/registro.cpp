// Capa delgada entre Godot y el núcleo. Aquí no hay cálculo.
#include "md_trig.h"
#include "terreno.h"
#include <gdextension_interface.h>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

using namespace godot;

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
