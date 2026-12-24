class_name DataSelectColumns
extends RefCounted
## Columnas de Data Select, comunes a la pantalla y a sus vistas: NO SAVE, las
## ranuras y DELETE, con la clase de cada una y sus rótulos fijos.

enum Kind {
	NO_SAVE,
	SLOT_EMPTY,
	SLOT_OCCUPIED,
	DELETE,
}

const COL_NO_SAVE := 0
const COL_FIRST_SLOT := 1
const COL_LAST_SLOT := SaveStore.SLOT_COUNT
const COL_DELETE := SaveStore.SLOT_COUNT + 1
const COLUMN_COUNT := COL_DELETE + 1

const LABEL_NO_SAVE := "NO SAVE"
const LABEL_DELETE := "DELETE"
