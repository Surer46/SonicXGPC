extends RefCounted
## Utilidades compartidas por las pruebas del motor (no empieza con test_,
## el runner no lo ejecuta). Los valores esperados NO se calculan aquí.

const PLAYER_SCENE := preload("res://engine/player/player.tscn")


## Mapa de 128x16 celdas con suelo lleno (altura 16) en las filas 10..15.
## La superficie del suelo queda en y = 160 px.
static func flat_floor_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(128, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 10, 128, 6, full)
	return m


## Jugador de pie sobre flat_floor_map(), en x = 64 px, y = 140 px.
static func make_player(map: LevelCollisionMap, source: InputSource) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	p.collision_map = map
	p.input_source = source
	p.set_pixel_position(64, 140)
	return p


static func hold(right: bool, left: bool, frames: int) -> ReplayInput:
	return ReplayInput.new().add(InputState.make(left, right), frames)
