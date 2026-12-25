class_name EmeraldCatalog
extends RefCounted
## Catálogo de las siete fases especiales: el único sitio que dice cuáles están
## listas. Las marcadas «en_desarrollo» solo se juegan en depuración; publicarlas
## es quitar la marca.

const STAGES: Array[Dictionary] = [
	{},
	{},
	{},
	{},
	{"en_desarrollo": true},
	{"en_desarrollo": true},
	{"en_desarrollo": true},
]


## Primera fase (1..7) jugable y sin ganar; 0 si no queda ninguna. won_flags son
## los siete booleanos de la partida, uno por fase.
static func next_stage(won_flags: Array, stages: Array = STAGES) -> int:
	var debug := GameProgress.is_debug_build()
	for i in stages.size():
		if i < won_flags.size() and bool(won_flags[i]):
			continue
		if debug or not bool(stages[i].get("en_desarrollo", false)):
			return i + 1
	return 0
