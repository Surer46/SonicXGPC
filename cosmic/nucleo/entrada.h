// Entrada de un tick (input_state.gd): solo lo que leen los movimientos.
#pragma once

namespace cosmic {

struct Entrada {
	bool left = false;
	bool right = false;
	bool up = false;
	bool down = false;
	bool jump_pressed = false;
	bool jump_held = false;
	bool swap_pressed = false;
};

} // namespace cosmic
