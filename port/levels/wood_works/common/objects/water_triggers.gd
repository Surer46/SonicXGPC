extends ZoneObject
## `waterrise` y `waterlower`: cambios de agua que dependen de tocarlos (A1
## #4-#6, #1603/#1604; A2 #5-#9, #1780/#1781). Guía: wood-works-objetos.md §12.
## Punto de enganche del agua: hoy es un esqueleto y sus entradas quedan inertes.
## water.json ya cambia el nivel por la posición del jugador: aquí va solo lo que
## depende de tocar estos objetos.

const TRIGGER_TYPES: Array[String] = []


static func claim(_inert: Array, _params: Dictionary) -> Array:
	return []
