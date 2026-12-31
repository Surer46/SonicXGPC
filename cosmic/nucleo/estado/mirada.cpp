#include "estado/mirada.h"
#include "constantes.h"

namespace cosmic::estado {

void mirada_reinicia_registro(Mirada &m, Cuerpo &c) {
	const int64_t px = c.pixel_x();
	const int64_t py = c.pixel_y();
	for (int64_t i = 0; i < constantes::POS_RECORD_ENTRIES; i++) {
		m.pos_record[static_cast<std::size_t>(i * 2)] = px;
		m.pos_record[static_cast<std::size_t>(i * 2 + 1)] = py;
	}
	m.pos_record_index = 0;
	m.registro_listo = true;
	c.horiz_scroll_delay = 0;
}

int64_t mirada_x_registrada(const Mirada &m, int64_t n) {
	const int64_t i = (m.pos_record_index - 1 - n) & (constantes::POS_RECORD_ENTRIES - 1);
	return m.pos_record[static_cast<std::size_t>(i * 2)];
}

void mirada_registra(Mirada &m, const Cuerpo &c) {
	if (!m.registro_listo) {
		const int64_t px = c.pixel_x();
		const int64_t py = c.pixel_y();
		for (int64_t i = 0; i < constantes::POS_RECORD_ENTRIES; i++) {
			m.pos_record[static_cast<std::size_t>(i * 2)] = px;
			m.pos_record[static_cast<std::size_t>(i * 2 + 1)] = py;
		}
		m.pos_record_index = 0;
		m.registro_listo = true;
	}
	m.pos_record[static_cast<std::size_t>(m.pos_record_index * 2)] = c.pixel_x();
	m.pos_record[static_cast<std::size_t>(m.pos_record_index * 2 + 1)] = c.pixel_y();
	m.pos_record_index = (m.pos_record_index + 1) & (constantes::POS_RECORD_ENTRIES - 1);
}

void mirada_vuelve(Mirada &m) {
	if (m.camera_bias_offset > 0) {
		m.camera_bias_offset -= constantes::LOOK_BIAS_STEP;
	} else if (m.camera_bias_offset < 0) {
		m.camera_bias_offset += constantes::LOOK_BIAS_STEP;
	}
}

void mirada_reset(Mirada &m) {
	m.look_delay_counter = 0;
	mirada_vuelve(m);
}

void mirada_mira(Mirada &m, const Entrada &e) {
	if (!m.look_moves_camera || (!e.up && !e.down)) {
		mirada_reset(m);
		return;
	}
	m.look_delay_counter += 1;
	if (m.look_delay_counter < constantes::LOOK_DELAY_FRAMES) {
		mirada_vuelve(m);
		return;
	}
	m.look_delay_counter = constantes::LOOK_DELAY_FRAMES;
	if (e.up) {
		if (m.camera_bias_offset != constantes::LOOK_UP_MAX_OFFSET) {
			m.camera_bias_offset += constantes::LOOK_BIAS_STEP;
		}
	} else if (m.camera_bias_offset != constantes::LOOK_DOWN_MIN_OFFSET) {
		m.camera_bias_offset -= constantes::LOOK_BIAS_STEP;
	}
}

} // namespace cosmic::estado
