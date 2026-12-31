#include "md_trig.h"
#include "md_trig_tablas.h"

namespace cosmic {

int64_t sin_md(int64_t a) { return SINE[a & 255]; }

int64_t cos_md(int64_t a) { return SINE[(a + 64) & 255]; }

int64_t calc_angle(int64_t x, int64_t y) {
	if (x == 0 && y == 0) {
		return 0x40;
	}
	const int64_t ax = x < 0 ? -x : x;
	const int64_t ay = y < 0 ? -y : y;
	int64_t a = ay < ax ? ANGLE_DATA[(ay << 8) / ax] : 0x40 - ANGLE_DATA[(ax << 8) / ay];
	if (x < 0) {
		a = 0x80 - a;
	}
	if (y < 0) {
		a = 0x100 - a;
	}
	return a & 255;
}

} // namespace cosmic
