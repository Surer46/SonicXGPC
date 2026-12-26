class_name SampleLeadIn
extends RefCounted
## Silencio inicial que se salta al reproducir un efecto (A175). Los WAV se quedan
## como en el original; solo datos y consulta, no reproduce nada.
##
## Valor: instante de la primera muestra que supera el 1 % del pico del archivo,
## menos 2 ms de margen. Solo figuran los de 8 ms o más.
## test_a175_silencio_inicial.gd vuelve a medir los WAV y compara.

## Id de muestra (audio.json) -> milisegundos que se saltan.
const SKIP_MS: Dictionary = {
	"00game_over": 48.07,
	"15": 78.52,
	"18flame": 64.76,
	"1d": 18.0,
	"20lightning": 48.07,
	"23": 18.0,
	"25": 81.45,
	"2c": 18.0,
	"32": 16.12,
	"39lo": 18.0,
	"41": 14.69,
	"49": 14.69,
	"49check": 14.69,
	"71": 14.69,
	"bells": 82.44,
	"dash": 33.51,
	"demo_27": 52.4,
	"demo_34": 93.96,
	"demo_35": 14.69,
	"demo_39": 14.69,
	"explosion": 133.26,
	"son3k_025b": 43.56,
	"son3k_028b": 64.21,
}


## Segundo en que empieza a sonar un efecto (key: id o nombre de Fusion). Los
## bucles, la música y los jingles empiezan siempre en 0.
static func start_seconds(key: String, loop: bool = false) -> float:
	var sample := str(AudioCatalog.get_entry(key).get("nombre", ""))
	if loop or SampleNames.LOOPED.has(sample) or SampleNames.is_music_sample(sample):
		return 0.0
	return float(SKIP_MS.get(AudioCatalog.find_id(key), 0.0)) / 1000.0
