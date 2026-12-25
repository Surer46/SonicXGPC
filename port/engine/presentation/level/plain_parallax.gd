extends RefCounted
## Perfil de fondo sin nada propio (A315) para LevelParallax: cada pieza del
## layout hace solo su parallax, en mosaico horizontal, sin animación ni tablas
## de visibilidad. Lo pide la zona con ZoneRules.plain_parallax; el contrato del
## perfil está en level_parallax.gd.


func supports_frame(_frame: int) -> bool:
	return true


func vertical_loop_period(_object_name: String) -> int:
	return 0


func horizontal_edge(_object_name: String) -> Dictionary:
	return {"mode": LevelParallax.HEdge.TILE}


func y_sign() -> int:
	return 1


func step(_px: LevelParallax, _level: Level, _background: int, _aspect: ScreenMode.Aspect) -> void:
	pass
