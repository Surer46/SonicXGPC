class_name NearIndex
extends RefCounted
## Índice unidimensional por coordenada x para consultar elementos dentro de un
## rango [min_x, max_x] mediante bisección, sin recorrer los lejanos.
## Conserva el índice original de cada elemento para que quien llama pueda
## preservar el orden de la lista de origen.

var _xs := PackedInt32Array()
var _order := PackedInt32Array()
var _items: Array = []


## Construye el índice a partir de items (cada elemento debe tener propiedad x).
func build(items: Array) -> void:
	var n := items.size()
	_xs.resize(n)
	_order.resize(n)
	_items.clear()
	_items.resize(n)
	if n == 0:
		return
	var pairs: Array = []
	pairs.resize(n)
	for i in n:
		var item = items[i]
		pairs[i] = [int(item.x), i, item]
	pairs.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		return a[1] < b[1]
	)
	for i in n:
		var entry: Array = pairs[i]
		_xs[i] = entry[0]
		_order[i] = entry[1]
		_items[i] = entry[2]


func clear() -> void:
	_xs.clear()
	_order.clear()
	_items.clear()


func size() -> int:
	return _items.size()


## Índice inicial (lower_bound) en el arreglo ordenado para x >= min_x.
func lower_bound(min_x: int) -> int:
	var lo := 0
	var hi := _xs.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if _xs[mid] < min_x:
			lo = mid + 1
		else:
			hi = mid
	return lo


## Devuelve los elementos con min_x <= x <= max_x en su orden original.
func query(min_x: int, max_x: int) -> Array:
	var n := _xs.size()
	var i := lower_bound(min_x)
	if i >= n or _xs[i] > max_x:
		return []
	var hits: Array = []
	while i < n and _xs[i] <= max_x:
		hits.append([_order[i], _items[i]])
		i += 1
	if hits.size() > 1:
		hits.sort_custom(func(a: Array, b: Array) -> bool:
			return a[0] < b[0]
		)
	var out: Array = []
	out.resize(hits.size())
	for k in hits.size():
		out[k] = hits[k][1]
	return out
