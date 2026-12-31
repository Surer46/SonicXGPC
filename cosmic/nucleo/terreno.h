// Terreno: celda (tile_collision.gd), mapa (level_collision_map.gd) y sensores
// (tile_sensor.gd). Port literal, sin nada de Godot. El significado de cada
// dato está en esos tres archivos.
#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
#include <vector>

namespace cosmic {

inline constexpr int CELDA_VACIA = -1;
inline constexpr std::size_t VALORES_POR_CELDA = 34;

struct Celda {
	std::array<int8_t, 16> alturas{}; // con signo, por columna
	std::array<int8_t, 16> anchos{}; // con signo, por fila
	uint8_t angulo = 0;
	bool solo_arriba = false; // TOP_ONLY
};

class Mapa {
public:
	// paleta: 34 enteros por celda (16 alturas, 16 anchos, ángulo, solidez).
	// Devuelve false, sin tocar el mapa, si algún dato no es válido.
	bool cargar(int64_t ancho, int64_t alto, const std::vector<int32_t> &paleta,
			const std::vector<int32_t> &capa_a, const std::vector<int32_t> &capa_b);
	bool pon_celda(int64_t capa, int64_t cx, int64_t cy, int64_t indice);
	// Agrega una celda (34 enteros: 16 alturas, 16 anchos, ángulo, solidez) a la
	// paleta. Devuelve su índice, o -1 si algún dato no es válido.
	int64_t agrega_celda(const std::array<int32_t, VALORES_POR_CELDA> &datos);
	// nullptr: vacía o fuera del mapa.
	const Celda *celda(int64_t capa, int64_t cx, int64_t cy) const;
	const Celda *celda_en(int64_t capa, int64_t px, int64_t py) const;
	int64_t altura_en(int64_t capa, int64_t px, int64_t py) const;
	bool solido_en(int64_t px, int64_t py) const;

private:
	int64_t ancho_ = 0;
	int64_t alto_ = 0;
	std::vector<Celda> paleta_;
	std::vector<int32_t> capa_a_;
	std::vector<int32_t> capa_b_;
};

// Quién mira el terreno y en qué eje.
struct Mirada {
	int64_t capa = 0;
	bool vertical = true;
	bool volteado = false;
	bool arriba = true; // top_solid: ve también las plataformas
};

// 'angulo' solo cambia si alguna celda cuenta (Primary_Angle de S2).
int64_t busca_suelo(const Mapa &mapa, const Mirada &m, int64_t a_lo_largo, int64_t a_traves, int64_t paso, int64_t &angulo);
int64_t busca_suelo_vecina(const Mapa &mapa, const Mirada &m, int64_t a_lo_largo, int64_t a_traves, int64_t &angulo, bool delante);
int64_t altura_vista(const Mapa &mapa, const Mirada &m, int64_t a_lo_largo, int64_t a_traves, int64_t &angulo);
int64_t distancia_objeto(const Mapa &mapa, int64_t capa, int64_t x, int64_t y, int64_t radio_y);

} // namespace cosmic
