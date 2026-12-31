// Compara el núcleo con los resultados que volcó Godot. Sin tolerancia.
// ctest-datos: md_trig.txt
#include "md_trig.h"
#include <cstdio>
#include <fstream>
#include <string>

int main(int argc, char **argv) {
	if (argc < 2) {
		return 2;
	}
	std::ifstream f(argv[1]);
	std::string op;
	long long x, y, esperado;
	int casos = 0, fallos = 0;
	while (f >> op >> x >> y >> esperado) {
		const long long r = op == "sin" ? cosmic::sin_md(x) : op == "cos" ? cosmic::cos_md(x) : cosmic::calc_angle(x, y);
		casos++;
		if (r != esperado && fallos++ < 10) {
			std::printf("%s(%lld, %lld) = %lld; Godot da %lld\n", op.c_str(), x, y, r, esperado);
		}
	}
	std::printf("%d casos, %d diferencias\n", casos, fallos);
	return casos > 60000 && fallos == 0 ? 0 : 1;
}
