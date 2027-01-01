extends SceneTree
# Convierte los volcados del GDScript (vuelca_*.gd) en las referencias de CTest
# (cosmic/referencias/), o comprueba que volcar de nuevo da lo guardado.
# godot --headless --path SXGPC/port --script <este> -- <grabar|comprobar> <carpeta de volcados> <carpeta de referencias>
#
# Cada referencia es un .zip con un archivo por acto. Un .ref es una serie de
# enteros en zigzag y varint: cuántos forman la cabecera, la cabecera y el
# resto. El mapa va aparte (mapas.zip), una vez por acto; pruebas/referencia.h
# rehace el volcado. md_trig.txt va tal cual.
#
# No se guardan todos los casos: se quitan los repetidos y, de cada función, se
# guarda uno de cada resultado distinguible y se reparte el resto de la cuota.

const ACTOS := ["ff1", "ff2", "pp1", "pp2", "ww1", "ww2"]
const VALORES_POR_CELDA := 34
## Módulo -> fracción de los casos sin repetir que se guarda.
const CUOTAS := {
	"terreno": 0.6, "jugador": 0.45, "movimiento": 0.45, "habilidades": 0.42,
	"knuckles": 0.42, "estado": 1.0,
}
const TAM_FOTO_ESTADO := 217

var _modo := ""
var _datos := ""
var _destino := ""
var _nombres := {} # módulo -> [nombre de cada función]
var _cuentas := {} # "módulo función" -> [casos antes, después, resultados antes, después]
var _mapas := {} # acto -> PackedInt32Array
var _fallos: Array[String] = []
var _cambios: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or not args[0] in ["grabar", "comprobar"]:
		push_error("uso: -- <grabar|comprobar> <volcados> <referencias>")
		quit(2)
		return
	_modo = args[0]
	_datos = args[1]
	_destino = args[2]
	_lee_nombres()
	for modulo: String in CUOTAS:
		var archivos := {}
		for acto: String in ACTOS:
			var bytes := FileAccess.get_file_as_bytes(_datos.path_join("%s_%s.bin" % [modulo, acto]))
			if bytes.is_empty():
				push_error("falta el volcado %s_%s.bin" % [modulo, acto])
				quit(2)
				return
			archivos["%s_%s.ref" % [modulo, acto]] = _convierte(modulo, acto, bytes.to_int32_array())
		_entrega(modulo, archivos)
	var trig := FileAccess.get_file_as_bytes(_datos.path_join("md_trig.txt"))
	if trig.is_empty():
		push_error("falta el volcado md_trig.txt")
		quit(2)
		return
	_cuenta_trig(trig.get_string_from_utf8())
	_entrega("md_trig", {"md_trig.txt": trig})
	var mapas := {}
	for acto: String in ACTOS:
		mapas["mapa_%s.ref" % acto] = _codifica(_mapas[acto])
	_entrega("mapas", mapas)
	_informa()


# --- Volcado -> referencia -------------------------------------------------------

func _lee_nombres() -> void:
	var carpeta: String = (get_script() as Script).resource_path.get_base_dir()
	if carpeta.is_empty() or not FileAccess.file_exists(carpeta.path_join("vuelca_estado.gd")):
		carpeta = ProjectSettings.globalize_path("res://").path_join("../cosmic/herramientas")
	var de := func(guion: String, constante: String) -> Array:
		var mapa: Dictionary = (load(carpeta.path_join(guion)) as Script).get_script_constant_map()
		var out: Array = []
		if mapa[constante] is Dictionary: # enum
			for nombre: String in mapa[constante]:
				out.append(nombre.to_lower())
			return out
		for fila: Variant in mapa[constante]:
			out.append(fila[0] if fila is Array else fila)
		return out
	_nombres = {
		"terreno": ["find_floor", "find_floor", "find_floor", "find_floor2", "tile_h", "object_floor_dist"],
		"jugador": de.call("vuelca_jugador_terreno.gd", "FUNCIONES"),
		"movimiento": de.call("vuelca_movimiento.gd", "MOVIMIENTOS"),
		"habilidades": de.call("vuelca_habilidades.gd", "HABILIDADES"),
		"knuckles": de.call("vuelca_knuckles.gd", "FUNCIONES_K"),
		"estado": de.call("vuelca_estado.gd", "Fn"),
	}


## Parte el volcado, quita casos y devuelve los bytes del .ref.
func _convierte(modulo: String, acto: String, d: PackedInt32Array) -> PackedByteArray:
	var cabecera := 5 if modulo == "estado" else 4
	var tam_mapa := d[2] * VALORES_POR_CELDA + 2 * d[0] * d[1]
	var mapa := d.slice(cabecera, cabecera + tam_mapa)
	if not _mapas.has(acto):
		_mapas[acto] = mapa
	elif _mapas[acto] != mapa:
		push_error("%s_%s: el mapa no es el de los demás volcados del acto" % [modulo, acto])
		quit(2)
	var i := cabecera + tam_mapa
	# Datos fijos entre el mapa y los casos.
	var desde_fijo := i
	if modulo == "knuckles":
		i += 1 + 2 * d[i]
	elif modulo == "estado":
		for rampa in d[3]:
			i += 4 + 4 * d[i + 1]
	var fijo := d.slice(desde_fijo, i)

	var casos: Array[PackedInt32Array] = []
	var vistos := {}
	var por_funcion := {} # función -> [índices de casos sin repetir]
	var firmas := {}
	var antes := {} # función -> casos, con repetidos
	var salidas_antes := {} # función -> {salida: true}
	while i < d.size():
		var fin := _fin_de_caso(modulo, d, i)
		var caso := d.slice(i, fin)
		i = fin
		var fun := caso[2] >> 5 if modulo == "terreno" else caso[0]
		var nombre: String = _nombres[modulo][fun]
		var partes := _firma_y_salida(modulo, caso)
		antes[nombre] = int(antes.get(nombre, 0)) + 1
		(salidas_antes.get_or_add(nombre, {}) as Dictionary)[partes[1]] = true
		if vistos.has(caso):
			continue
		vistos[caso] = true
		casos.append(caso)
		(por_funcion.get_or_add(nombre, []) as Array).append(casos.size() - 1)
		firmas[casos.size() - 1] = partes
	if i != d.size() or casos.is_empty():
		push_error("%s_%s: el volcado no tiene el formato esperado" % [modulo, acto])
		quit(2)

	var guardados: Array = []
	for nombre: String in por_funcion:
		var suyos: Array = por_funcion[nombre]
		var cuota := ceili(suyos.size() * float(CUOTAS[modulo]))
		var cubiertas := {}
		var elegidos: Array = []
		var resto: Array = []
		for n: int in suyos:
			var firma: Variant = firmas[n][0]
			if cubiertas.has(firma):
				resto.append(n)
			else:
				cubiertas[firma] = true
				elegidos.append(n)
		var faltan := mini(cuota - elegidos.size(), resto.size())
		for k in maxi(faltan, 0):
			elegidos.append(resto[k * resto.size() / faltan])
		guardados.append_array(elegidos)
		var salidas := {}
		for n: int in elegidos:
			salidas[firmas[n][1]] = true
		var cuenta: Array = _cuentas.get_or_add("%s %s" % [modulo, nombre], [0, 0, {}, {}])
		cuenta[0] += antes[nombre]
		cuenta[1] += elegidos.size()
		(cuenta[2] as Dictionary).merge(salidas_antes[nombre])
		(cuenta[3] as Dictionary).merge(salidas)
	guardados.sort()

	var cabeza := d.slice(0, cabecera)
	cabeza[cabecera - 1] = guardados.size()
	var todo := PackedInt32Array([cabecera])
	todo.append_array(cabeza)
	todo.append_array(fijo)
	for n: int in guardados:
		todo.append_array(casos[n])
	return _codifica(todo)


func _fin_de_caso(modulo: String, d: PackedInt32Array, i: int) -> int:
	match modulo:
		"terreno":
			return i + 4
		"jugador":
			return i + 57
		"movimiento":
			i += 69
			var cortes := d[i]
			i += 1
			for c in cortes:
				var foto := d[i + 1]
				i += 2
				if foto == 1:
					i += 39
					i += 1 + d[i]
					i += 39 + 22
			i += 39
			return i + 1 + d[i] + 1
		"habilidades":
			i += 158
			return i + 1 + d[i] + 1
		"knuckles":
			i += 132
			return i + 1 + d[i] + 2
		_: # estado
			i += 6 + 2 * TAM_FOTO_ESTADO
			return i + 1 + 5 * d[i] + 1


## [firma, salida]. La firma agrupa los casos que toman el mismo camino: la
## función, qué campos cambian, los avisos y lo que devuelve.
func _firma_y_salida(modulo: String, c: PackedInt32Array) -> Array:
	match modulo:
		"terreno":
			var distancia := (c[3] & 0xFFFF) - 1000
			return [[c[2], signi(distancia), c[3] >> 16 == 993], c[3]]
		"jugador":
			return [[_cambia(c, 6, 30, 24), _corta(c.slice(54))], c.slice(30)]
		"movimiento":
			var fin := c.size() - 1
			var salida := 70
			var tipos := PackedInt32Array()
			for corte in c[69]:
				tipos.append(c[salida])
				var foto := c[salida + 1]
				salida += 2
				if foto == 1:
					salida += 39
					salida += 1 + c[salida]
					salida += 39 + 22
			return [[tipos, _cambia(c, 30, salida, 39), c.slice(salida + 39, fin), _corta(c.slice(fin))], c.slice(salida)]
		"habilidades":
			return [[c[6], _cambia(c, 40, 99, 59), c.slice(158, c.size() - 1), _corta(c.slice(c.size() - 1))], c.slice(99)]
		"knuckles":
			return [[_cambia(c, 30, 81, 51), c.slice(132, c.size() - 2), _corta(c.slice(c.size() - 2))], c.slice(81)]
		_:
			var despues := 6 + TAM_FOTO_ESTADO
			return [[_cambia(c, 6, despues, TAM_FOTO_ESTADO), c.slice(despues + TAM_FOTO_ESTADO)], c.slice(despues)]


func _cambia(c: PackedInt32Array, antes: int, despues: int, campos: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in campos:
		if c[antes + k] != c[despues + k]:
			out.append(k)
	return out


## Lo devuelto, recortado: solo interesa la clase de resultado.
func _corta(v: PackedInt32Array) -> PackedInt32Array:
	for k in v.size():
		v[k] = clampi(v[k], -2, 8)
	return v


func _codifica(valores: PackedInt32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(valores.size() * 5)
	var at := 0
	for x: int in valores:
		var z := ((x << 1) ^ (x >> 31)) & 0xFFFFFFFF
		while z >= 0x80:
			out[at] = (z & 0x7F) | 0x80
			at += 1
			z >>= 7
		out[at] = z
		at += 1
	out.resize(at)
	return out


# --- Guardar o comparar ------------------------------------------------------------

func _entrega(modulo: String, archivos: Dictionary) -> void:
	var ruta := _destino.path_join(modulo + ".zip")
	var guardado := _lee_zip(ruta)
	var distintos: Array[String] = []
	for nombre: String in archivos:
		if not guardado.has(nombre) or guardado[nombre] != archivos[nombre]:
			distintos.append(nombre)
	if distintos.is_empty() and guardado.size() == archivos.size():
		return
	var texto := "%s: %s" % [modulo, "no hay referencia" if guardado.is_empty() else "cambia " + ", ".join(distintos)]
	if _modo == "comprobar":
		_fallos.append(texto)
		return
	_cambios.append(texto)
	if not guardado.is_empty() and modulo in CUOTAS:
		_anota_casos_cambiados(modulo, guardado, archivos)
	var zip := ZIPPacker.new()
	if zip.open(ruta) != OK:
		push_error("no se puede escribir " + ruta)
		quit(2)
		return
	zip.compression_level = 9
	for nombre: String in archivos:
		zip.start_file(nombre)
		zip.write_file(archivos[nombre])
		zip.close_file()
	zip.close()


func _lee_zip(ruta: String) -> Dictionary:
	var out := {}
	if not FileAccess.file_exists(ruta):
		return out
	var zip := ZIPReader.new()
	if zip.open(ruta) != OK:
		return out
	for nombre: String in zip.get_files():
		out[nombre] = zip.read_file(nombre)
	zip.close()
	return out


## Qué funciones cambiaron y cuántos de sus casos no estaban antes.
func _anota_casos_cambiados(modulo: String, viejos: Dictionary, nuevos: Dictionary) -> void:
	var cambiados := {}
	for nombre: String in nuevos:
		if viejos.get(nombre) == nuevos[nombre]:
			continue
		var habia := {}
		if viejos.has(nombre):
			for caso: PackedInt32Array in _casos_de(modulo, viejos[nombre], nombre):
				habia[caso] = true
		for caso: PackedInt32Array in _casos_de(modulo, nuevos[nombre], nombre):
			if not habia.has(caso):
				var fun: String = _nombres[modulo][caso[2] >> 5 if modulo == "terreno" else caso[0]]
				cambiados[fun] = int(cambiados.get(fun, 0)) + 1
	for fun: String in cambiados:
		_cambios.append("  %s %s: %d casos nuevos o cambiados" % [modulo, fun, cambiados[fun]])


func _casos_de(modulo: String, bytes: PackedByteArray, nombre: String) -> Array:
	var v := PackedInt32Array()
	var z := 0
	var giro := 0
	for b: int in bytes:
		z |= (b & 0x7F) << giro
		giro += 7
		if b < 0x80:
			v.append((z >> 1) ^ -(z & 1))
			z = 0
			giro = 0
	var i := 1 + v[0]
	var acto := nombre.get_basename().get_slice("_", 1)
	var viejo_mapa: Dictionary = _lee_zip(_destino.path_join("mapas.zip"))
	if not viejo_mapa.has("mapa_%s.ref" % acto):
		return []
	if modulo == "knuckles":
		i += 1 + 2 * v[i]
	elif modulo == "estado":
		for rampa in v[4]:
			i += 4 + 4 * v[i + 1]
	var out: Array = []
	while i < v.size():
		var fin := _fin_de_caso(modulo, v, i)
		out.append(v.slice(i, fin))
		i = fin
	return out


# --- Informe -----------------------------------------------------------------------

func _cuenta_trig(texto: String) -> void:
	for linea: String in texto.split("\n", false):
		var p := linea.split(" ")
		var cuenta: Array = _cuentas.get_or_add("md_trig " + p[0], [0, 0, {}, {}])
		cuenta[0] += 1
		cuenta[1] += 1
		cuenta[2][p[3]] = true
		cuenta[3][p[3]] = true


func _informa() -> void:
	if _modo == "comprobar":
		for texto: String in _fallos:
			print("DISTINTO ", texto)
		print("Referencias de CTest: ", "iguales al GDScript" if _fallos.is_empty() else "NO coinciden")
		quit(0 if _fallos.is_empty() else 1)
		return
	for texto: String in _cambios:
		print(texto)
	if _cambios.is_empty():
		print("Referencias de CTest: nada cambió")
		quit()
		return
	var lineas := PackedStringArray([
		"# Casos guardados en las referencias de CTest", "",
		"Lo escribe `compilar.ps1 -Regrabar`. «Volcados» y «guardados» son casos, sumando los seis actos; «resultados» son resultados distintos.",
		"", "| Módulo y función | Volcados | Guardados | Resultados volcados | Resultados guardados |", "|---|---|---|---|---|",
	])
	for clave: String in _cuentas:
		var c: Array = _cuentas[clave]
		lineas.append("| %s | %d | %d | %d | %d |" % [clave, c[0], c[1], c[2].size(), c[3].size()])
	var f := FileAccess.open(_destino.path_join("casos.md"), FileAccess.WRITE)
	f.store_string("\n".join(lineas) + "\n")
	f.close()
	var total := 0
	for nombre: String in DirAccess.get_files_at(_destino):
		if nombre.ends_with(".zip"):
			var tam := FileAccess.get_file_as_bytes(_destino.path_join(nombre)).size()
			total += tam
			print(nombre, " ", tam, " bytes")
	print("total ", total, " bytes")
	quit()
