extends RefCounted
## Reparto de los archivos de prueba entre los procesos de la suite.
##
## Es determinista (misma lista y mismo total = mismas partes) y equilibra por
## peso: cada archivo, del más pesado al más ligero, va a la parte menos cargada.
## Los pesos solo afectan al tiempo total, nunca a qué pruebas corren: un archivo
## que no está en la tabla pesa PESO_POR_DEFECTO. Dentro de cada parte se
## conserva el orden alfabético.

const PESO_POR_DEFECTO := 1

## Segundos aproximados de los archivos lentos, por nombre.
const PESOS := {
	"test_a101_death_egg_fall_escena.gd": 22,
	"test_a22_replays.gd": 18,
	"test_a51_noclip.gd": 17,
	"test_a29_hud_y_orden.gd": 14,
	"test_a130_salida_loop.gd": 14,
	"test_a28_efectos.gd": 13,
	"test_a113_death_egg_fall_sim.gd": 12,
	"test_a21_objetos_vista.gd": 11,
	"test_a45_sacacorchos.gd": 10,
	"test_a36_efectos_sonic.gd": 10,
	"test_a26_hud.gd": 9,
	"test_a87_editor.gd": 8,
	"test_a35_sacacorchos.gd": 7,
	"test_a86_hud_tactil.gd": 7,
	"test_a56_polvo.gd": 7,
	"test_a135_vista_objetos.gd": 6,
	"test_a48_efectos.gd": 6,
	"test_a114_death_egg_fall_vista.gd": 6,
	"test_a24_pantalla.gd": 5,
	"test_a30_rotate_block.gd": 4,
	"test_a20_escena_acto2.gd": 4,
	"test_a105_cabeza_super.gd": 4,
	"test_a13_escena.gd": 4,
	"test_a80_hud_estilo.gd": 3,
	"test_a25_terreno.gd": 3,
	"test_a39_eggman.gd": 3,
}


static func _peso(path: String) -> int:
	return PESOS.get(path.get_file(), PESO_POR_DEFECTO)


## Archivos de la parte `indice` (de 1 a `partes`).
static func parte(archivos: Array[String], indice: int, partes: int) -> Array[String]:
	var orden := archivos.duplicate()
	orden.sort_custom(func(a: String, b: String) -> bool:
		var pa := _peso(a)
		var pb := _peso(b)
		return pa > pb if pa != pb else a < b
	)
	var cargas: Array[int] = []
	cargas.resize(partes)
	cargas.fill(0)
	var elegidos: Array[String] = []
	for path: String in orden:
		var menor := cargas.find(cargas.min())
		cargas[menor] += _peso(path)
		if menor == indice - 1:
			elegidos.append(path)
	elegidos.sort()
	return elegidos
